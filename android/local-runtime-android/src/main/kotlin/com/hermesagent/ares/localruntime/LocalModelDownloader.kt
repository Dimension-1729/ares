package com.hermesagent.ares.localruntime

import org.json.JSONObject
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.nio.file.AtomicMoveNotSupportedException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/**
 * Resumable, streaming, hash-verifying model downloader narrowly adapted from
 * Hermes `pm/downloader.py` invariants:
 * - Single-flight: only one active download at a time.
 * - HTTPS-only (with optional loopback allowlist strictly for controlled tests);
 *   never downgrades HTTPS redirects to HTTP.
 * - App-private `.part` file + `.part.meta.json` sidecar binding strong ETag and total length.
 * - Validates HTTP 206 `Content-Range: bytes start-end/total`, `Content-Encoding: identity`,
 *   and strong ETag before appending resumed bytes; restarts cleanly from byte 0 on
 *   malformed Range, ETag mismatch, or 200/416 responses (never mixes bytes or claims false ready).
 * - Pause preserves durable partial bytes; cancel removes partial bytes.
 * - Hashes bytes as they are written (a resumed prefix is read once), checks exact byte
 *   length, then publishes with an atomic replace: an installed model is never deleted
 *   before its verified replacement is in place.
 */
class LocalModelDownloader(
    private val paths: LocalRuntimePaths,
    private val allowLoopbackHttpForTests: Boolean = false,
    private val connectTimeoutMs: Int = 20_000,
    private val readTimeoutMs: Int = 30_000,
) {
    enum class State {
        IDLE,
        DOWNLOADING,
        VERIFYING,
        PAUSED,
        READY,
        ERROR,
    }

    data class Snapshot(
        val state: State,
        val modelId: String,
        val downloadedBytes: Long,
        val totalBytes: Long,
        val errorCode: String? = null,
        val errorMessage: String? = null,
    )

    private val lock = Any()
    private val active = AtomicBoolean(false)
    private val pauseRequested = AtomicBoolean(false)
    private val cancelRequested = AtomicBoolean(false)
    private val activeConnection = AtomicReference<HttpURLConnection?>(null)
    @Volatile
    private var lastSnapshot: Snapshot = initialSnapshot()

    private fun initialSnapshot(): Snapshot {
        val model = LocalRuntimeCatalog.QWEN3_0_6B_Q8_0
        return inspectOnDisk(model)
    }

    private val bundleActive = AtomicBoolean(false)

    fun inspectOnDisk(model: PinnedLocalModel): Snapshot {
        val artifacts = model.downloadTargets().map { inspectArtifactOnDisk(it) }
        val downloaded = artifacts.sumOf { it.downloadedBytes }
        val total = model.totalDownloadBytes
        val state = when {
            artifacts.all { it.state == State.READY } -> State.READY
            artifacts.any { it.state == State.PAUSED } -> State.PAUSED
            else -> State.IDLE
        }
        return Snapshot(state = state, modelId = model.id, downloadedBytes = downloaded, totalBytes = total)
    }

    private fun inspectArtifactOnDisk(model: PinnedLocalModel): Snapshot {
        val finalFile = paths.modelFile(model)
        val markerFile = paths.modelVerifiedMarker(model)
        if (isInstalledVerifiedFast(finalFile, markerFile, model)) {
            return Snapshot(State.READY, model.id, model.expectedBytes, model.expectedBytes)
        }
        val partFile = paths.modelPartialFile(model)
        if (partFile.isFile && partFile.length() > 0L) {
            return Snapshot(
                State.PAUSED,
                model.id,
                partFile.length().coerceAtMost(model.expectedBytes),
                model.expectedBytes,
            )
        }
        return Snapshot(State.IDLE, model.id, 0L, model.expectedBytes)
    }

    fun currentSnapshot(model: PinnedLocalModel = LocalRuntimeCatalog.QWEN3_0_6B_Q8_0): Snapshot {
        if (active.get() || bundleActive.get()) return lastSnapshot
        val disk = inspectOnDisk(model)
        // Preserve terminal error message until next start/cancel/delete if no partial/ready supersedes it.
        if (lastSnapshot.state == State.ERROR && disk.state != State.READY) {
            return lastSnapshot.copy(downloadedBytes = disk.downloadedBytes)
        }
        lastSnapshot = disk
        return disk
    }

    /**
     * Checks whether a model file already exists on disk with exact size AND
     * either a valid verified marker or a freshly computed matching SHA-256.
     * Supports verified seeding in emulator testing while preventing corrupt files
     * from ever reporting ready.
     */
    fun verifyInstalledModel(model: PinnedLocalModel): Boolean =
        model.downloadTargets().all { verifyInstalledArtifact(it) }

    private fun verifyInstalledArtifact(model: PinnedLocalModel): Boolean {
        val finalFile = paths.modelFile(model)
        val markerFile = paths.modelVerifiedMarker(model)
        if (!finalFile.isFile || finalFile.length() != model.expectedBytes) {
            return false
        }
        if (isInstalledVerifiedFast(finalFile, markerFile, model)) {
            return true
        }
        val actualSha = sha256File(finalFile)
        if (actualSha.equals(model.expectedSha256, ignoreCase = true)) {
            writeVerifiedMarker(markerFile, model)
            return true
        }
        return false
    }

    private fun isInstalledVerifiedFast(
        finalFile: File,
        markerFile: File,
        model: PinnedLocalModel,
    ): Boolean {
        if (!finalFile.isFile || finalFile.length() != model.expectedBytes) return false
        if (!markerFile.isFile) return false
        return try {
            val content = markerFile.readText(Charsets.UTF_8).trim()
            val expectedLine = "${model.expectedSha256}:${model.expectedBytes}:${finalFile.lastModified()}"
            content == expectedLine
        } catch (_: Throwable) {
            false
        }
    }

    private fun writeVerifiedMarker(markerFile: File, model: PinnedLocalModel) {
        val finalFile = paths.modelFile(model)
        markerFile.parentFile?.mkdirs()
        markerFile.writeText(
            "${model.expectedSha256}:${model.expectedBytes}:${finalFile.lastModified()}\n",
            Charsets.UTF_8,
        )
    }

    fun isDownloading(): Boolean = active.get() || bundleActive.get()

    /**
     * Removes only catalog-allow-listed superseded artifacts and their downloader
     * sidecars. This is invoked by explicit download/delete actions, never by a
     * status read, and cannot accept a filename from Dart.
     */
    fun deleteSupersededArtifacts(model: PinnedLocalModel): Boolean {
        if (isDownloading()) return false
        var deleted = true
        model.supersededArtifactFilenames.forEach { filename ->
            listOf(
                File(paths.modelsDir, filename),
                File(paths.modelsDir, "$filename.part"),
                File(paths.modelsDir, "$filename.part.meta.json"),
                File(paths.modelsDir, "$filename.verified.sha256"),
            ).forEach { file ->
                deleted = (!file.exists() || file.delete()) && deleted
            }
        }
        lastSnapshot = inspectOnDisk(model)
        return deleted
    }

    fun pause() {
        pauseRequested.set(true)
        activeConnection.get()?.disconnect()
    }

    fun cancel(model: PinnedLocalModel = LocalRuntimeCatalog.QWEN3_0_6B_Q8_0) {
        cancelRequested.set(true)
        pauseRequested.set(false)
        activeConnection.get()?.disconnect()
        if (!active.get() && !bundleActive.get()) {
            clearPartialFiles(model)
            lastSnapshot = inspectOnDisk(model)
        }
    }

    fun deleteInstalled(model: PinnedLocalModel = LocalRuntimeCatalog.QWEN3_0_6B_Q8_0): Boolean {
        if (isDownloading()) return false
        clearPartialFiles(model)
        var deleted = deleteSupersededArtifacts(model)
        model.downloadTargets().forEach { artifact ->
            paths.modelVerifiedMarker(artifact).delete()
            deleted = (!paths.modelFile(artifact).exists() || paths.modelFile(artifact).delete()) && deleted
        }
        lastSnapshot = inspectOnDisk(model)
        return deleted
    }

    /**
     * Runs a blocking streaming download + SHA-256 verification + atomic publish.
     * Callers run this on a dedicated background thread.
     */
    fun downloadBlocking(
        model: PinnedLocalModel,
        overrideUrlForTests: String? = null,
        onProgress: (Snapshot) -> Unit = {},
    ): Snapshot {
        if (active.get() || !bundleActive.compareAndSet(false, true)) {
            return Snapshot(
                State.ERROR,
                model.id,
                lastSnapshot.downloadedBytes,
                model.totalDownloadBytes,
                "download_in_progress",
                "A model download is already in progress.",
            )
        }
        try {
            // A new explicit download clears stale terminal requests once. Each
            // artifact then consumes (rather than blindly erases) any newer request.
            cancelRequested.set(false)
            pauseRequested.set(false)
            val targets = model.downloadTargets()
            var completedBytes = 0L
            targets.forEachIndexed { index, artifact ->
                fun aggregate(snapshot: Snapshot): Snapshot = snapshot.copy(
                    downloadedBytes = (completedBytes + snapshot.downloadedBytes).coerceAtMost(model.totalDownloadBytes),
                    totalBytes = model.totalDownloadBytes,
                )
                val result = downloadArtifactBlocking(
                    artifact,
                    if (index == 0) overrideUrlForTests else null,
                ) { snapshot ->
                    lastSnapshot = aggregate(snapshot)
                    onProgress(lastSnapshot)
                }
                val aggregated = aggregate(result)
                lastSnapshot = aggregated
                onProgress(aggregated)
                if (result.state != State.READY) return aggregated
                completedBytes += artifact.expectedBytes
            }
            return Snapshot(State.READY, model.id, model.totalDownloadBytes, model.totalDownloadBytes).also {
                lastSnapshot = it
                onProgress(it)
            }
        } finally {
            bundleActive.set(false)
        }
    }

    private fun downloadArtifactBlocking(
        model: PinnedLocalModel,
        overrideUrlForTests: String? = null,
        onProgress: (Snapshot) -> Unit = {},
    ): Snapshot {
        if (!active.compareAndSet(false, true)) {
            return Snapshot(
                state = State.ERROR,
                modelId = model.id,
                downloadedBytes = lastSnapshot.downloadedBytes,
                totalBytes = model.expectedBytes,
                errorCode = "download_in_progress",
                errorMessage = "A model download is already in progress.",
            )
        }

        fun emit(s: Snapshot): Snapshot {
            lastSnapshot = s
            onProgress(s)
            return s
        }

        try {
            val pendingCancel = cancelRequested.getAndSet(false)
            val pendingPause = pauseRequested.getAndSet(false)
            if (pendingCancel) {
                clearPartialFiles(model)
                return emit(Snapshot(State.IDLE, model.id, 0L, model.expectedBytes))
            }
            if (pendingPause) {
                return emit(inspectArtifactOnDisk(model).copy(state = State.PAUSED))
            }
            paths.modelsDir.mkdirs()

            if (verifyInstalledModel(model)) {
                return emit(
                    Snapshot(
                        state = State.READY,
                        modelId = model.id,
                        downloadedBytes = model.expectedBytes,
                        totalBytes = model.expectedBytes,
                    ),
                )
            }

            val targetUrl = overrideUrlForTests ?: model.downloadUrl
            validateUrlPolicy(targetUrl)

            var restartCount = 0
            // SHA-256 of the .part bytes, kept in step with every write. Null
            // when the part was already complete before this run.
            var streamDigest: MessageDigest? = null
            while (true) {
                if (cancelRequested.get()) {
                    clearPartialFiles(model)
                    return emit(
                        Snapshot(
                            state = State.IDLE,
                            modelId = model.id,
                            downloadedBytes = 0L,
                            totalBytes = model.expectedBytes,
                        ),
                    )
                }

                val partFile = paths.modelPartialFile(model)
                val metaFile = paths.modelMetaFile(model)
                var resumeOffset = if (partFile.isFile) partFile.length() else 0L
                val savedMeta = readMeta(metaFile)

                // If partial exceeds expected size or lacks valid metadata, restart cleanly.
                if (resumeOffset > model.expectedBytes || (resumeOffset > 0L && savedMeta == null)) {
                    clearPartialFiles(model)
                    resumeOffset = 0L
                }
                if (resumeOffset == model.expectedBytes && savedMeta != null) {
                    // Partial already has all bytes; jump straight to verification.
                    break
                }

                emit(
                    Snapshot(
                        state = State.DOWNLOADING,
                        modelId = model.id,
                        downloadedBytes = resumeOffset,
                        totalBytes = model.expectedBytes,
                    ),
                )

                val conn = openFollowingSafeRedirects(targetUrl, resumeOffset)
                activeConnection.set(conn)
                try {
                    val code = conn.responseCode
                    val respEtag = strongEtag(conn.getHeaderField("ETag"))
                    val contentEncoding = (conn.getHeaderField("Content-Encoding") ?: "identity").trim().lowercase()

                    if (contentEncoding != "identity" && contentEncoding.isNotEmpty()) {
                        if (resumeOffset > 0L && restartCount < 1) {
                            restartCount++
                            clearPartialFiles(model)
                            continue
                        }
                        throw DownloadProtocolException("encoded_response", "Server returned unsupported Content-Encoding: $contentEncoding")
                    }

                    val appendMode: Boolean
                    if (resumeOffset > 0L) {
                        if (code == 206) {
                            val cr = conn.getHeaderField("Content-Range") ?: ""
                            val clHeader = conn.getHeaderField("Content-Length")
                            val savedEtag = savedMeta?.etag.orEmpty()
                            val etagMismatch = savedEtag.isNotEmpty() && respEtag.isNotEmpty() && savedEtag != respEtag
                            val rangeOk = validateContentRange(
                                header = cr,
                                expectedStart = resumeOffset,
                                expectedTotal = model.expectedBytes,
                                contentLengthHeader = clHeader,
                            )
                            if (etagMismatch || !rangeOk) {
                                if (restartCount < 1) {
                                    restartCount++
                                    clearPartialFiles(model)
                                    continue
                                }
                                throw DownloadProtocolException(
                                    if (etagMismatch) "etag_mismatch" else "malformed_range",
                                    if (etagMismatch) {
                                        "Remote model changed during resume (ETag mismatch)."
                                    } else {
                                        "Server returned a malformed Content-Range header."
                                    },
                                )
                            }
                            appendMode = true
                        } else if (code == 200 || code == 416) {
                            // Server ignored Range or range unsatisfiable: safely restart from byte 0.
                            if (restartCount < 1) {
                                restartCount++
                                clearPartialFiles(model)
                                continue
                            }
                            throw DownloadProtocolException(
                                "range_rejected",
                                "Server could not resume partial download (HTTP $code).",
                            )
                        } else {
                            throw DownloadProtocolException("http_$code", "Download failed with HTTP $code.")
                        }
                    } else {
                        if (code != 200) {
                            throw DownloadProtocolException("http_$code", "Download failed with HTTP $code.")
                        }
                        val cl = conn.getHeaderField("Content-Length")?.toLongOrNull()
                        if (cl != null && cl != model.expectedBytes) {
                            throw DownloadProtocolException(
                                "size_mismatch",
                                "Remote file size ($cl bytes) does not match pinned size (${model.expectedBytes} bytes).",
                            )
                        }
                        appendMode = false
                    }

                    writeMeta(
                        metaFile,
                        PartialMeta(
                            modelId = model.id,
                            etag = respEtag.ifEmpty { savedMeta?.etag.orEmpty() },
                            totalBytes = model.expectedBytes,
                        ),
                    )

                    var written = if (appendMode) resumeOffset else 0L
                    val digest = MessageDigest.getInstance("SHA-256")
                    if (appendMode) hashPrefix(partFile, resumeOffset, digest)
                    streamDigest = digest
                    var lastEmitMs = 0L
                    val buf = ByteArray(256 * 1024)
                    conn.inputStream.use { input ->
                        FileOutputStream(partFile, appendMode).use { output ->
                            while (true) {
                                if (cancelRequested.get()) {
                                    output.flush()
                                    clearPartialFiles(model)
                                    return emit(
                                        Snapshot(
                                            state = State.IDLE,
                                            modelId = model.id,
                                            downloadedBytes = 0L,
                                            totalBytes = model.expectedBytes,
                                        ),
                                    )
                                }
                                if (pauseRequested.get()) {
                                    output.flush()
                                    return emit(
                                        Snapshot(
                                            state = State.PAUSED,
                                            modelId = model.id,
                                            downloadedBytes = written,
                                            totalBytes = model.expectedBytes,
                                        ),
                                    )
                                }
                                val read = input.read(buf)
                                if (read < 0) break
                                written += read
                                if (written > model.expectedBytes) {
                                    output.flush()
                                    clearPartialFiles(model)
                                    throw DownloadProtocolException(
                                        "size_overflow",
                                        "Download exceeded pinned model size (${model.expectedBytes} bytes).",
                                    )
                                }
                                output.write(buf, 0, read)
                                digest.update(buf, 0, read)
                                val now = System.currentTimeMillis()
                                if (now - lastEmitMs >= 200L || written == model.expectedBytes) {
                                    lastEmitMs = now
                                    emit(
                                        Snapshot(
                                            state = State.DOWNLOADING,
                                            modelId = model.id,
                                            downloadedBytes = written,
                                            totalBytes = model.expectedBytes,
                                        ),
                                    )
                                }
                            }
                            output.flush()
                            output.fd.sync()
                        }
                    }

                    if (written != model.expectedBytes) {
                        // Preserve partial on unexpected EOF so the user can resume cleanly.
                        return emit(
                            Snapshot(
                                state = State.ERROR,
                                modelId = model.id,
                                downloadedBytes = written,
                                totalBytes = model.expectedBytes,
                                errorCode = "truncated_stream",
                                errorMessage = "Download interrupted at $written of ${model.expectedBytes} bytes. Tap Resume to continue.",
                            ),
                        )
                    }
                    break
                } finally {
                    activeConnection.compareAndSet(conn, null)
                    conn.disconnect()
                }
            }

            // Full size + SHA-256 verification before atomic publish.
            emit(
                Snapshot(
                    state = State.VERIFYING,
                    modelId = model.id,
                    downloadedBytes = model.expectedBytes,
                    totalBytes = model.expectedBytes,
                ),
            )

            val partFile = paths.modelPartialFile(model)
            val actualLength = partFile.length()
            if (actualLength != model.expectedBytes) {
                clearPartialFiles(model)
                return emit(
                    Snapshot(
                        state = State.ERROR,
                        modelId = model.id,
                        downloadedBytes = 0L,
                        totalBytes = model.expectedBytes,
                        errorCode = "size_mismatch",
                        errorMessage = "Downloaded file size ($actualLength bytes) does not match pinned ${model.expectedBytes} bytes.",
                    ),
                )
            }

            val actualSha = streamDigest?.let { hex(it.digest()) } ?: sha256File(partFile)
            if (!actualSha.equals(model.expectedSha256, ignoreCase = true)) {
                clearPartialFiles(model)
                return emit(
                    Snapshot(
                        state = State.ERROR,
                        modelId = model.id,
                        downloadedBytes = 0L,
                        totalBytes = model.expectedBytes,
                        errorCode = "sha256_mismatch",
                        errorMessage = "Downloaded model checksum mismatch; partial file discarded.",
                    ),
                )
            }

            val finalFile = paths.modelFile(model)
            // The old marker would describe the old file; drop it first so a
            // crash mid-publish re-verifies instead of trusting it.
            paths.modelVerifiedMarker(model).delete()
            if (!publishReplacing(partFile, finalFile)) {
                clearPartialFiles(model)
                return emit(
                    Snapshot(
                        state = State.ERROR,
                        modelId = model.id,
                        downloadedBytes = 0L,
                        totalBytes = model.expectedBytes,
                        errorCode = "publish_failed",
                        errorMessage = "Could not move verified model into app-private storage.",
                    ),
                )
            }
            paths.modelMetaFile(model).delete()
            writeVerifiedMarker(paths.modelVerifiedMarker(model), model)

            return emit(
                Snapshot(
                    state = State.READY,
                    modelId = model.id,
                    downloadedBytes = model.expectedBytes,
                    totalBytes = model.expectedBytes,
                ),
            )
        } catch (e: DownloadProtocolException) {
            val partLen = paths.modelPartialFile(model).let { if (it.isFile) it.length() else 0L }
            return emit(
                Snapshot(
                    state = State.ERROR,
                    modelId = model.id,
                    downloadedBytes = partLen.coerceAtMost(model.expectedBytes),
                    totalBytes = model.expectedBytes,
                    errorCode = e.code,
                    errorMessage = e.message ?: "Download failed.",
                ),
            )
        } catch (e: IOException) {
            if (cancelRequested.get()) {
                clearPartialFiles(model)
                return emit(
                    Snapshot(
                        state = State.IDLE,
                        modelId = model.id,
                        downloadedBytes = 0L,
                        totalBytes = model.expectedBytes,
                    ),
                )
            }
            if (pauseRequested.get()) {
                val partLen = paths.modelPartialFile(model).let { if (it.isFile) it.length() else 0L }
                return emit(
                    Snapshot(
                        state = State.PAUSED,
                        modelId = model.id,
                        downloadedBytes = partLen.coerceAtMost(model.expectedBytes),
                        totalBytes = model.expectedBytes,
                    ),
                )
            }
            // Preserve partial bytes on transient network errors so user can retry/resume.
            val partLen = paths.modelPartialFile(model).let { if (it.isFile) it.length() else 0L }
            return emit(
                Snapshot(
                    state = State.ERROR,
                    modelId = model.id,
                    downloadedBytes = partLen.coerceAtMost(model.expectedBytes),
                    totalBytes = model.expectedBytes,
                    errorCode = "network_error",
                    errorMessage = e.message ?: "Network error while downloading model.",
                ),
            )
        } finally {
            active.set(false)
        }
    }

    private fun validateUrlPolicy(rawUrl: String) {
        val uri = URI(rawUrl)
        val scheme = uri.scheme?.lowercase() ?: ""
        if (scheme == "https") return
        if (allowLoopbackHttpForTests && scheme == "http" && isLoopbackHost(uri.host)) return
        throw DownloadProtocolException("insecure_url", "Refused non-HTTPS model URL.")
    }

    private fun isLoopbackHost(host: String?): Boolean {
        val h = host?.trim()?.lowercase() ?: return false
        return h == "127.0.0.1" || h == "localhost" || h == "::1"
    }

    private fun openFollowingSafeRedirects(initialUrl: String, resumeOffset: Long): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0 until 6) {
            validateUrlPolicy(currentUrl)
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = connectTimeoutMs
                readTimeout = readTimeoutMs
                requestMethod = "GET"
                setRequestProperty("User-Agent", "ares-local-runtime/1.0")
                setRequestProperty("Accept-Encoding", "identity")
                if (resumeOffset > 0L) {
                    setRequestProperty("Range", "bytes=$resumeOffset-")
                }
            }
            val code = conn.responseCode
            if (code in setOf(301, 302, 303, 307, 308)) {
                val location = conn.getHeaderField("Location")
                conn.disconnect()
                if (location.isNullOrBlank()) {
                    throw DownloadProtocolException("bad_redirect", "Redirect missing Location header.")
                }
                val resolved = URI(currentUrl).resolve(location).toString()
                // Never allow HTTPS -> HTTP downgrade on redirect.
                if (currentUrl.startsWith("https://", ignoreCase = true) &&
                    !resolved.startsWith("https://", ignoreCase = true)
                ) {
                    throw DownloadProtocolException("insecure_redirect", "Refused redirect from HTTPS to non-HTTPS URL.")
                }
                currentUrl = resolved
                continue
            }
            return conn
        }
        throw DownloadProtocolException("too_many_redirects", "Too many HTTP redirects while downloading model.")
    }

    private fun clearPartialFiles(model: PinnedLocalModel) {
        synchronized(lock) {
            model.downloadTargets().forEach { artifact ->
                paths.modelPartialFile(artifact).delete()
                paths.modelMetaFile(artifact).delete()
            }
        }
    }

    private data class PartialMeta(val modelId: String, val etag: String, val totalBytes: Long)

    private fun readMeta(file: File): PartialMeta? {
        if (!file.isFile) return null
        return try {
            val obj = JSONObject(file.readText(Charsets.UTF_8))
            PartialMeta(
                modelId = obj.optString("model_id", ""),
                etag = obj.optString("etag", ""),
                totalBytes = obj.optLong("total_bytes", -1L),
            )
        } catch (_: Throwable) {
            null
        }
    }

    private fun writeMeta(file: File, meta: PartialMeta) {
        val obj = JSONObject()
            .put("model_id", meta.modelId)
            .put("etag", meta.etag)
            .put("total_bytes", meta.totalBytes)
        file.parentFile?.mkdirs()
        file.writeText(obj.toString(), Charsets.UTF_8)
    }

    class DownloadProtocolException(val code: String, message: String) : RuntimeException(message)

    companion object {
        private val CONTENT_RANGE_REGEX = Regex("^bytes (\\d+)-(\\d+)/(\\d+)$")

        fun strongEtag(raw: String?): String {
            val v = raw?.trim() ?: return ""
            // Weak ETags (W/"...") are not valid for byte-range identity verification.
            return if (v.startsWith("\"") && v.endsWith("\"") && v.length >= 2) v else ""
        }

        fun validateContentRange(
            header: String,
            expectedStart: Long,
            expectedTotal: Long,
            contentLengthHeader: String?,
        ): Boolean {
            val m = CONTENT_RANGE_REGEX.matchEntire(header.trim()) ?: return false
            val first = m.groupValues[1].toLongOrNull() ?: return false
            val last = m.groupValues[2].toLongOrNull() ?: return false
            val total = m.groupValues[3].toLongOrNull() ?: return false
            if (first != expectedStart) return false
            if (total != expectedTotal) return false
            if (last != expectedTotal - 1L) return false
            if (last < first) return false
            val expectedLen = last - first + 1L
            if (!contentLengthHeader.isNullOrBlank()) {
                val cl = contentLengthHeader.trim().toLongOrNull() ?: return false
                if (cl != expectedLen) return false
            }
            return true
        }

        private fun hex(bytes: ByteArray): String = bytes.joinToString("") { "%02x".format(it) }

        /** Feeds exactly the first [length] bytes of [file] into [digest]. */
        internal fun hashPrefix(file: File, length: Long, digest: MessageDigest) {
            val buf = ByteArray(1024 * 1024)
            var remaining = length
            FileInputStream(file).use { input ->
                while (remaining > 0L) {
                    val read = input.read(buf, 0, minOf(buf.size.toLong(), remaining).toInt())
                    if (read < 0) throw IOException("Partial file shorter than its resume offset.")
                    digest.update(buf, 0, read)
                    remaining -= read
                }
            }
        }

        /**
         * Moves [source] over [target] in one step. An existing [target] stays
         * in place until the replacement succeeds; it is never deleted first.
         */
        internal fun publishReplacing(source: File, target: File): Boolean = try {
            try {
                Files.move(
                    source.toPath(),
                    target.toPath(),
                    StandardCopyOption.ATOMIC_MOVE,
                    StandardCopyOption.REPLACE_EXISTING,
                )
            } catch (_: AtomicMoveNotSupportedException) {
                Files.move(source.toPath(), target.toPath(), StandardCopyOption.REPLACE_EXISTING)
            }
            true
        } catch (_: IOException) {
            false
        }

        fun sha256File(file: File): String {
            val md = MessageDigest.getInstance("SHA-256")
            val buf = ByteArray(1024 * 1024)
            FileInputStream(file).use { input ->
                while (true) {
                    val read = input.read(buf)
                    if (read < 0) break
                    md.update(buf, 0, read)
                }
            }
            return md.digest().joinToString("") { "%02x".format(it) }
        }
    }
}
