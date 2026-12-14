// Server plugins page: what it shows for each plugin, that nothing is
// installed without a confirmation, and that every pinned commit is the
// plugin this build ships.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/server_plugins.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/server_plugins_page.dart';

class _Host implements ServerPluginHost {
  Map<String, ServerPluginStatus> found = {};
  Object? listError;
  Object? installError;
  final installs = <ServerPluginSpec>[];
  final enables = <String>[];
  int lists = 0;

  @override
  Future<Map<String, ServerPluginStatus>> list() async {
    lists++;
    if (listError != null) throw listError!;
    return Map.of(found);
  }

  @override
  Future<void> install(ServerPluginSpec spec) async {
    installs.add(spec);
    if (installError != null) throw installError!;
    found[spec.name] = const ServerPluginStatus(ServerPluginState.on);
  }

  @override
  Future<void> enable(String key) async {
    enables.add(key);
    for (final entry in found.entries.toList()) {
      if (entry.value.key == key) {
        found[entry.key] = ServerPluginStatus(ServerPluginState.on, key: key);
      }
    }
  }
}

Widget _app(
  Widget home, {
  Locale locale = const Locale('en'),
  double textScale = 1,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: NgLocalizationScope(child: child!),
  ),
  home: home,
);

Finder _key(String name) => find.byKey(ValueKey(name));

Future<void> _show(WidgetTester tester, _Host host) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(NgServerPluginsPage(host: host)));
  await tester.pump();
  await tester.pump();
}

String _digest(String root) {
  final files = <String>[];
  void walk(Directory dir) {
    for (final entry in dir.listSync()) {
      final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (entry is Directory) {
        if (name == '__pycache__' || name.startsWith('.')) continue;
        walk(entry);
      } else if (entry is File) {
        if (name.startsWith('.') && name != '.gitignore') continue;
        files.add(entry.path.replaceAll('\\', '/'));
      }
    }
  }

  walk(Directory(root));
  files.sort(
    (a, b) =>
        a.substring(root.length + 1).compareTo(b.substring(root.length + 1)),
  );
  final all = BytesBuilder();
  for (final path in files) {
    all.add(utf8.encode(path.substring(root.length + 1)));
    all.addByte(0);
    all.add(File(path).readAsBytesSync());
    all.addByte(0);
  }
  return sha256.convert(all.takeBytes()).toString();
}

