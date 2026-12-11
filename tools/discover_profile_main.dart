// Task-owned Android PROFILE probe, not the application entrypoint/delivery APK.
// All metadata is served by this process's loopback HttpServer. Consent remains
// false, so neither directories nor artwork can contact external hosts.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/discover_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'discover_profile_fixture.dart';

final _clock = Stopwatch()..start();
final _navigation = GlobalKey<NavigatorState>();
final _release = Completer<void>();
final _reads = <String, int>{};
final _frames = <Map<String, Object>>[];
final _events = <Map<String, Object?>>[];
final _identity = Object();
String _phase = 'shell';
int _lastBeat = 0;
int _maxGap = 0;
int _beats = 0;
DiscoverController? _controller;
late SharedPreferences _prefs;
late CapabilityAdmin _admin;
late DiscoverOwnerSnapshot _owner;
late String _payload;

void _event(String event, [Map<String, Object?> values = const {}]) {
  final value = <String, Object?>{
    'event': event,
    'phase': _phase,
    'atMs': _clock.elapsedMilliseconds,
    ...values,
  };
  _events.add(value);
  // Deliberately machine-readable, fixture-only probe output.
  debugPrint('DISCOVER_PROFILE ${jsonEncode(value)}');
}

Map<String, Object?> _status() => {
  'profileMode': kProfileMode,
  'phase': _phase,
  'reads': _reads,
  'heartbeatTicks': _beats,
  'maxHeartbeatGapMs': _maxGap,
  'catalogueStatus': _controller?.pluginsCatalogueStatus.name,
  'cached': _controller?.hasCachedMetadata,
  'frames': _frames,
  'events': _events,
};

