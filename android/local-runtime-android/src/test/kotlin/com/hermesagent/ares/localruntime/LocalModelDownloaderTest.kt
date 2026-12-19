package com.hermesagent.ares.localruntime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.ServerSocket
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/** Minimal stdlib-only loopback HTTP/1.1 test server (no com.sun.* dependency). */
private class LoopbackHttpTestServer(
    private val handler: (reqHeaders: Map<String, String>, callNum: Int) -> HttpResponseSpec,
) : AutoCloseable {
    data class HttpResponseSpec(
        val status: Int,
        val headers: Map<String, String> = emptyMap(),
        val body: ByteArray = ByteArray(0),
    )

    private val server = ServerSocket(0, 16, InetAddress.getByName("127.0.0.1"))
    private val running = AtomicBoolean(true)
    private val counter = AtomicInteger(0)
    val port: Int get() = server.localPort
    val requestCount: Int get() = counter.get()

    private val thread = Thread {
        while (running.get()) {
            val socket = try {
                server.accept()
            } catch (_: Throwable) {
                break
            }
            try {
                socket.use { s ->
                    val reader = BufferedReader(InputStreamReader(s.getInputStream(), Charsets.ISO_8859_1))
                    reader.readLine() ?: return@use
                    val headers = mutableMapOf<String, String>()
                    while (true) {
                        val line = reader.readLine() ?: break
                        if (line.isEmpty()) break
                        val idx = line.indexOf(':')
                        if (idx > 0) {
                            headers[line.substring(0, idx).trim().lowercase()] = line.substring(idx + 1).trim()
                        }
                    }
                    val resp = handler(headers, counter.incrementAndGet())
                    val out = s.getOutputStream()
                    val reason = when (resp.status) {
                        200 -> "OK"
                        206 -> "Partial Content"
                        302 -> "Found"
                        416 -> "Range Not Satisfiable"
                        else -> "Status"
                    }
                    val sb = StringBuilder()
                    sb.append("HTTP/1.1 ${resp.status} $reason\r\n")
                    sb.append("Connection: close\r\n")
                    if (!resp.headers.keys.any { it.equals("Content-Length", ignoreCase = true) }) {
                        sb.append("Content-Length: ${resp.body.size}\r\n")
                    }
                    for ((k, v) in resp.headers) {
                        sb.append("$k: $v\r\n")
                    }
                    sb.append("\r\n")
                    out.write(sb.toString().toByteArray(Charsets.ISO_8859_1))
                    if (resp.body.isNotEmpty()) {
                        out.write(resp.body)
                    }
                    out.flush()
                }
            } catch (_: Throwable) {
                // Ignore client disconnect during tests.
            }
        }
    }.apply {
        isDaemon = true
        start()
    }

    override fun close() {
        running.set(false)
        runCatching { server.close() }
        thread.join(2000)
    }
}

class LocalModelDownloaderTest {

    @get:Rule
    val tempFolder = TemporaryFolder()

    private fun sha256Hex(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }

    private fun makeModel(payload: ByteArray, url: String, shaOverride: String? = null, sizeOverride: Long? = null) =
        PinnedLocalModel(
            id = "test-model",
            displayName = "Test Model",
            filename = "test-model.gguf",
            repository = "https://example.invalid/test",
            revision = "0000000000000000000000000000000000000000",
            downloadUrl = url,
            expectedBytes = sizeOverride ?: payload.size.toLong(),
            expectedSha256 = shaOverride ?: sha256Hex(payload),
            license = "Apache-2.0",
            fp16KvBytesAt4096 = 1024L,
            estimatedMinRuntimeRamBytes = 1024L,
        )

