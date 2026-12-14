// Real FontLoader widget screenshot captures of the production
// ServerMaintenanceScreen (synthetic controller doubles only; NOT live SSH or
// native macOS Core deployment evidence).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/server_maintenance_screen.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/discover_responsive_capture.dart';

final _runnerBytes = utf8.encode('# synthetic screenshot capture double\n');
final _runnerDigest = sha256.convert(_runnerBytes).toString();

const _targetHost = '192.168.68.188';
const _login = (
  host: _targetHost,
  port: 22,
  user: 'sam',
  pin: 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
  password: 'synthetic-test-only',
);

class _ShotChannel implements MaintenanceChannel {
  Completer<void>? holdExecute;
  Map<String, dynamic> Function(MaintenanceOperation op, String action)?
  handler;

  @override
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    if (holdExecute case final held?) {
      await held.future;
      check();
    }
    final payload = handler!(operation, action);
    return jsonEncode({
      'schema': 1,
      'action': action,
      'source': maintenanceSource,
      'payload': maintenancePayloadSha256,
      ...payload,
    });
  }

  @override
  void close() {}
}

InlineSpan _withCaptureFont(InlineSpan span, String fallbackFamily) {
  if (span is! TextSpan) return span;
  final currentFamily = span.style?.fontFamily;
  final isIconFont = currentFamily == 'MaterialIcons';
  return TextSpan(
    text: span.text,
    style: (span.style ?? const TextStyle()).copyWith(
      fontFamily: currentFamily ?? fallbackFamily,
      fontFamilyFallback: isIconFont
          ? span.style?.fontFamilyFallback
          : <String>[...?span.style?.fontFamilyFallback, fallbackFamily],
    ),
    children: span.children
        ?.map((child) => _withCaptureFont(child, fallbackFamily))
        .toList(),
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadResponsiveCaptureFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> capturePng(
    WidgetTester tester,
    GlobalKey boundaryKey,
    String fileName, {
    String fallbackFont = 'Geist',
  }) async {
    expect(tester.takeException(), isNull);
    for (final paragraph
        in tester.allRenderObjects.whereType<RenderParagraph>()) {
      paragraph.text = _withCaptureFont(paragraph.text, fallbackFont);
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    final dir = Platform.environment['ARES_MAINTENANCE_SCREENSHOT_DIR'];
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    late Uint8List pngBytes;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      pngBytes = data!.buffer.asUint8List();
      image.dispose();
      if (dir != null && dir.isNotEmpty) {
        await Directory(dir).create(recursive: true);
        await File('$dir/$fileName').writeAsBytes(pngBytes);
      }
    });
    expect(pngBytes.length, greaterThan(1000));
  }

  Widget harness({
    required GlobalKey boundaryKey,
    required ServerMaintenanceController controller,
    required String scope,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    String? fontFamilyOverride,
  }) {
    final baseTheme = nextGenTheme(Brightness.dark, NextGenLook.instance);
    final theme = fontFamilyOverride == null
        ? baseTheme
        : baseTheme.copyWith(
            textTheme: baseTheme.textTheme.apply(
              fontFamily: fontFamilyOverride,
            ),
          );
    return RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: ServerMaintenanceScreen(
          scope: scope,
          gatewayHost: _targetHost,
          isCurrent: () => true,
          verifyRuntime: (_, _) async => true,
          controller: controller,
          promptLogin: (_) async => _login,
        ),
      ),
    );
  }

  Future<void> tapAndConfirm(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('maintenance-confirm')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'capture production dark 360x800 screenshots across all key maintenance states',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final channel = _ShotChannel();
      Object? connectError;
      final boundaryKey = GlobalKey();
      final controller = ServerMaintenanceController.testing(
        scope: 'shot-owner:192.168.68.188:default',
        gatewayHost: _targetHost,
        isCurrent: () => true,
        verifyRuntime: (_, _) async => true,
        connect: (_, _, check) async {
          check();
          if (connectError != null) {
            final err = connectError!;
            connectError = null;
            throw err;
          }
          return channel;
        },
        bytes: () async => _runnerBytes,
        digest: _runnerDigest,
      );

      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'a' * 64,
          'voice_cooperation': 'available',
          'voice_eligible': true,
          'voice_running': true,
          'voice_idle': true,
          'root_idle': true,
          'readiness_reasons': <String>[],
        },
        MaintenanceOperation.stageWithVoice => {
          'state': 'staged',
          'pid': 12345,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.apply => {
          'state': 'applied_awaiting_activation',
          'pid': 12345,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.activate => {
          'state': 'activated_awaiting_feature',
          'pid': 12346,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.restoreVoice => {
          'state': 'activated_awaiting_feature',
          'pid': 12346,
          'voice': {
            'profile': 'voice',
            'was_running': true,
            'state': 'restored',
            'restored_pid': 43001,
            'restored_birth': 1700000300,
            'restored_uid': 501,
            'restored_source': maintenanceSource,
          },
        },
        _ => throw StateError('unexpected $op'),
      };

      await tester.pumpWidget(
        harness(
          boundaryKey: boundaryKey,
          controller: controller,
          scope: 'shot-owner:192.168.68.188:default',
        ),
      );
      await tester.pumpAndSettle();

      // 1. Initial
      await capturePng(tester, boundaryKey, '01-initial-dark-360x800.png');

      // 2. Connection error (read-only failure, no Stage)
      connectError = const SocketException('Connection refused');
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await capturePng(
        tester,
        boundaryKey,
        '02-connection-error-dark-360x800.png',
      );

      // 3. Checking held (truthful phase + spinner + elapsed)
      final holdExecute = Completer<void>();
      addTearDown(() {
        if (!holdExecute.isCompleted) holdExecute.complete();
      });
      channel.holdExecute = holdExecute;
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await capturePng(
        tester,
        boundaryKey,
        '03-checking-held-dark-360x800.png',
      );
      holdExecute.complete();
      channel.holdExecute = null;
      await tester.pumpAndSettle();

      // 4. Staged (with Voice paused)
      await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      await capturePng(tester, boundaryKey, '04-staged-dark-360x800.png');

      // 5. Applied awaiting restart
      await tapAndConfirm(tester, const Key('maintenance-apply'));
      await capturePng(
        tester,
        boundaryKey,
        '05-applied-awaiting-restart-dark-360x800.png',
      );

      // 6. Core verified, Voice pending restore (NOT Done)
      await tapAndConfirm(tester, const Key('maintenance-activate'));
      await capturePng(
        tester,
        boundaryKey,
        '06-voice-pending-dark-360x800.png',
      );

      // 7. Verified ready success
      await tapAndConfirm(tester, const Key('maintenance-restore-voice'));
      await capturePng(tester, boundaryKey, '07-success-dark-360x800.png');
    },
  );

  testWidgets(
    'capture 360x640 2x text scale RTL layout and verify hit-scroll reachability',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final channel = _ShotChannel();
      final boundaryKey = GlobalKey();
      final controller = ServerMaintenanceController.testing(
        scope: 'shot-rtl:192.168.68.188:default',
        gatewayHost: _targetHost,
        isCurrent: () => true,
        verifyRuntime: (_, _) async => true,
        connect: (_, _, check) async {
          check();
          return channel;
        },
        bytes: () async => _runnerBytes,
        digest: _runnerDigest,
      );

      await tester.pumpWidget(
        harness(
          boundaryKey: boundaryKey,
          controller: controller,
          scope: 'shot-rtl:192.168.68.188:default',
          locale: const Locale('ar'),
          textScale: 2.0,
          fontFamilyOverride: 'AresCaptureArabic',
        ),
      );
      await tester.pumpAndSettle();

      final primary = find.byKey(const Key('maintenance-inspect'));
      await tester.scrollUntilVisible(
        primary,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(primary).height, greaterThanOrEqualTo(48));

      await capturePng(
        tester,
        boundaryKey,
        '08-narrow-rtl-2x-360x640.png',
        fallbackFont: 'AresCaptureArabic',
      );
    },
  );
}
