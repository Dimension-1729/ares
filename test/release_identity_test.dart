import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    '5.5.0 has the exact identity and upgrades 5.4.1 (6060 above 6059*) and every split',
    () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(
        r'^version:\s*([^\s+]+)\+(\d+)\s*$',
        multiLine: true,
      ).firstMatch(pubspec);
      expect(match, isNotNull);
      expect(match!.group(1), '5.5.0');
      final baseCode = int.parse(match.group(2)!);
      expect(baseCode, 6060);
      expect(baseCode, greaterThan(6059));
      // 5.4.1 used base 6059 (splits 60591-60593, full ARM64 60594, Play
      // 60599, Automotive 1000006059) and is tagged and published. Every
      // code derived from 6060 must exceed all of them and the earlier
      // 6058* and 6057* codes.
      const deliveredFloor = 60599;
      final fullCandidateCode = baseCode * 10 + 4;
      final playBundleCode = baseCode * 10 + 9;
      final automotiveBundleCode = baseCode + 1000000000;
      expect(fullCandidateCode, 60604);
      expect(playBundleCode, 60609);
      expect(automotiveBundleCode, 1000006060);
      expect(fullCandidateCode, greaterThan(deliveredFloor));
      expect(playBundleCode, greaterThan(fullCandidateCode));
      expect(automotiveBundleCode, greaterThan(deliveredFloor));
      for (final abiCode in [1, 2, 3]) {
        expect(baseCode * 10 + abiCode, greaterThan(deliveredFloor));
      }
      expect(
        [
          for (final abiCode in [1, 2, 3]) baseCode * 10 + abiCode,
        ],
        [60601, 60602, 60603],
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
    expect(releaseWorkflow, contains("REQUIRED_BASE_VERSION_CODE: '6060'"));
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
    expect(qualityWorkflow, contains("REQUIRED_BASE_VERSION_CODE: '6060'"));
    expect(qualityWorkflow, contains('scripts.test_verify_release_apks'));
    expect(releaseWorkflow, contains('scripts.test_verify_play_bundle'));
    expect(releaseWorkflow, contains('--build-number=60609'));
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
    expect(pubspec, contains('msix_version: 5.5.0.0'));
    expect(installer, contains('#define MyAppVersion "5.5.0"'));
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
    'Store notes cover base, splits, full ARM64, Play, Automotive and store rules',
    () {
      const directory = 'fastlane/metadata/android/en-US/changelogs';
      final notesBytes = File('$directory/6060.txt').readAsBytesSync();
      final notes = utf8.decode(notesBytes);
      expect(notes.trim(), isNotEmpty);
      expect(notes.runes.length, lessThanOrEqualTo(500));
      expect(notesBytes.length, lessThanOrEqualTo(500));
      expect(notes, isNot(contains('256')));
      for (final derivedCode in [
        60601,
        60602,
        60603,
        60604,
        60609,
        1000006060,
      ]) {
        expect(
          File('$directory/$derivedCode.txt').readAsBytesSync(),
          notesBytes,
        );
      }
      for (final platform in ['play', 'macos', 'windows']) {
        expect(
          File(
            'docs/releases/5.5.0-store-notes/$platform.txt',
          ).readAsBytesSync(),
          notesBytes,
        );
      }
      // The phone and tablet text is the shared text plus one line for
      // on-device Hermes, which no other platform gains in this release.
      final phoneNotes = File(
        'docs/releases/5.5.0-store-notes/ios.txt',
      ).readAsStringSync();
      expect(phoneNotes, startsWith(notes));
      final phoneOnly = phoneNotes.substring(notes.length);
      expect(phoneOnly, startsWith('Local Hermes (experimental):'));
      expect('\n'.allMatches(phoneOnly).length, 1);
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(forbidden.hasMatch(notes), isFalse);
      expect(forbidden.hasMatch(phoneNotes), isFalse);
      // Historical 6045, 6046, 6047, 6048, 6049, 6050 and 6051 notes remain preserved.
      for (final oldCode in [
        6045,
        60451,
        60452,
        60453,
        60459,
        6046,
        60461,
        60462,
        60463,
        60464,
        60469,
        1000006046,
        6047,
        60471,
        60472,
        60473,
        60474,
        60479,
        1000006047,
        6048,
        60481,
        60482,
        60483,
        60484,
        60489,
        1000006048,
        6049,
        60491,
        60492,
        60493,
        60494,
        60499,
        1000006049,
        6050,
        60501,
        60502,
        60503,
        60504,
        60509,
        1000006050,
        6051,
        60511,
        60512,
        60513,
        60514,
        60519,
        1000006051,
        6052,
        60521,
        60522,
        60523,
        60524,
        60529,
        1000006052,
        6053,
        60531,
        60532,
        60533,
        60534,
        60539,
        1000006053,
        6054,
        60541,
        60542,
        60543,
        60544,
        60549,
        1000006054,
        6055,
        60551,
        60552,
        60553,
        60554,
        60559,
        1000006055,
        6056,
        60561,
        60562,
        60563,
        60564,
        60569,
        1000006056,
        6057,
        60571,
        60572,
        60573,
        60574,
        60579,
        1000006057,
        6058,
        60581,
        60582,
        60583,
        60584,
        60589,
        1000006058,
        6059,
        60591,
        60592,
        60593,
        60594,
        60599,
        1000006059,
      ]) {
        expect(File('$directory/$oldCode.txt').existsSync(), isTrue);
      }
    },
  );

  test(
    'Pinned Core maintenance source/payload/runner hashes are unchanged',
    () {
      final manifest =
          jsonDecode(
                File(
                  'server/maintenance/source-manifest.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(manifest['source'], '3495ad50f2a15193cc81de0ad2e77ff4ead62062');
      expect(
        manifest['payload_sha256'],
        'b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6',
      );
      expect(
        manifest['runner_sha256'],
        '3bc4f0987bf412e58427af094e60573c2ff5c4879a2a74d1b5de085ea5108b5b',
      );
    },
  );
}