    @Test
    fun downloadsVerifiesSha256AndPublishesAtomically() {
        val payload = ByteArray(128 * 1024) { (it % 251).toByte() }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(
                status = 200,
                headers = mapOf("ETag" to "\"etag-v1\""),
                body = payload,
            )
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/model.gguf")

            val snap = downloader.downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.READY, snap.state)
            assertEquals(payload.size.toLong(), snap.downloadedBytes)
            assertTrue(paths.modelFile(model).isFile)
            assertFalse(paths.modelPartialFile(model).exists())
            assertTrue(downloader.verifyInstalledModel(model))
        }
    }

    @Test
    fun rejectsSha256MismatchAndNeverClaimsReady() {
        val payload = "corrupted-model-bytes".toByteArray()
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(status = 200, body = payload)
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-sha"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(
                payload,
                "http://127.0.0.1:${server.port}/bad.gguf",
                shaOverride = "0".repeat(64),
            )

            val snap = downloader.downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.ERROR, snap.state)
            assertEquals("sha256_mismatch", snap.errorCode)
            assertFalse(paths.modelFile(model).exists())
            assertFalse(paths.modelPartialFile(model).exists())
            assertFalse(downloader.verifyInstalledModel(model))
        }
    }

    @Test
    fun resumesFromPartialWith206AndMatchingEtag() {
        val payload = ByteArray(96 * 1024) { ((it * 7) % 256).toByte() }
        LoopbackHttpTestServer { headers, _ ->
            val range = headers["range"]
            if (range != null && range.startsWith("bytes=")) {
                val start = range.removePrefix("bytes=").removeSuffix("-").toInt()
                val slice = payload.copyOfRange(start, payload.size)
                LoopbackHttpTestServer.HttpResponseSpec(
                    status = 206,
                    headers = mapOf(
                        "ETag" to "\"strong-1\"",
                        "Content-Range" to "bytes $start-${payload.size - 1}/${payload.size}",
                    ),
                    body = slice,
                )
            } else {
                LoopbackHttpTestServer.HttpResponseSpec(
                    status = 200,
                    headers = mapOf("ETag" to "\"strong-1\""),
                    body = payload,
                )
            }
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-resume"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/resume.gguf")

            paths.modelsDir.mkdirs()
            val half = payload.size / 2
            paths.modelPartialFile(model).writeBytes(payload.copyOfRange(0, half))
            paths.modelMetaFile(model).writeText(
                """{"model_id":"test-model","etag":"\"strong-1\"","total_bytes":${payload.size}}""",
            )

            val snap = downloader.downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.READY, snap.state)
            assertEquals(1, server.requestCount)
            assertTrue(paths.modelFile(model).readBytes().contentEquals(payload))
        }
    }

    @Test
    fun restartsCleanlyFromZeroOnEtagMismatchOrMalformedRange() {
        val payload = ByteArray(64 * 1024) { ((it * 13) % 256).toByte() }
        LoopbackHttpTestServer { headers, call ->
            if (call == 1 && headers.containsKey("range")) {
                LoopbackHttpTestServer.HttpResponseSpec(
                    status = 206,
                    headers = mapOf(
                        "ETag" to "\"new-etag-v2\"",
                        "Content-Range" to "bytes 0-10/999999",
                    ),
                    body = ByteArray(11),
                )
            } else {
                LoopbackHttpTestServer.HttpResponseSpec(
                    status = 200,
                    headers = mapOf("ETag" to "\"new-etag-v2\""),
                    body = payload,
                )
            }
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-etag"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/etag-change.gguf")

            paths.modelsDir.mkdirs()
            paths.modelPartialFile(model).writeBytes(ByteArray(1024) { 0x55 })
            paths.modelMetaFile(model).writeText(
                """{"model_id":"test-model","etag":"\"old-etag-v1\"","total_bytes":${payload.size}}""",
            )

            val snap = downloader.downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.READY, snap.state)
            assertEquals(2, server.requestCount)
            assertTrue(paths.modelFile(model).readBytes().contentEquals(payload))
        }
    }

    @Test
    fun pausesWithDurablePartialAndFreshDownloaderResumesRealHttp() {
        val payload = ByteArray(1024 * 1024) { (it % 251).toByte() }
        LoopbackHttpTestServer { headers, _ ->
            val offset = headers["range"]?.removePrefix("bytes=")?.removeSuffix("-")?.toInt() ?: 0
            LoopbackHttpTestServer.HttpResponseSpec(
                status = if (offset > 0) 206 else 200,
                headers = if (offset > 0) mapOf("ETag" to "\"pause-v1\"",
                    "Content-Range" to "bytes $offset-${payload.size - 1}/${payload.size}")
                    else mapOf("ETag" to "\"pause-v1\""),
                body = payload.copyOfRange(offset, payload.size),
            )
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-pause"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/pause.gguf")
            val paused = downloader.downloadBlocking(model) { progress ->
                if (progress.state == LocalModelDownloader.State.DOWNLOADING && progress.downloadedBytes > 0) {
                    downloader.pause()
                }
            }
            assertEquals(LocalModelDownloader.State.PAUSED, paused.state)
            assertTrue(paths.modelPartialFile(model).length() > 0)
            assertFalse(paths.modelFile(model).exists())
            val resumed = LocalModelDownloader(paths, allowLoopbackHttpForTests = true).downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.READY, resumed.state)
            assertEquals(2, server.requestCount)
            assertTrue(paths.modelFile(model).readBytes().contentEquals(payload))
        }
    }

    @Test
    fun cancelDuringRealHttpRemovesPartialAndNeverPublishes() {
        val payload = ByteArray(1024 * 1024) { (it % 251).toByte() }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(200, body = payload)
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-cancel"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/cancel.gguf")
            val result = downloader.downloadBlocking(model) { progress ->
                if (progress.state == LocalModelDownloader.State.DOWNLOADING && progress.downloadedBytes > 0) {
                    downloader.cancel(model)
                }
            }
            assertEquals(LocalModelDownloader.State.IDLE, result.state)
            assertFalse(paths.modelFile(model).exists())
            assertFalse(paths.modelPartialFile(model).exists())
            assertFalse(paths.modelMetaFile(model).exists())
        }
    }

    @Test
    fun interruptedHttpPreservesPartialButNeverClaimsReady() {
        val payload = ByteArray(128 * 1024) { (it % 251).toByte() }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(200,
                headers = mapOf("Content-Length" to payload.size.toString(), "ETag" to "\"interrupted\""),
                body = payload.copyOfRange(0, payload.size / 2))
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-interrupted"))
            val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/interrupted.gguf")
            val result = downloader.downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.ERROR, result.state)
            assertTrue(paths.modelPartialFile(model).length() > 0)
            assertFalse(paths.modelFile(model).exists())
            assertFalse(downloader.verifyInstalledModel(model))
        }
    }

    @Test
    fun downloadsAndVerifiesTargetAndMtpCompanionAsOneResumableBundle() {
        val targetPayload = ByteArray(32 * 1024) { (it % 239).toByte() }
        val draftPayload = ByteArray(16 * 1024) { ((it * 3) % 241).toByte() }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(200, body = targetPayload)
        }.use { targetServer ->
            LoopbackHttpTestServer { _, _ ->
                LoopbackHttpTestServer.HttpResponseSpec(200, body = draftPayload)
            }.use { draftServer ->
                val paths = LocalRuntimePaths(tempFolder.newFolder("files-mtp-bundle"))
                val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
                val base = makeModel(targetPayload, "http://127.0.0.1:${targetServer.port}/target.gguf")
                val model = base.copy(
                    draftFilename = "draft.gguf",
                    draftDownloadUrl = "http://127.0.0.1:${draftServer.port}/draft.gguf",
                    draftExpectedBytes = draftPayload.size.toLong(),
                    draftExpectedSha256 = sha256Hex(draftPayload),
                )
                val progress = mutableListOf<LocalModelDownloader.Snapshot>()
                val result = downloader.downloadBlocking(model) { progress.add(it) }
                assertEquals(LocalModelDownloader.State.READY, result.state)
                assertEquals(model.totalDownloadBytes, result.totalBytes)
                assertEquals(model.totalDownloadBytes, result.downloadedBytes)
                assertTrue(progress.all { it.totalBytes == model.totalDownloadBytes })
                assertTrue(downloader.verifyInstalledModel(model))
                assertTrue(paths.modelFile(model).readBytes().contentEquals(targetPayload))
                assertTrue(paths.draftModelFile(model)!!.readBytes().contentEquals(draftPayload))
                assertTrue(downloader.deleteInstalled(model))
                assertFalse(paths.modelFile(model).exists())
                assertFalse(paths.draftModelFile(model)!!.exists())
            }
        }
    }

    @Test
    fun cancelBetweenTargetAndMtpCompanionIsNotSwallowed() {
        val targetPayload = ByteArray(4096) { 7 }
        val draftPayload = ByteArray(4096) { 9 }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(200, body = targetPayload)
        }.use { targetServer ->
            LoopbackHttpTestServer { _, _ ->
                LoopbackHttpTestServer.HttpResponseSpec(200, body = draftPayload)
            }.use { draftServer ->
                val paths = LocalRuntimePaths(tempFolder.newFolder("files-cancel-between"))
                val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = true)
                val base = makeModel(targetPayload, "http://127.0.0.1:${targetServer.port}/target.gguf")
                val model = base.copy(
                    draftFilename = "draft.gguf",
                    draftDownloadUrl = "http://127.0.0.1:${draftServer.port}/draft.gguf",
                    draftExpectedBytes = draftPayload.size.toLong(),
                    draftExpectedSha256 = sha256Hex(draftPayload),
                )
                var cancelled = false
                val result = downloader.downloadBlocking(model) { snapshot ->
                    if (!cancelled && snapshot.state == LocalModelDownloader.State.READY &&
                        snapshot.downloadedBytes == model.expectedBytes) {
                        cancelled = true
                        downloader.cancel(model)
                    }
                }
                assertTrue(cancelled)
                assertEquals(LocalModelDownloader.State.IDLE, result.state)
                assertTrue(paths.modelFile(model).isFile)
                assertFalse(paths.draftModelFile(model)!!.exists())
                assertEquals(0, draftServer.requestCount)
            }
        }
    }

    @Test
    fun removesOnlyAllowListedSupersededQwen4DraftFiles() {
        val paths = LocalRuntimePaths(tempFolder.newFolder("files-superseded-mtp"))
        val downloader = LocalModelDownloader(paths)
        val model = LocalRuntimeCatalog.QWEN4_35B_A3B_TARKH_96E
        paths.modelsDir.mkdirs()
        val oldName = "mtp-Qwen4-35B-A3B-Q4_0.gguf"
        val stale = listOf(
            oldName,
            "$oldName.part",
            "$oldName.part.meta.json",
            "$oldName.verified.sha256",
        ).map { java.io.File(paths.modelsDir, it).apply { writeText("stale") } }
        val target = paths.modelFile(model).apply { writeText("target") }
        val updatedDraft = paths.draftModelFile(model)!!.apply { writeText("updated") }
        val unrelated = java.io.File(paths.modelsDir, "unrelated.gguf").apply { writeText("keep") }

        assertTrue(downloader.deleteSupersededArtifacts(model))
        assertTrue(stale.none { it.exists() })
        assertTrue(target.isFile)
        assertTrue(updatedDraft.isFile)
        assertTrue(unrelated.isFile)
    }

    @Test
    fun refusesNonHttpsUrlWhenLoopbackTestOverrideDisabled() {
        val payload = "hello".toByteArray()
        val paths = LocalRuntimePaths(tempFolder.newFolder("files-https"))
        val downloader = LocalModelDownloader(paths, allowLoopbackHttpForTests = false)
        val model = makeModel(payload, "http://127.0.0.1:8080/model.gguf")

        val snap = downloader.downloadBlocking(model)
        assertEquals(LocalModelDownloader.State.ERROR, snap.state)
        assertEquals("insecure_url", snap.errorCode)
        assertFalse(paths.modelFile(model).exists())
    }

    @Test
    fun replacesACorruptInstalledModelOnlyAfterTheNewOneVerifies() {
        val payload = ByteArray(64 * 1024) { (it % 239).toByte() }
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(status = 200, body = payload)
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-replace"))
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/replace.gguf")
            paths.modelsDir.mkdirs()
            paths.modelFile(model).writeBytes(ByteArray(payload.size) { 1 })

            val snap = LocalModelDownloader(paths, allowLoopbackHttpForTests = true).downloadBlocking(model)
            assertEquals(LocalModelDownloader.State.READY, snap.state)
            assertTrue(paths.modelFile(model).readBytes().contentEquals(payload))
            assertFalse(paths.modelPartialFile(model).exists())
        }
    }

    @Test
    fun aFailedReplacementKeepsTheInstalledModel() {
        val payload = "good bytes".toByteArray()
        LoopbackHttpTestServer { _, _ ->
            LoopbackHttpTestServer.HttpResponseSpec(status = 200, body = "evil bytes".toByteArray())
        }.use { server ->
            val paths = LocalRuntimePaths(tempFolder.newFolder("files-keep"))
            val model = makeModel(payload, "http://127.0.0.1:${server.port}/keep.gguf")
            paths.modelsDir.mkdirs()
            val old = "old bytes!".toByteArray()
            paths.modelFile(model).writeBytes(old)

            val snap = LocalModelDownloader(paths, allowLoopbackHttpForTests = true).downloadBlocking(model)
            assertEquals("sha256_mismatch", snap.errorCode)
            assertTrue(paths.modelFile(model).readBytes().contentEquals(old))
        }
    }

    @Test
    fun publishReplacingNeverDeletesTheTargetWhenTheMoveFails() {
        val dir = tempFolder.newFolder("publish")
        val target = java.io.File(dir, "model.gguf").apply { writeText("installed") }
        val missing = java.io.File(dir, "missing.part")
        assertFalse(LocalModelDownloader.publishReplacing(missing, target))
        assertEquals("installed", target.readText())
    }

    @Test
    fun prefixHashPlusStreamedBytesEqualsTheWholeFileHash() {
        val bytes = ByteArray(300_000) { (it * 31 % 256).toByte() }
        val file = java.io.File(tempFolder.newFolder("prefix"), "part").apply { writeBytes(bytes) }
        val digest = MessageDigest.getInstance("SHA-256")
        LocalModelDownloader.hashPrefix(file, 123_457L, digest)
        digest.update(bytes, 123_457, bytes.size - 123_457)
        assertEquals(
            sha256Hex(bytes),
            digest.digest().joinToString("") { "%02x".format(it) },
        )
    }
}
