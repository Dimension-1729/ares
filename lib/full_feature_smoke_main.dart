import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/local_runtime_platform.dart';
import 'package:hermes_android/main.dart' as app;

/// Isolated debug-only probe. Never authenticates or starts a Tailscale node,
/// downloads models, changes permissions, or uses a production package id.
Future<void> main() async {
  app.main();
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      const channel = MethodChannel('com.hermesagent.ares/full_feature_proof');
      final tailnet = await FfiTailnetNodeBackend().isAvailable();
      final caps = await const MethodChannel('com.hermesagent.ares/local_runtime')
          .invokeMapMethod<String, dynamic>('getCapabilities');
      final python = await channel.invokeMapMethod<String, dynamic>('pythonSelfTest');
      final ok = tailnetNativeBuildEnabled && isLocalRuntimeBuild && tailnet &&
          caps?['buildEnabled'] == true && python?['ok'] == true;
      // Only bounded booleans/ABI/version; never hostnames, addresses or credentials.
      // ignore: avoid_print
      print('ARES_FULL_FEATURE_PROOF:${jsonEncode({
        'ok': ok, 'compiledLocalRuntime': isLocalRuntimeBuild,
        'compiledTailscale': tailnetNativeBuildEnabled,
        'tailscaleDlopenAndSymbols': tailnet,
        'runtimeBridgeEnabled': caps?['buildEnabled'],
        'runtimeSupported': caps?['supported'],
        'python': python,
      })}');
    } catch (e) {
      // ignore: avoid_print
      print('ARES_FULL_FEATURE_PROOF:${jsonEncode({'ok': false, 'errorType': e.runtimeType.toString()})}');
    }
  });
}
