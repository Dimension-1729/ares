import XCTest
import UIKit
@testable import Runner

final class AresLocalRuntimeContractTests: XCTestCase {
  func testPersistedConversationAfterProcessRestart() throws {
    guard ProcessInfo.processInfo.environment["ARES_RUN_IOS_PERSISTENCE"] == "1" else {
      throw XCTSkip("Run after E2E in a separate test-host process")
    }
    let reportPath = ProcessInfo.processInfo.environment["ARES_E2E_REPORT_PATH"]!
    let previous = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: reportPath))) as! [String: Any]
    let turn = previous["hermes_ws_turn"] as! [String: Any]
    let sessionID = turn["stored_session_id"] as! String
    let bridge = AresLocalRuntimeBridge.shared
    let started = expectation(description: "Cold process runtime start")
    var endpoint: [String: Any] = [:]
    bridge.startRuntime(modelId: nil) { endpoint = $0; started.fulfill() }
    wait(for: [started], timeout: 120)
    XCTAssertEqual(endpoint["ok"] as? Bool, true)
    let port = endpoint["port"] as! Int
    let token = endpoint["token"] as! String
    var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/sessions/\(sessionID)/messages")!)
    request.setValue(token, forHTTPHeaderField: "X-Hermes-Session-Token")
    let readBack = expectation(description: "Read durable history")
    var body = ""
    var status = 0
    URLSession.shared.dataTask(with: request) { data, response, _ in
      body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
      status = (response as? HTTPURLResponse)?.statusCode ?? 0
      readBack.fulfill()
    }.resume()
    wait(for: [readBack], timeout: 30)
    XCTAssertEqual(status, 200)
    XCTAssertTrue(body.contains("PINEAPPLE"), "Persisted conversation missing")
    let stopped = expectation(description: "Stop")
    bridge.stopRuntime { _ in stopped.fulfill() }
    wait(for: [stopped], timeout: 30)
    let receipt: [String: Any] = ["session_id": sessionID, "http_status": status, "persisted_reply": body.contains("PINEAPPLE"), "process_id": ProcessInfo.processInfo.processIdentifier]
    try JSONSerialization.data(withJSONObject: receipt, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: reportPath + ".persistence.json"))
  }

  func testCloudOnlyRuntimeWithoutDownloadedModel() throws {
    guard ProcessInfo.processInfo.environment["ARES_RUN_IOS_E2E"] == "1" else {
      throw XCTSkip("Opt-in embedded no-model proof")
    }
    let downloader = AresLocalModelDownloader()
    XCTAssertTrue(downloader.deleteModel(AresLocalRuntimeCatalog.qwen3_0_6bQ8))
    let bridge = AresLocalRuntimeBridge.shared
    let start = expectation(description: "Cloud-only start without weights")
    var result: [String: Any] = [:]
    bridge.startRuntime(modelId: nil) { result = $0; start.fulfill() }
    wait(for: [start], timeout: 120)
    XCTAssertEqual(result["ok"] as? Bool, true)
    XCTAssertEqual(result["localModelLoaded"] as? Bool, false)
    XCTAssertEqual(bridge.pythonRuntimeStatus()["model_loaded"] as? Bool, false)
    XCTAssertEqual(bridge.runSelftest()["ok"] as? Bool, true)
    let stop = expectation(description: "Stop cloud-only runtime")
    bridge.stopRuntime { _ in stop.fulfill() }
    wait(for: [stop], timeout: 30)
  }

  func testDefaultCatalogPinMatchesAndroid() {
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    XCTAssertEqual(model.id, "qwen3-0.6b-q8_0")
    XCTAssertEqual(model.filename, "Qwen3-0.6B-Q8_0.gguf")
    XCTAssertEqual(model.expectedBytes, 639_446_688)
    XCTAssertEqual(model.expectedSha256, "9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031")
    XCTAssertEqual(model.license, "Apache-2.0")
    XCTAssertFalse(model.supportsTools)
    XCTAssertEqual(AresLocalRuntimeCatalog.model(byId: nil), model)
    XCTAssertNil(AresLocalRuntimeCatalog.model(byId: "unknown-id"))
  }

  func testContextLengthThresholdsMatchAndroid() {
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    XCTAssertEqual(
      AresLocalRuntimeCatalog.recommendedContextLength(
        model: model, totalRamBytes: 4_000_000_000, availableRamBytes: 3_000_000_000
      ),
      2048
    )
    XCTAssertEqual(
      AresLocalRuntimeCatalog.recommendedContextLength(
        model: model, totalRamBytes: 6_000_000_000, availableRamBytes: 1_500_000_000
      ),
      2048
    )
    XCTAssertEqual(
      AresLocalRuntimeCatalog.recommendedContextLength(
        model: model, totalRamBytes: 6_000_000_000, availableRamBytes: 3_000_000_000
      ),
      2048
    )
  }

  func testPreflightRejectsUnsupportedAbiOrOldOs() {
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    let nonArm = AresDevicePreflight.evaluate(
      model: model, isArm64: false, osMajorVersion: 18,
      totalRamBytes: 6_000_000_000, availableRamBytes: 3_000_000_000,
      freeStorageBytes: 10_000_000_000, activeProcessorCount: 6
    )
    XCTAssertFalse(nonArm.supported)
    XCTAssertEqual(nonArm.unsupportedReason, "unsupported_abi")

    let oldOs = AresDevicePreflight.evaluate(
      model: model, isArm64: true, osMajorVersion: 15,
      totalRamBytes: 6_000_000_000, availableRamBytes: 3_000_000_000,
      freeStorageBytes: 10_000_000_000, activeProcessorCount: 6
    )
    XCTAssertFalse(oldOs.supported)
    XCTAssertEqual(oldOs.unsupportedReason, "unsupported_os")

    let ok = AresDevicePreflight.evaluate(
      model: model, isArm64: true, osMajorVersion: 18,
      totalRamBytes: 6_000_000_000, availableRamBytes: 3_000_000_000,
      freeStorageBytes: 10_000_000_000, activeProcessorCount: 6
    )
    XCTAssertTrue(ok.supported)
    XCTAssertNil(ok.unsupportedReason)
    XCTAssertEqual(ok.recommendedContextLength, 2048)
    XCTAssertEqual(ok.recommendedThreads, 4)
    XCTAssertTrue(ok.storageSufficient)
    XCTAssertTrue(ok.memorySufficient)
  }

  func testStatusMapNeverContainsTokenAndReflectsRunningState() {
    let snap = AresRuntimeSnapshot(
      supported: true, runtimeState: "running", port: 54321, nCtx: 2048,
      localModelLoaded: true, generation: 3
    )
    let dl = AresDownloadSnapshot(
      state: .ready, downloadedBytes: 639_446_688, totalBytes: 639_446_688,
      errorCode: nil, errorMessage: nil
    )
    let map = AresLocalRuntimeContract.statusMap(runtime: snap, modelId: "qwen3-0.6b-q8_0", download: dl)
    XCTAssertEqual(map["running"] as? Bool, true)
    XCTAssertEqual(map["port"] as? Int, 54321)
    XCTAssertEqual(map["nCtx"] as? Int, 2048)
    XCTAssertEqual(map["modelInstalled"] as? Bool, true)
    XCTAssertEqual(map["localModelLoaded"] as? Bool, true)
    XCTAssertEqual(map["backgroundEnabled"] as? Bool, false)
    XCTAssertNil(map["token"])
  }

  func testStartReplyMappingAndBackgroundUnavailable() {
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    let okReply = AresLocalRuntimeContract.startReply(
      python: [
        "ok": true,
        "port": 49152,
        "token": "secret-tok-xyz",
        "n_ctx": 2048,
        "model_loaded": true,
        "default_provider": "ares-local",
      ],
      model: model,
      defaultCtx: 2048,
      generation: 7
    )
    XCTAssertEqual(okReply["ok"] as? Bool, true)
    XCTAssertEqual(okReply["port"] as? Int, 49152)
    XCTAssertEqual(okReply["token"] as? String, "secret-tok-xyz")
    XCTAssertEqual(okReply["localModelLoaded"] as? Bool, true)
    XCTAssertEqual(okReply["pythonCliReady"] as? Bool, false)
    XCTAssertEqual(okReply["generation"] as? Int64, 7)

    let missingToken = AresLocalRuntimeContract.startReply(
      python: ["ok": true, "port": 49152],
      model: model,
      defaultCtx: 2048,
      generation: 8
    )
    XCTAssertEqual(missingToken["ok"] as? Bool, false)
    XCTAssertEqual(missingToken["errorCode"] as? String, "invalid_endpoint")

    let bg = AresLocalRuntimeContract.backgroundEnabledReply(status: ["running": true])
    XCTAssertEqual(bg["ok"] as? Bool, false)
    XCTAssertEqual(bg["enabled"] as? Bool, false)
    XCTAssertEqual(bg["errorCode"] as? String, "unavailable")
  }

  func testCapabilitiesAndRuntimeCapabilitiesMatchContract() {
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    let pf = AresDevicePreflight.evaluate(
      model: model, isArm64: true, osMajorVersion: 18,
      totalRamBytes: 6_000_000_000, availableRamBytes: 3_000_000_000,
      freeStorageBytes: 10_000_000_000, activeProcessorCount: 6
    )
    let caps = AresLocalRuntimeContract.capabilitiesMap(selected: model, preflight: pf) { _ in pf }
    XCTAssertEqual(caps["supported"] as? Bool, true)
    XCTAssertEqual(caps["buildEnabled"] as? Bool, true)
    XCTAssertEqual(caps["platform"] as? String, "ios")
    XCTAssertEqual(caps["basicChatTextOnly"] as? Bool, false)
    XCTAssertEqual(caps["singlePinnedModelOnly"] as? Bool, true)

    let rtCaps = AresLocalRuntimeContract.runtimeCapabilitiesMap(selectedModelId: model.id, pythonReady: true)
    XCTAssertEqual(rtCaps["profile"] as? String, "mobile-full")
    XCTAssertEqual(rtCaps["backgroundSupported"] as? Bool, false)
    XCTAssertEqual(rtCaps["pythonLauncherPresent"] as? Bool, false)
    XCTAssertEqual(rtCaps["embeddedPythonReady"] as? Bool, true)
  }

  /// Full in-simulator E2E proof: real HTTP download/pause/cancel, embedded CPython 3.14,
  /// all native iOS wheels, Hermes dashboard loopback auth + WS JSON-RPC chat round-trip
  /// backed by in-process AresLlama.framework + Qwen3 0.6B Q8_0.
  /// Guarded by ARES_RUN_IOS_E2E=1 so routine contract unit tests remain sub-second.
  func testEndToEndEmbeddedRuntimeInSimulator() throws {
    guard ProcessInfo.processInfo.environment["ARES_RUN_IOS_E2E"] == "1" else {
      throw XCTSkip("Set ARES_RUN_IOS_E2E=1 to run full in-simulator runtime E2E proof.")
    }

    let reportPath = ProcessInfo.processInfo.environment["ARES_E2E_REPORT_PATH"]
      ?? "/Volumes/Storage/Hermes/workspace/ares-ios-local-cache/evidence/sim-e2e/native-e2e-report.json"
    let ggufSource = ProcessInfo.processInfo.environment["ARES_E2E_GGUF_SOURCE"]
      ?? "/Volumes/Storage/Hermes/workspace/ares-native-feasibility/Qwen3-0.6B-Q8_0.gguf"

    var report: [String: Any] = [
      "simulator": true,
      "timestamp": ISO8601DateFormatter().string(from: Date()),
    ]

    // 1. Exercise real in-app downloader path (start -> real bytes -> pause -> cancel)
    let dl = AresLocalModelDownloader()
    let model = AresLocalRuntimeCatalog.qwen3_0_6bQ8
    _ = dl.deleteModel(model)

    let dlProgressExp = expectation(description: "Receive real download bytes from HuggingFace")
    var observedBytes: Int64 = 0
    var fulfilledDl = false
    dl.startDownload(
      model: model,
      onUpdate: { snap in
        if snap.downloadedBytes > 0 && !fulfilledDl {
          observedBytes = snap.downloadedBytes
          fulfilledDl = true
          dlProgressExp.fulfill()
        }
      },
      completion: { _ in }
    )
    wait(for: [dlProgressExp], timeout: 30.0)
    let paused = dl.pauseDownload()
    XCTAssertGreaterThan(observedBytes, 0)
    let partURL = dl.partFile(for: model)
    let excludedVal = try? partURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
    let cancelled = dl.cancelDownload()
    XCTAssertEqual(cancelled.state, .idle)
    report["download_probe"] = [
      "observed_bytes": observedBytes,
      "paused_state": paused.state.rawValue,
      "paused_bytes": paused.downloadedBytes,
      "part_excluded_from_backup": excludedVal ?? false,
      "cancel_state": cancelled.state.rawValue,
    ]

    // 2. Stage pinned GGUF into Application Support/local-models and verify SHA-256
    let finalURL = dl.modelFile(for: model)
    if !FileManager.default.fileExists(atPath: finalURL.path) {
      try FileManager.default.copyItem(atPath: ggufSource, toPath: finalURL.path)
    }
    XCTAssertTrue(dl.verifyInstalledModel(model), "Staged GGUF must pass pinned SHA-256 verification")
    let modelExcluded = try finalURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup ?? false
    XCTAssertTrue(modelExcluded, "Staged GGUF must be excluded from iCloud backup")

    // 3. Start Local Hermes runtime (embedded CPython 3.14 + Hermes ASGI + AresLlama)
    let bridge = AresLocalRuntimeBridge.shared
    let startExp = expectation(description: "startRuntime completes")
    var startReply: [String: Any] = [:]
    let tStartBegin = CFAbsoluteTimeGetCurrent()
    bridge.startRuntime(modelId: model.id) { reply in
      startReply = reply
      startExp.fulfill()
    }
    wait(for: [startExp], timeout: 120.0)
    let startElapsedMs = Int((CFAbsoluteTimeGetCurrent() - tStartBegin) * 1000)
    XCTAssertEqual(startReply["ok"] as? Bool, true, "startRuntime failed: \(startReply)")

    let port = (startReply["port"] as? Int) ?? 0
    let token = (startReply["token"] as? String) ?? ""
    XCTAssertGreaterThan(port, 0)
    XCTAssertFalse(token.isEmpty)
    XCTAssertEqual(startReply["localModelLoaded"] as? Bool, true)

    report["start_runtime"] = [
      "ok": true,
      "port": port,
      "n_ctx": startReply["nCtx"] ?? 0,
      "local_model_loaded": startReply["localModelLoaded"] ?? false,
      "default_provider": startReply["defaultProvider"] ?? "",
      "elapsed_ms": startElapsedMs,
    ]

    // 4. Run in-process Python selftest (verify sys.platform == ios + native extensions + FTS5 + AresLlama)
    let selftestObj = bridge.runSelftest()
    report["python_selftest"] = selftestObj
    XCTAssertEqual(selftestObj["ok"] as? Bool, true, "Python selftest failed: \(selftestObj)")
    XCTAssertEqual(selftestObj["platform"] as? String, "ios")
    XCTAssertEqual(selftestObj["sqlite3_fts5"] as? Bool, true)

    report["python_runtime_status"] = bridge.pythonRuntimeStatus()
    report["llama_model_info"] = bridge.llamaModelInfo()

    // 5. Verify loopback HTTP auth boundaries
    func httpReq(_ method: String, _ path: String, token tok: String?) -> (Int, [String: Any]) {
      var req = URLRequest(url: URL(string: "http://127.0.0.1:\(port)\(path)")!)
      req.httpMethod = method
      if let tok { req.setValue(tok, forHTTPHeaderField: "X-Hermes-Session-Token") }
      let exp = expectation(description: "HTTP \(method) \(path)")
      var status = 0
      var jsonObj: [String: Any] = [:]
      URLSession.shared.dataTask(with: req) { data, resp, _ in
        status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if let data, let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
          jsonObj = parsed
        }
        exp.fulfill()
      }.resume()
      wait(for: [exp], timeout: 15.0)
      return (status, jsonObj)
    }

    let (healthCode, healthBody) = httpReq("GET", "/api/health", token: nil)
    XCTAssertEqual(healthCode, 200)
    XCTAssertEqual(healthBody["runtime_ready"] as? Bool, true)
    XCTAssertEqual(healthBody["model_ready"] as? Bool, true)

    let (unauthCode, _) = httpReq("GET", "/api/local-runtime/ready", token: nil)
    XCTAssertEqual(unauthCode, 401)

    let (readyCode, readyBody) = httpReq("GET", "/api/local-runtime/ready", token: token)
    XCTAssertEqual(readyCode, 200)
    XCTAssertEqual(readyBody["status"] as? String, "ok")

    for path in ["/api/plugins/install", "/api/skills/install", "/api/mcp", "/api/files", "/api/host-terminal"] {
      XCTAssertEqual(httpReq("POST", path, token: token).0, 403, path)
      XCTAssertEqual(httpReq("POST", path, token: nil).0, 401, path)
    }

    let (ticketCode, ticketBody) = httpReq("POST", "/api/auth/ws-ticket", token: token)
    XCTAssertEqual(ticketCode, 200)
    let wsTicket = (ticketBody["ticket"] as? String) ?? ""
    XCTAssertFalse(wsTicket.isEmpty)

    report["loopback_http"] = [
      "health_status": healthCode,
      "health_body": healthBody,
      "unauth_ready_status": unauthCode,
      "auth_ready_status": readyCode,
      "auth_ready_body": readyBody,
      "ws_ticket_status": ticketCode,
    ]

    // 6. Real Hermes WebSocket JSON-RPC round-trip backed by in-process Qwen3 0.6B!
    var wsReq = URLRequest(url: URL(string: "ws://127.0.0.1:\(port)/api/ws")!)
    wsReq.setValue("hermes-gateway-v1, hermes-gateway-ticket.\(wsTicket)", forHTTPHeaderField: "Sec-WebSocket-Protocol")
    let ws = URLSession(configuration: .default).webSocketTask(with: wsReq)
    ws.resume()

    func sendRpc(_ obj: [String: Any]) {
      let data = try! JSONSerialization.data(withJSONObject: obj)
      let str = String(data: data, encoding: .utf8)!
      let exp = expectation(description: "WS send")
      ws.send(.string(str)) { err in
        XCTAssertNil(err)
        exp.fulfill()
      }
      wait(for: [exp], timeout: 10.0)
    }

    func recvRpc(timeout: TimeInterval = 60.0) -> [String: Any] {
      let exp = expectation(description: "WS recv")
      var result: [String: Any] = [:]
      ws.receive { res in
        if case .success(.string(let text)) = res,
           let data = text.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
          result = parsed
        }
        exp.fulfill()
      }
      wait(for: [exp], timeout: timeout)
      return result
    }

    // Wait for gateway.ready (arrives inside {"method":"event","params":{"type":"gateway.ready",...}})
    let readyEvt = recvRpc(timeout: 20.0)
    let readyType = (readyEvt["method"] as? String == "event")
      ? ((readyEvt["params"] as? [String: Any])?["type"] as? String ?? "")
      : (readyEvt["method"] as? String ?? "")
    XCTAssertEqual(readyType, "gateway.ready", "Expected gateway.ready, got: \(readyEvt)")

    // Even an authenticated client cannot reach installer/slash-command RPCs.
    sendRpc(["jsonrpc": "2.0", "id": 99, "method": "command.dispatch", "params": ["command": "update"]])
    let refused = recvRpc(timeout: 20)
    XCTAssertEqual(refused["id"] as? Int, 99)
    XCTAssertEqual((refused["error"] as? [String: Any])?["code"] as? Int, -32601)
    report["unsafe_rpc_denied"] = true

    // session.create
    sendRpc(["jsonrpc": "2.0", "id": 1, "method": "session.create", "params": [:]])
    var sessionId = ""
    var storedSessionId = ""
    for _ in 0..<10 {
      let msg = recvRpc(timeout: 20.0)
      if (msg["id"] as? Int) == 1, let res = msg["result"] as? [String: Any] {
        sessionId = (res["session_id"] as? String) ?? ""
        storedSessionId = (res["stored_session_id"] as? String) ?? ""
        break
      }
    }
    XCTAssertFalse(sessionId.isEmpty, "Expected session_id from session.create")
    XCTAssertFalse(storedSessionId.isEmpty, "Expected durable session key from session.create")

    // prompt.submit
    let tPrompt = CFAbsoluteTimeGetCurrent()
    sendRpc([
      "jsonrpc": "2.0",
      "id": 2,
      "method": "prompt.submit",
      "params": ["session_id": sessionId, "text": "Reply with exactly one word: PINEAPPLE"],
    ])

    var streamedDeltas: [String] = []
    var finalContent = ""
    var firstDeltaMs: Int?
    var eventsSeen: [String] = []
    var completed = false
    var usageInfo: [String: Any] = [:]

    for _ in 0..<2048 {
      let msg = recvRpc(timeout: 90.0)
      let method = msg["method"] as? String ?? ""
      let params = msg["params"] as? [String: Any] ?? [:]
      let eventType = (method == "event") ? ((params["type"] as? String) ?? "event") : method
      let payload = (params["payload"] as? [String: Any]) ?? (params["data"] as? [String: Any]) ?? params
      if !eventType.isEmpty { eventsSeen.append(eventType) }
      if eventType == "message.delta" {
        let chunk = (payload["content"] as? String) ?? (payload["delta"] as? String) ?? (payload["text"] as? String) ?? ""
        if !chunk.isEmpty {
          if firstDeltaMs == nil {
            firstDeltaMs = Int((CFAbsoluteTimeGetCurrent() - tPrompt) * 1000)
          }
          streamedDeltas.append(chunk)
        }
      } else if eventType == "message.complete" || eventType == "turn.end" {
        let c = (payload["content"] as? String) ?? (payload["text"] as? String) ?? ""
        if !c.isEmpty { finalContent = c }
        if finalContent.isEmpty { finalContent = streamedDeltas.joined() }
        if let u = payload["usage"] as? [String: Any] { usageInfo = u }
        completed = true
        break
      } else if eventType == "error" || eventType == "turn.error" || msg["error"] != nil {
        XCTFail("Hermes RPC error: \(msg)")
        break
      }
    }
    if finalContent.isEmpty { finalContent = streamedDeltas.joined() }
    let totalTurnMs = Int((CFAbsoluteTimeGetCurrent() - tPrompt) * 1000)
    ws.cancel(with: .normalClosure, reason: nil)

    XCTAssertTrue(completed, "Expected message.complete from Hermes agent; events=\(eventsSeen)")
    XCTAssertEqual(finalContent.trimmingCharacters(in: .whitespacesAndNewlines), "PINEAPPLE")

    // Capture simulator peak memory (mach_task_basic_info + rusage)
    var taskInfo = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &taskInfo) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
      }
    }
    var ru = rusage()
    getrusage(RUSAGE_SELF, &ru)

    report["llama_after_turn"] = bridge.llamaModelInfo()
    report["hermes_ws_turn"] = [
      "session_id": sessionId,
      "stored_session_id": storedSessionId,
      "delta_count": streamedDeltas.count,
      "first_delta_ms": firstDeltaMs ?? -1,
      "total_turn_ms": totalTurnMs,
      "reply_text": finalContent,
      "usage": usageInfo,
      "events_sample": Array(Set(eventsSeen)).sorted(),
    ]
    report["simulator_memory_bytes"] = [
      "resident_size": kr == KERN_SUCCESS ? taskInfo.resident_size : 0,
      "resident_size_max": kr == KERN_SUCCESS ? taskInfo.resident_size_max : 0,
      "ru_maxrss": ru.ru_maxrss,
    ]

    // Exercise the real notification observers (not physical OS suspension).
    func waitForModel(_ loaded: Bool) {
      let settled = expectation(description: "Local model loaded=\(loaded)")
      let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
        if (bridge.getStatus()["localModelLoaded"] as? Bool) == loaded {
          timer.invalidate()
          settled.fulfill()
        }
      }
      wait(for: [settled], timeout: 30)
      timer.invalidate()
    }
    NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
    waitForModel(false)
    XCTAssertEqual(bridge.pythonRuntimeStatus()["model_loaded"] as? Bool, false)
    NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
    waitForModel(true)
    NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    waitForModel(false)
    report["lifecycle_notifications"] = ["background_unloaded": true, "foreground_reloaded": true, "memory_warning_unloaded": true]

    // Stop runtime cleanly
    let stopExp = expectation(description: "stopRuntime completes")
    var stopReply: [String: Any] = [:]
    bridge.stopRuntime { reply in
      stopReply = reply
      stopExp.fulfill()
    }
    wait(for: [stopExp], timeout: 30.0)
    XCTAssertEqual(stopReply["ok"] as? Bool, true)
    report["stop_runtime"] = stopReply

    // Write evidence JSON
    let outURL = URL(fileURLWithPath: reportPath)
    try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    let jsonData = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
    try jsonData.write(to: outURL)
  }
}
