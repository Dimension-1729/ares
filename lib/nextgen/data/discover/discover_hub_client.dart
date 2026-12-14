// Connected Hermes gateway client for Discover: lists installed plugins and
// skills, browses/searches/inspects the Skills Hub, and installs plugins or
// skills on the connected Hermes (local or remote).
import '../../../core/services/ws_client.dart' show JsonRpcError;
import '../nextgen_gateway.dart';
import 'discover_categories.dart';
import 'discover_models.dart';

/// Injectable seam for Discover's gateway operations. Tests supply a fake.
abstract class DiscoverGatewayHost {
  bool get isConnected;
  String get connectionLabel;

  Future<List<InstalledPluginInfo>> listInstalledPlugins();
  Future<List<InstalledSkillInfo>> listInstalledSkills();
  Future<List<DiscoverItem>> browseHubSkills({int page = 1, int pageSize = 20});
  Future<List<DiscoverItem>> searchHubSkills(String query);
  Future<DiscoverSkillInspect?> inspectHubSkill(String identifier);

  Future<DiscoverInstallResult> installCatalogPlugin(
    String catalogName, {
    bool acceptCapabilities = false,
    bool force = false,
  });

  Future<DiscoverInstallResult> installSkill(String identifier);
}

/// Real implementation backed by [NextGenGateway].
class GatewayDiscoverHost implements DiscoverGatewayHost {
  GatewayDiscoverHost(this._gateway);

  final NextGenGateway _gateway;

  @override
  bool get isConnected => _gateway.state.isConnected;

  @override
  String get connectionLabel {
    final base = _gateway.connection.label.trim();
    final profile = _gateway.profile;
    if (profile != null && profile.isNotEmpty) {
      return '$base · $profile';
    }
    return base;
  }

  Map<String, dynamic> _scoped(Map<String, dynamic> params) {
    final profile = _gateway.profile;
    if (profile == null || params.containsKey('profile')) return params;
    return {...params, 'profile': profile};
  }

  @override
  Future<List<InstalledPluginInfo>> listInstalledPlugins() async {
    final result = await _gateway.call(
      'plugins.manage',
      _scoped(const {'action': 'list'}),
    );
    final rows = result['plugins'];
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map && row['name'] is String)
          InstalledPluginInfo(
            name: (row['name'] as String).trim(),
            key: '${row['key'] ?? ''}'.trim(),
            status: '${row['status'] ?? ''}'.trim(),
            description: '${row['description'] ?? ''}'.trim(),
            source: '${row['source'] ?? ''}'.trim(),
            catalogName: row['catalog_name'] is String
                ? (row['catalog_name'] as String).trim()
                : null,
          ),
    ];
  }

  @override
  Future<List<InstalledSkillInfo>> listInstalledSkills() async {
    final result = await _gateway.call(
      'skills.manage',
      _scoped(const {'action': 'list'}),
    );
    return parseInstalledSkillsPayload(result);
  }

  @override
  Future<List<DiscoverItem>> browseHubSkills({
    int page = 1,
    int pageSize = 20,
  }) async {
    final result = await _gateway.call(
      'skills.manage',
      _scoped({'action': 'browse', 'page': page, 'page_size': pageSize}),
    );
    return parseHubBrowsePayload(result);
  }

  @override
  Future<List<DiscoverItem>> searchHubSkills(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final result = await _gateway.call(
      'skills.manage',
      _scoped({'action': 'search', 'query': trimmed}),
    );
    return parseHubSearchPayload(result);
  }

  @override
  Future<DiscoverSkillInspect?> inspectHubSkill(String identifier) async {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty) return null;
    final result = await _gateway.call(
      'skills.manage',
      _scoped({'action': 'inspect', 'query': trimmed}),
    );
    final info = result['info'];
    if (info is! Map || info.isEmpty) return null;
    return DiscoverSkillInspect(
      name: info['name'] is String ? (info['name'] as String).trim() : null,
      description: info['description'] is String
          ? (info['description'] as String).trim()
          : null,
      source: info['source'] is String
          ? (info['source'] as String).trim()
          : null,
      identifier: info['identifier'] is String
          ? (info['identifier'] as String).trim()
          : null,
      tags: info['tags'] is List
          ? [
              for (final t in info['tags'] as List)
                if (t is String && t.trim().isNotEmpty) t.trim(),
            ]
          : const [],
      skillMdPreview: info['skill_md_preview'] is String
          ? info['skill_md_preview'] as String
          : null,
    );
  }

  @override
  Future<DiscoverInstallResult> installCatalogPlugin(
    String catalogName, {
    bool acceptCapabilities = false,
    bool force = false,
  }) async {
    try {
      final result = await _gateway.call(
        'plugins.manage',
        _scoped({
          'action': 'install',
          'identifier': '',
          'catalog_name': catalogName,
          'enable': true,
          if (acceptCapabilities) 'accept_capabilities': true,
          if (force) 'force': true,
        }),
        timeout: const Duration(minutes: 3),
      );
      return parsePluginInstallResponse(result);
    } on JsonRpcError catch (error) {
      return parsePluginInstallRpcError(error);
    } catch (error) {
      return DiscoverInstallResult(
        status: DiscoverInstallStatus.refused,
        message: _cleanError(error),
      );
    }
  }

  @override
  Future<DiscoverInstallResult> installSkill(String identifier) async {
    try {
      final result = await _gateway.call(
        'skills.manage',
        _scoped({'action': 'install', 'query': identifier}),
        timeout: const Duration(minutes: 3),
      );
      if (result['installed'] == true) {
        return const DiscoverInstallResult(
          status: DiscoverInstallStatus.installed,
        );
      }
      final errorText = '${result['error'] ?? result['message'] ?? ''}'.trim();
      return DiscoverInstallResult(
        status: DiscoverInstallStatus.refused,
        message: errorText.isEmpty ? 'Skill installation failed.' : errorText,
      );
    } on JsonRpcError catch (error) {
      return parseSkillInstallRpcError(error);
    } catch (error) {
      return DiscoverInstallResult(
        status: DiscoverInstallStatus.refused,
        message: _cleanError(error),
      );
    }
  }
}

