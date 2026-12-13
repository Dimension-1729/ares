import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Stable 5.3.1 has the exact identity and upgrades every published split',
    () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(
        r'^version:\s*([^\s+]+)\+(\d+)\s*$',
        multiLine: true,
      ).firstMatch(pubspec);
      expect(match, isNotNull);
      expect(match!.group(1), '5.3.1');
      final baseCode = int.parse(match.group(2)!);
      expect(baseCode, 6045);
      expect(baseCode, greaterThan(6044));
      // The final full-profile candidate is 60447; official splits and the
      // Play bundle must also upgrade every previously delivered full 60445.
      const deliveredFloor = 60445;
      const fullCandidateCode = 60447;
      expect(fullCandidateCode, greaterThan(deliveredFloor));
      expect(baseCode * 10, greaterThan(fullCandidateCode));
      for (final abiCode in [1, 2, 3]) {
        expect(baseCode * 10 + abiCode, greaterThan(deliveredFloor));
      }
      expect(
        [
          for (final abiCode in [1, 2, 3]) baseCode * 10 + abiCode,
        ],
        [60451, 60452, 60453],
      );
    },
  );

  test('Gradle and CI enforce the accepted APK upgrade floor', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final releaseWorkflow = File(
      '.github/workflows/release.yml',
    ).readAsStringSync();
    final qualityWorkflow = File(
      '.github/workflows/pr-quality.yml',
    ).readAsStringSync();
    expect(gradle, contains('minimumInstalledVersionCode = 2127'));
    expect(
      gradle,
      contains('check(flutter.versionCode > minimumInstalledVersionCode)'),
    );
    // F-Droid ABI-split version-code scheme: base * 10 + abiCode.
    expect(
      gradle,
      contains('mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)'),
    );
    expect(gradle, contains('variant.versionCode * 10 + abiVersionCode'));
    expect(releaseWorkflow, contains("MINIMUM_INSTALLED_VERSION_CODE: '2127'"));
    expect(releaseWorkflow, contains("REQUIRED_BASE_VERSION_CODE: '6045'"));
    expect(releaseWorkflow, contains("ARM64_ABI_CODE: '2'"));
    expect(
      releaseWorkflow,
      contains('expected_code = base_code * 10 + abi_code'),
    );
    expect(
      releaseWorkflow,
      contains('Verify arm64 split APK effective versionCode'),
    );
    expect(releaseWorkflow, contains('GITHUB_REF_TYPE'));
    expect(releaseWorkflow, contains('Refuse an unsigned tagged release'));
    expect(releaseWorkflow, contains("env.HAS_RELEASE_KEYSTORE == 'true'"));
    expect(
      releaseWorkflow,
      contains(
        "EXPECTED_RELEASE_CERT_SHA256: '475baf431b16d050c8f658ac838783b273f7c10bba06ed1d16bb0a4239f592fb'",
      ),
    );
    expect(
      releaseWorkflow,
      contains(r'certificate SHA-256 digest:\s*([0-9a-fA-F]+)'),
    );
    expect(releaseWorkflow, contains('if certs != {expected_cert}:'));
    expect(qualityWorkflow, contains("MINIMUM_INSTALLED_VERSION_CODE: '2127'"));
    expect(qualityWorkflow, contains("REQUIRED_BASE_VERSION_CODE: '6045'"));
    expect(qualityWorkflow, contains('scripts.test_verify_release_apks'));
    expect(releaseWorkflow, contains('scripts.test_verify_play_bundle'));
    expect(releaseWorkflow, contains('--build-number=60459'));
    expect(
      releaseWorkflow,
      contains('flutter build appbundle --release --no-pub'),
    );
    expect(releaseWorkflow, contains('python3 scripts/verify_play_bundle.py'));
    expect(qualityWorkflow, contains('--dart-define=ARES_PLAY_BUILD=true'));
  });

  test('Desktop package and installer share the stable marketing version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final installer = File('windows/installer/ares.iss').readAsStringSync();
    expect(pubspec, contains('msix_version: 5.3.1.0'));
    expect(installer, contains('#define MyAppVersion "5.3.1"'));
  });

  test(
    'Apple bundles inherit the shared Flutter marketing and build identity',
    () {
      for (final path in ['ios/Runner/Info.plist', 'macos/Runner/Info.plist']) {
        final plist = File(path).readAsStringSync();
        expect(plist, contains(r'$(FLUTTER_BUILD_NAME)'));
        expect(plist, contains(r'$(FLUTTER_BUILD_NUMBER)'));
      }
      final windows = File('windows/runner/Runner.rc').readAsStringSync();
      expect(
        windows,
        contains(
          'FLUTTER_VERSION_MAJOR,FLUTTER_VERSION_MINOR,FLUTTER_VERSION_PATCH,FLUTTER_VERSION_BUILD',
        ),
      );
    },
  );

  test(
    'Store notes cover the base, every exact ABI split and full-private code',
    () {
      const directory = 'fastlane/metadata/android/en-US/changelogs';
      final notes = File('$directory/6044.txt').readAsStringSync();
      expect(notes.trim(), isNotEmpty);
      expect(notes.runes.length, lessThanOrEqualTo(500));
      for (final splitCode in [60441, 60442, 60443, 60444]) {
        expect(File('$directory/$splitCode.txt').readAsStringSync(), notes);
      }
    },
  );
}