Future<void> _open(String phase) async {
  if (_navigation.currentState!.canPop()) {
    throw StateError('Route already open');
  }
  _phase = phase;
  _lastBeat = _clock.elapsedMilliseconds;
  _maxGap = 0;
  _beats = 0;
  final controller = DiscoverController(
    admin: _admin,
    owner: _owner,
    prefs: _prefs,
    initialKindFilter: DiscoverKindFilter.all,
    cacheMetadata: true,
    // Avoid disk cache/plugin path-provider work in this CPU/rendering probe.
    cacheDirectoryProvider: () async => null,
  );
  _controller = controller;
  _event('open', {
    'cached': controller.hasCachedMetadata,
    'reads': Map.of(_reads),
  });
  final started = _clock.elapsedMilliseconds;
  var ready = false;
  controller.addListener(() {
    if (!ready &&
        controller.pluginsCatalogueStatus == DiscoverLoadStatus.ready) {
      ready = true;
      _event('catalogue-ready', {
        'elapsedMs': _clock.elapsedMilliseconds - started,
        'reads': Map.of(_reads),
      });
      // Observe row count only AFTER production has rendered the catalogue;
      // don't prewarm its first projection from a benchmark listener.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(_controller, controller)) {
          _event('catalogue-painted', {
            'rows': controller.buildPluginItems(applyFilters: false).length,
          });
        }
      });
    }
  });
  unawaited(
    _navigation.currentState!
        .push(
          MaterialPageRoute<void>(
            builder: (_) => NgDiscoverPage(
              controller: controller,
              initialKindFilter: DiscoverKindFilter.all,
            ),
          ),
        )
        .whenComplete(() {
          _event('back-completed', {
            'elapsedMs': _clock.elapsedMilliseconds - started,
            'maxHeartbeatGapMs': _maxGap,
            'heartbeatTicks': _beats,
          });
          controller.dispose();
          if (identical(_controller, controller)) _controller = null;
        }),
  );
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => _event('first-route-frame', {
      'elapsedMs': _clock.elapsedMilliseconds - started,
    }),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kProfileMode) throw StateError('This probe requires --profile');
  _prefs = await SharedPreferences.getInstance();
  await NextGenPreferences.setDiscoverNoticeAccepted(_prefs, false);
  DiscoverController.clearCatalogueMemoryCache();
  _payload = discoverProfileFixture();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8764);
  final http = HttpClient();
  _admin = CapabilityAdmin(
    profile: 'profile-fixture',
    rest: (method, path, {query, body, timeout}) async {
      if (method != 'GET') throw StateError('Probe refuses mutation');
      final request = await http.getUrl(
        Uri.parse('http://127.0.0.1:8764/api/$path'),
      );
      final response = await request.close();
      return CapabilityResponse(
        response.statusCode,
        await utf8.decoder.bind(response).join(),
      );
    },
    rpc: (method, params) async {
      if (params['action'] != 'list') {
        throw StateError('Probe refuses RPC mutation');
      }
      _reads.update('plugins.manage/list', (n) => n + 1, ifAbsent: () => 1);
      return {
        'plugins': [
          {
            'name': 'realistic-0',
            'key': 'realistic-0',
            'enabled': true,
            'status': 'enabled',
            'description': 'Installed fixture',
          },
        ],
      };
    },
  );
  _owner = DiscoverOwnerSnapshot.fromConnection(
    SavedConnection(
      id: 'owned-profile-probe',
      label: 'Loopback fixture',
      host: '127.0.0.1',
      port: 8764,
      apiKey: 'fixture-only-not-a-credential',
      gatewayProfile: 'profile-fixture',
    ),
    gatewayIdentity: _identity,
  );
  server.listen((request) async {
    try {
      final path = request.uri.path;
      Object? response;
      if (path == '/probe/status') {
        response = _status();
      } else if (path == '/probe/open') {
        await _open(request.uri.queryParameters['phase'] ?? 'open');
        response = {'ok': true};
      } else if (path == '/probe/release') {
        if (!_release.isCompleted) _release.complete();
        _event('metadata-released');
        response = {'ok': true};
      } else if (path == '/probe/measure') {
        final watch = Stopwatch()..start();
        final controller = _controller!;
        final rows = controller.buildPluginItems(applyFilters: false).length;
        final projectionUs = watch.elapsedMicroseconds;
        watch.reset();
        final recommendations = controller.forYouRecommendations;
        _event('warm-getters', {
          'rows': rows,
          'projectionUs': projectionUs,
          'rankingUs': watch.elapsedMicroseconds,
          'recommendations': recommendations.pluginsAndTools.length,
        });
        response = {'ok': true};
      } else if (path == '/probe/rebuild') {
        final watch = Stopwatch()..start();
        final controller = _controller!;
        controller.setFilter(
          controller.filter == DiscoverFilterMode.all
              ? DiscoverFilterMode.available
              : DiscoverFilterMode.all,
        );
        _event('filter-callback', {'elapsedUs': watch.elapsedMicroseconds});
        response = {'ok': true};
      } else if (path.startsWith('/api/')) {
        _reads.update(path, (n) => n + 1, ifAbsent: () => 1);
        if (path == '/api/dashboard/plugins/catalog') {
          _event('catalogue-request-held');
          await _release.future;
          request.response.headers.contentType = ContentType.json;
          request.response.write(_payload);
          await request.response.close();
          return;
        }
        response = switch (path) {
          '/api/skills' => [
            {
              'name': 'fixture-skill',
              'enabled': true,
              'description': 'Installed fixture skill',
            },
          ],
          '/api/skills/hub/official' => {'skills': <Object>[]},
          '/api/skills/hub/sources' => {
            'sources': <Object>[],
            'featured': <Object>[],
          },
          _ => throw StateError('Unexpected fixture read: $path'),
        };
      } else {
        throw StateError('Unknown probe endpoint');
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(response));
    } catch (error) {
      request.response.statusCode = 500;
      request.response.write('$error');
      _event('probe-error', {'message': '$error'});
    } finally {
      await request.response.close();
    }
  });
  WidgetsBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
    for (final frame in timings) {
      _frames.add({
        'phase': _phase,
        'atMs': _clock.elapsedMilliseconds,
        'buildUs': frame.buildDuration.inMicroseconds,
        'rasterUs': frame.rasterDuration.inMicroseconds,
        'totalUs': frame.totalSpan.inMicroseconds,
      });
    }
    if (_frames.length > 2400) _frames.removeRange(0, _frames.length - 2400);
  });
  Timer.periodic(const Duration(milliseconds: 16), (_) {
    final now = _clock.elapsedMilliseconds;
    final gap = now - _lastBeat;
    if (_lastBeat != 0 && gap > _maxGap) _maxGap = gap;
    _lastBeat = now;
    _beats++;
  });
  runApp(
    MaterialApp(
      navigatorKey: _navigation,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        appBar: AppBar(title: const Text('Discover PROFILE probe')),
        body: const Center(
          child: Text('Loopback-only · 3,000 entries · no external consent'),
        ),
      ),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => _event('shell-painted', {
      'profileMode': kProfileMode,
      'fixtureBytes': utf8.encode(_payload).length,
      'fontFamily': NgType.family,
    }),
  );
}
