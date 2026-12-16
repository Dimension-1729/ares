import 'package:flutter/foundation.dart';
import 'package:hermes_android/core/services/local_runtime_platform.dart';
import 'package:hermes_android/nextgen/data/local_background_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('com.hermesagent.ares/local_runtime');

  test('standard iOS build exposes bundled runtime; Android stays opt-in', () {
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(isLocalRuntimeBuild, isTrue);
      expect(MethodChannelLocalRuntimePlatform().buildEnabled, isTrue);
      expect(MethodChannelLocalRuntimeBackground().buildEnabled, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(isLocalRuntimeBuild, isFalse);
      expect(MethodChannelLocalRuntimePlatform().buildEnabled, isFalse);
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(isLocalRuntimeBuild, isFalse);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
  });

  test(
    'buildEnabled=false gates off all channel calls for default iOS build',
    () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
            invoked = true;
            return <String, Object?>{};
          });

      final platform = MethodChannelLocalRuntimePlatform(buildEnabled: false);
      final caps = await platform.getCapabilities();
      expect(caps.supported, isFalse);
      expect(caps.buildEnabled, isFalse);
      expect(caps.reason, 'build_disabled');

      final status = await platform.getStatus();
      expect(status.supported, isFalse);
      expect(status.running, isFalse);

      final start = await platform.startRuntime();
      expect(start.ok, isFalse);
      expect(start.errorCode, 'build_disabled');

      final dl = await platform.startDownload();
      expect(dl['ok'], isFalse);
      expect(dl['errorCode'], 'build_disabled');

      final sel = await platform.selectModel(modelId: 'qwen3-0.6b-q8_0');
      expect(sel['ok'], isFalse);
      expect(sel['errorCode'], 'build_disabled');

      final load = await platform.loadLocalModel();
      expect(load['ok'], isFalse);
      expect(load['errorCode'], 'build_disabled');

      expect(await platform.deleteModel(), isFalse);
      expect(await platform.statusStream().isEmpty, isTrue);
      expect(invoked, isFalse);
    },
  );

  test(
    'MethodChannelLocalRuntimePlatform parses iOS AresLocalRuntimeContract payloads',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
            switch (call.method) {
              case 'getCapabilities':
                return <String, Object?>{
                  'supported': true,
                  'buildEnabled': true,
                  'abi': 'arm64',
                  'apiLevel': 18,
                  'platform': 'ios',
                  'totalRamBytes': 6000000000,
                  'availableRamBytes': 3000000000,
                  'freeStorageBytes': 12000000000,
                  'requiredFreeStorageBytes': 954019488,
                  'estimatedMinRuntimeRamBytes': 1600000000,
                  'recommendedContextLength': 4096,
                  'recommendedThreads': 4,
                  'storageSufficient': true,
                  'memorySufficient': true,
                  'runtimeForkCommit':
                      'dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9',
                  'runtimeForkShort': 'dc723f2e',
                  'runtimeUpstreamBaseCommit':
                      '13bed071c448c7b2d63a89cc1db1eae2005aaf35',
                  'runtimeUpstreamBaseShort': '13bed071',
                  'runtimeForkBranch': 'feat/ares-mobile-full',
                  'runtimePublishedUpstream': false,
                  'llamaCppCommit': '1579b02545274244eb159d204218d8dfab37baf0',
                  'singlePinnedModelOnly': true,
                  'basicChatTextOnly': false,
                  'model': <String, Object?>{
                    'id': 'qwen3-0.6b-q8_0',
                    'displayName': 'Qwen3 0.6B (Q8_0)',
                    'filename': 'Qwen3-0.6B-Q8_0.gguf',
                    'repository': 'https://huggingface.co/Qwen/Qwen3-0.6B-GGUF',
                    'revision': '23749fefcc72300e3a2ad315e1317431b06b590a',
                    'expectedBytes': 639446688,
                    'expectedSha256':
                        '9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031',
                    'license': 'Apache-2.0',
                    'fp16KvBytesAt4096': 469762048,
                    'supportsTools': false,
                    'maxContextLength': 4096,
                    'decodeBackend': 'llama.cpp',
                  },
                };
              case 'runtimeCapabilities':
                return <String, Object?>{
                  'profile': 'mobile-full',
                  'basicChatTextOnly': false,
                  'backgroundSupported': false,
                  'pythonLauncherPresent': false,
                  'embeddedPythonReady': true,
                };
              case 'startRuntime':
                return <String, Object?>{
                  'ok': true,
                  'port': 51234,
                  'token': 'ios-session-token',
                  'modelId': 'qwen3-0.6b-q8_0',
                  'nCtx': 4096,
                  'generation': 1,
                  'localModelLoaded': true,
                  'pythonCliReady': false,
                  'pythonCliError': 'ios_no_subprocess',
                  'localProviderId': 'ares-local',
                  'defaultProvider': 'ares-local',
                };
              case 'setBackgroundEnabled':
                return <String, Object?>{
                  'ok': false,
                  'enabled': false,
                  'errorCode': 'unavailable',
                  'error': 'iOS suspends the app in the background.',
                };
              default:
                return null;
            }
          });

      final platform = MethodChannelLocalRuntimePlatform(buildEnabled: true);
      final caps = await platform.getCapabilities();
      expect(caps.supported, isTrue);
      expect(caps.buildEnabled, isTrue);
      expect(caps.abi, 'arm64');
      expect(caps.apiLevel, 18);
      expect(caps.basicChatTextOnly, isFalse);
      expect(caps.singlePinnedModelOnly, isTrue);
      expect(caps.model?.id, 'qwen3-0.6b-q8_0');
      expect(caps.recommendedContextLength, 4096);

      final start = await platform.startRuntime();
      expect(start.ok, isTrue);
      expect(start.port, 51234);
      expect(start.token, 'ios-session-token');
      expect(start.nCtx, 4096);

      SharedPreferences.setMockInitialValues({});
      final bgController = LocalCloudBackgroundController(
        platform: MethodChannelLocalRuntimeBackground(buildEnabled: true),
        requestNotificationPermission: () async => true,
      );
      final enabled = await bgController.setEnabled(true);
      expect(enabled, isFalse);
      expect(bgController.enabled, isFalse);
      expect(bgController.issue, LocalBackgroundIssue.unavailable);
    },
  );
}