void main() {
  testWidgets('lists every plugin with its state and what else it needs', (
    tester,
  ) async {
    final host = _Host()
      ..found = {
        'ares_browser_view': const ServerPluginStatus(ServerPluginState.on),
        'camofox': const ServerPluginStatus(ServerPluginState.off, key: 'k1'),
      };
    await _show(tester, host);
    for (final spec in serverPlugins) {
      expect(_key('server-plugin-${spec.name}'), findsOneWidget);
    }
    Text state(String name) =>
        tester.widget<Text>(_key('server-plugin-state-$name'));
    expect(state('ares_browser_view').data, 'Installed');
    expect(state('camofox').data, 'Installed, switched off');
    expect(state('mobile-push').data, 'Not installed');
    // Installed plugins offer no install; missing ones do.
    expect(_key('server-plugin-install-ares_browser_view'), findsNothing);
    expect(_key('server-plugin-install-camofox'), findsNothing);
    expect(_key('server-plugin-enable-camofox'), findsOneWidget);
    expect(_key('server-plugin-install-mobile-push'), findsOneWidget);
    expect(_key('server-plugin-install-ares-push-relay'), findsOneWidget);
    expect(_key('server-plugin-install-ares_phone'), findsOneWidget);
    // The page says what an install leaves undone.
    expect(find.textContaining('CAMOFOX_URL'), findsOneWidget);
    expect(find.textContaining('install.sh'), findsOneWidget);
    expect(find.textContaining('client tool support'), findsOneWidget);
    expect(host.installs, isEmpty);
  });

  testWidgets('installing asks first and names the source', (tester) async {
    final host = _Host();
    await _show(tester, host);
    await tester.tap(_key('server-plugin-install-ares_phone'));
    await tester.pumpAndSettle();
    expect(find.text('Install ares_phone?'), findsOneWidget);
    expect(find.textContaining('github.com/rusty4444/ares'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(host.installs, isEmpty);

    await tester.tap(_key('server-plugin-install-ares_phone'));
    await tester.pumpAndSettle();
    await tester.tap(_key('server-plugin-confirm'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(host.installs.single.name, 'ares_phone');
    expect(
      tester.widget<Text>(_key('server-plugin-state-ares_phone')).data,
      'Installed',
    );
    expect(_key('server-plugin-install-ares_phone'), findsNothing);
    expect(find.text('ares_phone is installed.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));

    // A catalogue plugin names Hermes's own plugin repository.
    await tester.tap(_key('server-plugin-install-camofox'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('github.com/NousResearch/hermes-official-plugins'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('a refusal says why and keeps the button', (tester) async {
    final host = _Host()..installError = StateError('blocked by the scan');
    await _show(tester, host);
    await tester.tap(_key('server-plugin-install-mobile-push'));
    await tester.pumpAndSettle();
    await tester.tap(_key('server-plugin-confirm'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    final error = tester.widget<Text>(_key('server-plugin-error-mobile-push'));
    expect(error.data, contains('The plugin was not installed.'));
    expect(error.data, contains('blocked by the scan'));
    expect(_key('server-plugin-install-mobile-push'), findsOneWidget);
    expect(find.text('mobile-push is installed.'), findsNothing);
  });

  testWidgets('a switched-off plugin is switched on by its key', (
    tester,
  ) async {
    final host = _Host()
      ..found = {
        'camofox': const ServerPluginStatus(ServerPluginState.off, key: 'k1'),
      };
    await _show(tester, host);
    await tester.tap(_key('server-plugin-enable-camofox'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(host.enables, ['k1']);
    expect(
      tester.widget<Text>(_key('server-plugin-state-camofox')).data,
      'Installed',
    );
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a server that cannot list plugins says so; Host opens', (
    tester,
  ) async {
    final host = _Host()..listError = StateError('Method not found');
    var opened = 0;
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(NgServerPluginsPage(host: host, openHost: () => opened++)),
    );
    await tester.pump();
    await tester.pump();
    expect(_key('server-plugins-unavailable'), findsOneWidget);
    expect(_key('server-plugin-camofox'), findsNothing);

    host.listError = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(_key('server-plugins-open-host'));
    await tester.tap(_key('server-plugins-open-host'));
    expect(opened, 1);
    // The restart is never started from this page.
    expect(host.installs, isEmpty);
  });

  for (final locale in const [Locale('en'), Locale('de'), Locale('ar')]) {
    testWidgets('fits a 320 px phone at 2x text in $locale', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final host = _Host()
        ..found = {
          'camofox': const ServerPluginStatus(ServerPluginState.off, key: 'k'),
        };
      await tester.pumpWidget(
        _app(NgServerPluginsPage(host: host), locale: locale, textScale: 2),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  test('install requests carry the pinned commit or the catalogue name', () {
    for (final spec in serverPlugins) {
      final params = spec.installParams;
      expect(params['action'], 'install');
      expect(params['enable'], isTrue);
      if (spec.catalogName != null) {
        // Hermes resolves the reviewed commit of a catalogue entry itself.
        expect(params['catalog_name'], spec.catalogName);
        expect(params['identifier'], '');
        expect(params.containsKey('ref'), isFalse);
      } else {
        expect(params['identifier'], 'rusty4444/ares#${spec.path}');
        expect(params['ref'], matches(RegExp(r'^[0-9a-f]{40}$')));
        expect(params.containsKey('catalog_name'), isFalse);
      }
    }
    expect(serverPlugins.map((s) => s.name).toSet(), {
      'ares_browser_view',
      'camofox',
      'mobile-push',
      'hermes-mobile-app-connector',
      'ares-push-relay',
      'ares_phone',
    });
  });

  test('each pinned commit is the plugin this build ships', () {
    // Hermes installs the pinned commit, never a branch. Whoever changes one
    // of these plugins must commit it, point its pin at that commit and
    // update the digest here.
    const shipped = {
      'hermes_plugins/ares_browser_view':
          '553287d80bac0a18e037c4b9d0f23a15d2f735410d4ca1c24c78c4603d49e93a',
      'server/mobile-push':
          'cc00fbaf2dc6d868ca824cceff18193767063f174536413ef82cf593fb69d29b',
      'server/ares-push-relay':
          '2691fc2bf2d1efa45c9e8bc0de0e3b3ed31b44e7eff10b9e5e55ee98a95530d5',
      'hermes_plugins/ares_phone':
          '05fd69f753fa0b6ed255877aeec3537e37f89d7b1b92eff363c7c7c3fa5f814c',
    };
    final pinned = {
      for (final spec in serverPlugins)
        if (spec.path != null) spec.path!,
    };
    expect(pinned, shipped.keys.toSet());
    for (final entry in shipped.entries) {
      expect(
        _digest(entry.key),
        entry.value,
        reason: '${entry.key} changed: update its pin and this digest',
      );
    }
  });

  test('every string exists in every language', () {
    Map<String, dynamic> arb(String tag) =>
        jsonDecode(File('lib/l10n/app_$tag.arb').readAsStringSync())
            as Map<String, dynamic>;
    final english = arb('en');
    final keys = english.keys
        .where((k) => k.startsWith('ng_server_plugins_'))
        .toList();
    expect(keys.length, 24);
    for (final locale in AppLocalizations.supportedLocales) {
      final tag = locale.countryCode == null && locale.scriptCode == null
          ? locale.languageCode
          : '${locale.languageCode}_${locale.scriptCode ?? locale.countryCode}';
      if (tag == 'en') continue;
      final strings = arb(tag);
      for (final key in keys) {
        final value = strings[key];
        expect(value, isA<String>(), reason: '$tag lacks $key');
        expect(value, isNot(english[key]), reason: '$tag $key is English');
        for (final placeholder in RegExp(
          r'\{(\w+)\}',
        ).allMatches(english[key] as String)) {
          expect(
            value,
            contains(placeholder.group(0)),
            reason: '$tag $key lost ${placeholder.group(0)}',
          );
        }
      }
    }
  });
}