/// Parses `skills.manage` `action: 'list'` (`skills`: map of category -> names,
/// or defensively a list of strings/maps).
List<InstalledSkillInfo> parseInstalledSkillsPayload(
  Map<String, dynamic> payload,
) {
  final raw = payload['skills'];
  final out = <InstalledSkillInfo>[];
  final seen = <String>{};
  if (raw is Map) {
    for (final entry in raw.entries) {
      final category = '${entry.key}'.trim();
      final names = entry.value;
      if (names is! List) continue;
      for (final item in names) {
        final name = item is String
            ? item.trim()
            : (item is Map && item['name'] is String
                  ? (item['name'] as String).trim()
                  : '');
        if (name.isNotEmpty && seen.add(name.toLowerCase())) {
          out.add(InstalledSkillInfo(name: name, category: category));
        }
      }
    }
  } else if (raw is List) {
    for (final item in raw) {
      if (item is String && item.trim().isNotEmpty) {
        final name = item.trim();
        if (seen.add(name.toLowerCase())) {
          out.add(InstalledSkillInfo(name: name));
        }
      } else if (item is Map && item['name'] is String) {
        final name = (item['name'] as String).trim();
        final category = item['category'] is String
            ? (item['category'] as String).trim()
            : '';
        if (name.isNotEmpty && seen.add(name.toLowerCase())) {
          out.add(InstalledSkillInfo(name: name, category: category));
        }
      }
    }
  }
  return out;
}

/// Parses `skills.manage` `action: 'browse'` items.
List<DiscoverItem> parseHubBrowsePayload(Map<String, dynamic> payload) {
  final raw = payload['items'];
  if (raw is! List) return const [];
  return _parseHubRows(raw);
}

/// Parses `skills.manage` `action: 'search'` results.
List<DiscoverItem> parseHubSearchPayload(Map<String, dynamic> payload) {
  final raw = payload['results'] ?? payload['items'];
  if (raw is! List) return const [];
  return _parseHubRows(raw);
}

List<DiscoverItem> _parseHubRows(List<dynamic> raw) {
  final items = <DiscoverItem>[];
  final seen = <String>{};
  for (final row in raw) {
    if (row is! Map) continue;
    final name = row['name'] is String ? (row['name'] as String).trim() : '';
    final rawIdentifier = row['identifier'] is String
        ? (row['identifier'] as String).trim()
        : '';
    final identifier = rawIdentifier.isNotEmpty ? rawIdentifier : name;
    if (identifier.isEmpty || !seen.add(identifier.toLowerCase())) continue;

    final description = row['description'] is String
        ? (row['description'] as String).trim()
        : '';
    final source = row['source'] is String
        ? (row['source'] as String).trim().toLowerCase()
        : '';
    final trust = row['trust'] is String
        ? (row['trust'] as String).trim().toLowerCase()
        : '';
    final tier = _tierFromHub(source: source, trust: trust);
    final directory = switch (source) {
      'clawhub' => DiscoverDirectory.clawhub,
      'browse-sh' => DiscoverDirectory.browseSh,
      _ => DiscoverDirectory.hermesHub,
    };

    final displayName = name.isNotEmpty
        ? humaniseDiscoverName(name)
        : humaniseDiscoverName(identifier);
    final categories = classifyDiscoverCategories(
      rawCategories: [if (source.isNotEmpty) source],
      title: displayName,
      summary: description,
      description: description,
      directory: directory,
    );

    items.add(
      DiscoverItem(
        id: 'hub:$identifier',
        name: name.isNotEmpty ? name : identifier.split('/').last,
        title: displayName,
        summary: description,
        description: description,
        kind: DiscoverKind.skill,
        directory: directory,
        tier: tier,
        installRequest: DiscoverSkillInstallRequest(identifier),
        categories: categories,
        maintainer: source.isNotEmpty ? source : null,
      ),
    );
  }
  return items;
}

