import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/delegated_task_controller.dart';
import 'package:hermes_android/core/theme/hermes_theme.dart';
import 'package:hermes_android/core/widgets/delegated_task_timeline.dart';
import 'package:hermes_android/core/widgets/markdown_link_handler.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

import 'delegated_task_history_test.dart' show FakeHistory, task;

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');
const _releaseUrl =
    'https://github.com/rusty4444/hermes-android/releases/tag/v3.0.0-rc.1';

Widget _app(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: hermesTheme(brightness),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

Widget _taskOpener(DelegatedTaskController controller) => Builder(
  builder: (context) => TextButton(
    onPressed: () => unawaited(showDelegatedTaskTimeline(context, controller)),
    child: const Text('Open task'),
  ),
);

void main() {
  final launches = <MethodCall>[];
  Future<bool> Function() launch = () async => true;

  setUp(() {
    launches.clear();
    launch = () async => true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_launcher, (call) async {
          if (call.method != 'launch') {
            throw StateError('Unexpected launcher call: ${call.method}');
          }
          launches.add(call);
          return launch();
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_launcher, null);
  });

  test('link failure feedback resolves in every shipped locale', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(l10n.could_not_open_link, isNotEmpty, reason: '$locale');
      if (locale.languageCode != 'en') {
        expect(l10n.could_not_open_link, isNot('Could not open this link.'));
      }
    }
  });

  for (final width in [430.0, 1000.0]) {
    for (final throws in [false, true]) {
      testWidgets(
        'failure stays visible above the $width task modal ($throws)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          launch = () async {
            if (throws) throw PlatformException(code: 'NO_BROWSER');
            return false;
          };
          final history = FakeHistory()
            ..data = [
              {
                'id': 1,
                'role': 'assistant',
                'content': '[Release page]($_releaseUrl)',
              },
            ];
          final controller = DelegatedTaskController(
            task: task,
            history: history,
          );
          await tester.pumpWidget(_app(_taskOpener(controller)));
          await tester.tap(find.text('Open task'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Release page'));
          await tester.pumpAndSettle();

          expect(
            find.text('Could not open this link.').hitTestable(),
            findsOneWidget,
          );
          expect(find.byType(DelegatedTaskTimeline), findsOneWidget);
          expect(launches.single.arguments['url'], _releaseUrl);
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Close'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Release page').hitTestable(), findsOneWidget);
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final width in [430.0, 1000.0]) {
    for (final throws in [false, true]) {
      testWidgets(
        'popping $width task suppresses failure before unmount ($throws)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final result = Completer<bool>();
          launch = () => result.future;
          final history = FakeHistory()
            ..data = [
              {
                'id': 1,
                'role': 'assistant',
                'content': '[Release page]($_releaseUrl)',
              },
            ];
          final controller = DelegatedTaskController(
            task: task,
            history: history,
          );
          await tester.pumpWidget(_app(_taskOpener(controller)));
          await tester.tap(find.text('Open task'));
          await tester.pumpAndSettle();
          final link = find.text('Release page').hitTestable();
          final originContext = tester.element(link);
          final originRoute = ModalRoute.of(originContext)!;
          await tester.tap(link);
          await tester.pump();
          expect(launches, hasLength(1));
          expect(originRoute.isActive, isTrue);
          await tester.tap(find.text('Close').hitTestable());
          // Pop revokes the route before its reverse animation unmounts it.
          expect(originRoute.isActive, isFalse);
          expect(originContext.mounted, isTrue);
          if (throws) {
            result.completeError(PlatformException(code: 'NO_BROWSER'));
          } else {
            result.complete(false);
          }
          await tester.pump();
          expect(originContext.mounted, isTrue);
          expect(find.text('Could not open this link.'), findsNothing);
          await tester.pumpAndSettle();
          expect(originContext.mounted, isFalse);
          expect(find.text('Could not open this link.'), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('email and phone links open; other schemes stay inert', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    const opened = [
      'mailto:someone@example.com',
      'mailto:someone@example.com?subject=Hello%20there',
      'tel:+61400000000',
      _releaseUrl,
    ];
    for (final href in opened) {
      await openMarkdownWebLink(context, href);
    }
    expect([for (final call in launches) call.arguments['url']], opened);
    launches.clear();
    for (final href in [
      'sandbox:/mnt/data/report.pdf',
      'mailto:',
      'tel:',
      'mailto://example.com/x',
      'intent://scan/#Intent;scheme=zxing;end',
      'javascript:alert(1)',
      'file:///etc/hosts',
      'ms-settings:privacy',
      'https://user:pass@example.com/',
      'docs/guide.md',
    ]) {
      await openMarkdownWebLink(context, href);
    }
    expect(launches, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'delegated transcript links open without fetching history again',
    (tester) async {
      final history = FakeHistory()
        ..data = [
          {
            'id': 1,
            'role': 'assistant',
            'content': '[Release page]($_releaseUrl)',
          },
        ];
      final controller = DelegatedTaskController(task: task, history: history);
      await tester.pumpWidget(
        _app(DelegatedTaskTimeline(controller: controller)),
      );
      await tester.pump();
      final reads = history.offsets.length;
      await tester.tap(find.text('Release page'));
      await tester.pump();
      expect(launches.single.arguments['url'], _releaseUrl);
      expect(history.offsets, hasLength(reads));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'control characters in links are rejected before parsing without launching or showing error',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      for (final href in [
        '',
        'https://example.com/\x00evil',
        'https://example.com/\nX-Header: 1',
        'https://example.com/\r\nfoo',
        'https://ex\tample.com/path',
        'mailto:user@example.com\x1f',
        'tel:+61400000000\x7f',
      ]) {
        await openMarkdownWebLink(context, href);
      }
      expect(launches, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'rapid failed links show one error dialog at a time and allow another after closing',
    (tester) async {
      launch = () async => false;
      late BuildContext context;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );

      final first = openMarkdownWebLink(context, _releaseUrl);
      final second = openMarkdownWebLink(context, 'https://example.com/other');
      await tester.pumpAndSettle();

      expect(launches, hasLength(2));
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Close'));
      await Future.wait([first, second]);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      // Closing resets the re-entrancy guard so subsequent failures still surface.
      final third = openMarkdownWebLink(context, _releaseUrl);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Close'));
      await third;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