DiscoverTier _tierFromHub({required String source, required String trust}) {
  if (source == 'official' || trust == 'builtin' || trust == 'official') {
    return DiscoverTier.official;
  }
  if (trust == 'trusted' || trust == 'verified') {
    return DiscoverTier.verified;
  }
  if (trust == 'community' || source == 'clawhub' || source == 'browse-sh') {
    return DiscoverTier.community;
  }
  return DiscoverTier.unknown;
}

/// Parses a `plugins.manage` install response map (including refusal shapes).
DiscoverInstallResult parsePluginInstallResponse(Map<String, dynamic> result) {
  final deltaLines = _linesFrom(result['delta_lines']);
  final scanLines = _linesFrom(result['scan_findings']);
  final error = result['error']?.toString().trim();
  final message = error != null && error.isNotEmpty
      ? error
      : result['message']?.toString().trim();

  if (result['consent_required'] == true) {
    return DiscoverInstallResult(
      status: DiscoverInstallStatus.consentRequired,
      message: message,
      lines: deltaLines,
    );
  }
  if (result['scan_blocked'] == true) {
    return DiscoverInstallResult(
      status: DiscoverInstallStatus.scanBlocked,
      message: message,
      lines: scanLines,
    );
  }
  if (result['ok'] == false) {
    return DiscoverInstallResult(
      status: DiscoverInstallStatus.refused,
      message: message,
      lines: [...deltaLines, ...scanLines],
    );
  }
  return const DiscoverInstallResult(status: DiscoverInstallStatus.installed);
}

/// Parses a `JsonRpcError` returned by `plugins.manage` `install`.
DiscoverInstallResult parsePluginInstallRpcError(JsonRpcError error) {
  final data = error.data;
  final deltaLines = _linesFrom(data['delta_lines']);
  final scanLines = _linesFrom(data['scan_findings']);
  if (data['consent_required'] == true) {
    return DiscoverInstallResult(
      status: DiscoverInstallStatus.consentRequired,
      message: error.message.trim(),
      lines: deltaLines,
    );
  }
  if (data['scan_blocked'] == true) {
    return DiscoverInstallResult(
      status: DiscoverInstallStatus.scanBlocked,
      message: error.message.trim(),
      lines: scanLines,
    );
  }
  return DiscoverInstallResult(
    status: DiscoverInstallStatus.refused,
    message: error.message.trim(),
    lines: [...deltaLines, ...scanLines],
  );
}

/// Parses a `JsonRpcError` (typically code 5031 with `data.log`) from
/// `skills.manage` `install`.
DiscoverInstallResult parseSkillInstallRpcError(JsonRpcError error) {
  final log = error.data['log'];
  final lines = <String>[
    if (log is String && log.trim().isNotEmpty)
      ...log.trim().split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty),
  ];
  final message = error.message.trim();
  final blocked =
      message.toLowerCase().contains('security scan') ||
      lines.any((l) => l.toLowerCase().contains('security scan'));
  return DiscoverInstallResult(
    status: blocked
        ? DiscoverInstallStatus.scanBlocked
        : DiscoverInstallStatus.refused,
    message: message.isNotEmpty
        ? message
        : (lines.isNotEmpty ? lines.last : 'Skill installation refused.'),
    lines: lines,
  );
}

List<String> _linesFrom(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map)
        '${item['description'] ?? item['message'] ?? item['pattern_id'] ?? item}'
            .trim()
      else if ('$item'.trim().isNotEmpty)
        '$item'.trim(),
  ];
}

String _cleanError(Object error) => '$error'
    .replaceFirst('Bad state: ', '')
    .replaceFirst('Exception: ', '')
    .trim();
