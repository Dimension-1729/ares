import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../nextgen/data/discover/discover_categories.dart'
    as discover_categories;
import '../../nextgen/data/discover/discover_models.dart' as discover;

import '../../nextgen/data/discover/discover_models.dart'
    show isSafeRasterImageUrl, isStreamableVideoUrl, partitionMediaUrls;
import '../services/connection_manager.dart';
import '../services/ws_client.dart';

/// Cache invalidation only; carries no request values or credentials.
final _capabilityCatalogueChanges = StreamController<String>.broadcast(
  sync: true,
);
Stream<String> get capabilityCatalogueMutations =>
    _capabilityCatalogueChanges.stream;

/// One dashboard HTTP result. Bodies are decoded by [CapabilityAdmin]; callers
/// do not log them.
typedef CapabilityRest =
    Future<CapabilityResponse> Function(
      String method,
      String path, {
      Map<String, String>? query,
      Object? body,
      Duration? timeout,
    });

/// One JSON-RPC call on the connection's own gateway socket.
typedef CapabilityRpc =
    Future<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    );

/// Live admission check evaluated immediately before physical dispatch.
typedef CapabilityMaySend = bool Function();

/// Guarded REST transport forwarding [maySend] into lower-level auth/send gates.
typedef CapabilityGuardedRest =
    Future<CapabilityResponse> Function(
      String method,
      String path, {
      Map<String, String>? query,
      Object? body,
      Duration? timeout,
      CapabilityMaySend? maySend,
    });

/// Guarded JSON-RPC transport forwarding [maySend] across socket reconnects.
typedef CapabilityGuardedRpc =
    Future<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params, {
      CapabilityMaySend? maySend,
    });

class CapabilityResponse {
  const CapabilityResponse(this.statusCode, this.body);

  final int statusCode;
  final String body;
}

enum CapabilityFailure {
  enterALabel,
  enterAValidUrlLikeHttpsExampleCom,
  enterTheIdentifierAndPassword,
  enterTheCardNameNumberExpiryAndSecurityCode,
  enterTheStreetCityPostalCodeAndCountry,
  theGatewayReturnedAResponseThatCouldNotBeRead,
  theGatewayRefusedTheRequestStatus,
  thisConnectionHasNoGatewaySocketSoMethodIsUnavailable,
  chooseASkill,
  theSkillTextWasNotReturned,
  theSkillWasNotSaved,
  theSkillWasNotArchived,
  theSkillWasNotInstalled,
  skillUpdatesDidNotStart,
  theSkillWasNotRemoved,
  enterASkillOrPluginIdentifier,
  chooseAPlugin,
  thePluginWasNotRemoved,
  theDesktopHalfWasNotRemoved,
  thisGatewayDidNotGiveThePluginAStableKey,
  thePluginWasNotChanged,
  chooseAServer,
  nameTheServer,
  giveTheServerACommandOrAnHttpSUrl,
  chooseAToolset,
  toolBackendStatusWasNotReturned,
  chooseAProvider,
  thisProviderHasNoSetupAction,
  setupDidNotStart,
  chooseATerminalBackend,
  nameTheConnector,
  chooseAnAccount,
  reloadTheConnectorPolicyBeforeChangingToolGrants,
  chooseAnItem,
  chooseASource,
  enterTheMasterPassword,
  gatewayConfigWasNotReturned,
  chooseAKnownApprovalMode,
  useAPositiveLimit,
  thePolicyWasNotSaved,
  theServerWasNotRemoved,
  oauthFlowWasNotReturned,
  invalidAuthorizationUrl,
  theToolFilterWasNotSaved,
  enterAtLeastOneApiKey,
  theToolsetWasNotUpdated,
  theApiKeysWereNotSaved,
  chooseAModel,
  theModelWasNotSaved,
  theSkillPreviewWasNotReturned,
  theMcpConfigWasNotSaved,
  redactedMcpCredentials,
  skillNameRequired,
  skillNameTooLong,
  skillNameInvalid,
  skillCategoryTooLong,
  skillCategoryInvalid,
  skillDescriptionRequired,
  skillDescriptionTooLong,
  skillBodyRequired,
  skillContentTooLong,
  theSkillWasNotCreated,
  pluginRefMustBeFullSha,
}

String _failureEnglish(
  CapabilityFailure reason, {
  int? statusCode,
  String? method,
}) => switch (reason) {
  CapabilityFailure.enterALabel => 'Enter a label.',
  CapabilityFailure.enterAValidUrlLikeHttpsExampleCom =>
    'Enter a valid URL like https://example.com.',
  CapabilityFailure.enterTheIdentifierAndPassword =>
    'Enter the identifier and password.',
  CapabilityFailure.enterTheCardNameNumberExpiryAndSecurityCode =>
    'Enter the card name, number, expiry and security code.',
  CapabilityFailure.enterTheStreetCityPostalCodeAndCountry =>
    'Enter the street, city, postal code and country.',
  CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead =>
    'The gateway returned a response that could not be read.',
  CapabilityFailure.theGatewayRefusedTheRequestStatus =>
    'The gateway refused the request ($statusCode).',
  CapabilityFailure.thisConnectionHasNoGatewaySocketSoMethodIsUnavailable =>
    'This connection has no gateway socket, so $method is unavailable.',
  CapabilityFailure.chooseASkill => 'Choose a skill.',
  CapabilityFailure.theSkillTextWasNotReturned =>
    'The skill text was not returned.',
  CapabilityFailure.theSkillWasNotSaved => 'The skill was not saved.',
  CapabilityFailure.theSkillWasNotArchived => 'The skill was not archived.',
  CapabilityFailure.theSkillWasNotInstalled => 'The skill was not installed.',
  CapabilityFailure.skillUpdatesDidNotStart => 'Skill updates did not start.',
  CapabilityFailure.theSkillWasNotRemoved => 'The skill was not removed.',
  CapabilityFailure.enterASkillOrPluginIdentifier =>
    'Enter a skill or plugin identifier.',
  CapabilityFailure.chooseAPlugin => 'Choose a plugin.',
  CapabilityFailure.thePluginWasNotRemoved => 'The plugin was not removed.',
  CapabilityFailure.theDesktopHalfWasNotRemoved =>
    'The desktop half was not removed.',
  CapabilityFailure.thisGatewayDidNotGiveThePluginAStableKey =>
    'This gateway did not give the plugin a stable key.',
  CapabilityFailure.thePluginWasNotChanged => 'The plugin was not changed.',
  CapabilityFailure.chooseAServer => 'Choose a server.',
  CapabilityFailure.nameTheServer => 'Name the server.',
  CapabilityFailure.giveTheServerACommandOrAnHttpSUrl =>
    'Give the server a command or an http(s) URL.',
  CapabilityFailure.chooseAToolset => 'Choose a toolset.',
  CapabilityFailure.toolBackendStatusWasNotReturned =>
    'Tool backend status was not returned.',
  CapabilityFailure.chooseAProvider => 'Choose a provider.',
  CapabilityFailure.thisProviderHasNoSetupAction =>
    'This provider has no setup action.',
  CapabilityFailure.setupDidNotStart => 'Setup did not start.',
  CapabilityFailure.chooseATerminalBackend => 'Choose a terminal backend.',
  CapabilityFailure.nameTheConnector => 'Name the connector.',
  CapabilityFailure.chooseAnAccount => 'Choose an account.',
  CapabilityFailure.reloadTheConnectorPolicyBeforeChangingToolGrants =>
    'Reload the connector policy before changing tool grants.',
  CapabilityFailure.chooseAnItem => 'Choose an item.',
  CapabilityFailure.chooseASource => 'Choose a source.',
  CapabilityFailure.enterTheMasterPassword => 'Enter the master password.',
  CapabilityFailure.gatewayConfigWasNotReturned =>
    'Gateway config was not returned.',
  CapabilityFailure.chooseAKnownApprovalMode => 'Choose a known approval mode.',
  CapabilityFailure.useAPositiveLimit => 'Use a positive limit.',
  CapabilityFailure.thePolicyWasNotSaved => 'The policy was not saved.',
  CapabilityFailure.theServerWasNotRemoved => 'The server was not removed.',
  CapabilityFailure.oauthFlowWasNotReturned =>
    'The gateway did not return an OAuth flow.',
  CapabilityFailure.invalidAuthorizationUrl =>
    'The gateway returned an invalid authorisation URL.',
  CapabilityFailure.theToolFilterWasNotSaved =>
    'The tool filter was not saved.',
  CapabilityFailure.enterAtLeastOneApiKey => 'Enter at least one API key.',
  CapabilityFailure.theToolsetWasNotUpdated =>
    'The toolset could not be updated.',
  CapabilityFailure.theApiKeysWereNotSaved => 'The API keys were not saved.',
  CapabilityFailure.chooseAModel => 'Choose a model.',
  CapabilityFailure.theModelWasNotSaved => 'The model was not saved.',
  CapabilityFailure.theSkillPreviewWasNotReturned =>
    'The skill preview was not returned.',
  CapabilityFailure.theMcpConfigWasNotSaved =>
    'The MCP configuration was not saved.',
  CapabilityFailure.redactedMcpCredentials =>
    'Cannot save redacted credential values. Replace them with the real secret or an environment variable reference.',
  CapabilityFailure.skillNameRequired => 'Skill name is required.',
  CapabilityFailure.skillNameTooLong =>
    'Skill name must be at most $skillMaxNameLength characters.',
  CapabilityFailure.skillNameInvalid =>
    'Use lowercase letters, numbers, hyphens, dots and underscores, starting with a letter or number.',
  CapabilityFailure.skillCategoryTooLong =>
    'Category must be at most $skillMaxNameLength characters.',
  CapabilityFailure.skillCategoryInvalid =>
    'Category must be a single name using lowercase letters, numbers, hyphens, dots and underscores.',
  CapabilityFailure.skillDescriptionRequired => 'Description is required.',
  CapabilityFailure.skillDescriptionTooLong =>
    'Description must be at most $skillMaxDescriptionLength characters.',
  CapabilityFailure.skillBodyRequired => 'Skill instructions are required.',
  CapabilityFailure.skillContentTooLong =>
    'SKILL.md content exceeds $skillMaxContentChars characters.',
  CapabilityFailure.theSkillWasNotCreated => 'The skill was not created.',
  CapabilityFailure.pluginRefMustBeFullSha =>
    'Commit ref must be a full 40-character hex commit SHA.',
};

class CapabilityException implements Exception {
  const CapabilityException(
    String message, {
    this.statusCode,
    this.rpcCode,
    this.outcomeUnknown = false,
    this.superseded = false,
  }) : _message = message,
       reason = null,
       method = null;

  const CapabilityException.reason(
    this.reason, {
    this.statusCode,
    this.rpcCode,
    this.method,
    this.outcomeUnknown = false,
    this.superseded = false,
  }) : _message = null;

  const CapabilityException.superseded([
    String message = 'Selected gateway changed.',
  ]) : _message = message,
       reason = null,
       method = null,
       statusCode = null,
       rpcCode = null,
       outcomeUnknown = false,
       superseded = true;

  final String? _message;
  final CapabilityFailure? reason;
  final String? method;
  final int? statusCode;
  final int? rpcCode;
  final bool outcomeUnknown;
  final bool superseded;
  String get message =>
      _message ??
      _failureEnglish(reason!, statusCode: statusCode, method: method);
  bool get methodMissing => rpcCode == -32601;

  /// True when an older gateway lacks this REST route (FastAPI 404 "Not Found",
  /// a non-JSON 404, 405 Method Not Allowed, or 501). Distinct from a
  /// route-specific 404 such as "Server 'x' not found".
  bool get routeMissing =>
      statusCode == 404 &&
      (reason != null || message.trim().toLowerCase() == 'not found');

  bool get notSupported =>
      methodMissing || routeMissing || statusCode == 405 || statusCode == 501;

  bool get pluginActionUnsupported => notSupported || rpcCode == 4017;

  bool get permissionDenied =>
      statusCode == 401 ||
      statusCode == 403 ||
      rpcCode == 4003 ||
      rpcCode == -32001 ||
      rpcCode == -32003;

  @override
  String toString() => message;
}

class VaultFormException implements Exception {
  const VaultFormException(String message) : _message = message, reason = null;
  const VaultFormException.reason(this.reason) : _message = null;
  final String? _message;
  final CapabilityFailure? reason;
  String get message => _message ?? _failureEnglish(reason!);
  @override
  String toString() => message;
}

/// Learned or externally mounted skills can be rewritten. Bundled and hub
/// skills stay with their source.
bool skillIsEditable(String? provenance) =>
    provenance == 'agent' || provenance == 'external';

bool validVaultOrigin(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
  return uri.scheme == 'https' || uri.scheme == 'http';
}

String scrubSecrets(String text, Iterable<String> secrets) {
  var out = text;
  for (final secret in secrets) {
    if (secret.length >= 4) out = out.replaceAll(secret, '[redacted]');
  }
  return out;
}

String redactLogText(String text) {
  final scheme = ['be', 'arer'].join();
  return text
      .split('\n')
      .map((line) {
        final lower = line.toLowerCase();
        var redacted = line;
        if (lower.contains('authorization:')) {
          final start = lower.indexOf(scheme);
          if (start >= 0) {
            final value = RegExp(
              r'\S+',
            ).matchAsPrefix(line.substring(start + scheme.length).trimLeft());
            if (value != null) {
              final token = value.group(0)!;
              final at = line.indexOf(token, start + scheme.length);
              redacted = line.replaceRange(at, at + token.length, '[redacted]');
            }
          }
        }
        return redacted.replaceAllMapped(
          RegExp(
            r'(password|secret|token|api_key|cvc|card_number)(\s*[:=]\s*)(\S+)',
            caseSensitive: false,
          ),
          (match) => '${match[1]}${match[2]}[redacted]',
        );
      })
      .join('\n');
}

class SkillRecord {
  const SkillRecord({
    required this.name,
    required this.description,
    required this.enabled,
    required this.locked,
    required this.provenance,
  });

  final String name;
  final String description;
  final bool enabled;
  final bool locked;
  final String provenance;

  bool get editable => skillIsEditable(provenance);
}

/// Skill authoring limits mirrored from `tools/skill_manager_tool.py:106-110`
/// and `agent/skill_utils.py:846`.
const int skillMaxNameLength = 64;
const int skillMaxDescriptionLength = 1024;
const int skillDefaultDescriptionBudget = 60;
const int skillMaxContentChars = 100000;
final RegExp validSkillNamePattern = RegExp(r'^[a-z0-9][a-z0-9._-]*$');

/// Result from `POST /api/skills` (`hermes_cli/web_routers/skills.py:480-492`,
/// `tools/skill_manager_tool.py:501-509`).
class SkillCreateResult {
  const SkillCreateResult({
    required this.name,
    required this.path,
    this.message = '',
    this.category,
  });

  final String name;
  final String path;
  final String message;
  final String? category;
}

enum SkillFormField { name, category, description, body, general }

/// Validates a skill name using the exact rules in
/// `tools/skill_manager_tool.py:106,110,118-129`.
CapabilityFailure? validateSkillName(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return CapabilityFailure.skillNameRequired;
  if (value.length > skillMaxNameLength) {
    return CapabilityFailure.skillNameTooLong;
  }
  if (!validSkillNamePattern.hasMatch(value)) {
    return CapabilityFailure.skillNameInvalid;
  }
  return null;
}

/// Validates an optional skill category using the exact rules in
/// `tools/skill_manager_tool.py:131-141`.
CapabilityFailure? validateSkillCategory(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  if (value.contains('/') || value.contains(r'\')) {
    return CapabilityFailure.skillCategoryInvalid;
  }
  if (value.length > skillMaxNameLength) {
    return CapabilityFailure.skillCategoryTooLong;
  }
  if (!validSkillNamePattern.hasMatch(value)) {
    return CapabilityFailure.skillCategoryInvalid;
  }
  return null;
}

/// Normalises a single-line frontmatter description and validates it against
/// `tools/skill_manager_tool.py:107,160-165`.
CapabilityFailure? validateSkillDescription(String raw) {
  final normalized = _normalizeSkillDescription(raw);
  if (normalized.isEmpty) return CapabilityFailure.skillDescriptionRequired;
  if (normalized.length > skillMaxDescriptionLength) {
    return CapabilityFailure.skillDescriptionTooLong;
  }
  return null;
}

/// Validates the markdown body and total `SKILL.md` size against
/// `tools/skill_manager_tool.py:108,166-168,186-192`.
CapabilityFailure? validateSkillBody(
  String rawBody, {
  required String builtContent,
}) {
  if (rawBody.trim().isEmpty) return CapabilityFailure.skillBodyRequired;
  if (builtContent.length > skillMaxContentChars) {
    return CapabilityFailure.skillContentTooLong;
  }
  return null;
}

String _normalizeSkillDescription(String raw) =>
    raw.replaceAll(RegExp(r'\s*\r?\n\s*'), ' ').trim();

/// Builds a valid `SKILL.md` document (YAML frontmatter + markdown body) for
/// `POST /api/skills` (`tools/skill_manager_tool.py:144-168`).
///
/// Description is JSON-quoted (valid YAML scalar syntax) so colons, quotes and
/// `#` characters cannot break frontmatter parsing.
String buildSkillMarkdown({
  required String name,
  required String description,
  required String body,
}) {
  final cleanName = name.trim();
  final cleanDescription = _normalizeSkillDescription(description);
  final cleanBody = body.trim();
  return '---\n'
      'name: $cleanName\n'
      'description: ${jsonEncode(cleanDescription)}\n'
      '---\n'
      '\n'
      '$cleanBody\n';
}

/// Maps a server refusal message from `POST /api/skills`
/// (`tools/skill_manager_tool.py:118-192,471-498`) to the matching form field.
SkillFormField classifySkillServerError(String message) {
  final lower = message.toLowerCase();
  if (lower.contains('category')) return SkillFormField.category;
  if (lower.contains('description')) return SkillFormField.description;
  if (lower.contains('skill name') ||
      lower.contains('already exists') ||
      lower.contains('cannot create skill') ||
      lower.contains("'name' field")) {
    return SkillFormField.name;
  }
  if (lower.contains('skill.md') ||
      lower.contains('frontmatter') ||
      lower.contains('content')) {
    return SkillFormField.body;
  }
  return SkillFormField.general;
}

class SkillScan {
  const SkillScan({
    required this.verdict,
    required this.findings,
    required this.blocked,
    required this.caution,
  });

  final String verdict;
  final List<String> findings;
  final bool blocked;
  final bool caution;
}

class HubInstallResult {
  const HubInstallResult({
    required this.installed,
    required this.scan,
    this.action,
    this.pid,
  });

  final bool installed;
  final SkillScan scan;
  final String? action;
  final int? pid;
}

/// Result from `GET /api/actions/{name}/status`
/// (`hermes_cli/web_routers/actions.py:603-662`).
class ActionStatusRecord {
  const ActionStatusRecord({
    required this.name,
    required this.running,
    this.exitCode,
    this.pid,
    this.lines = const [],
  });

  final String name;
  final bool running;
  final int? exitCode;
  final int? pid;
  final List<String> lines;
}

/// Parses `hermes skills install` scan-block tail lines matching Desktop's
/// `parseInstallBlocked` (`apps/desktop/src/store/hub-actions.ts:201-227`).
String? parseSkillInstallBlockedLines(List<String> lines) {
  if (lines.isEmpty) return null;
  final text = lines.join('\n');
  final current = RegExp(
    r'Not installed:\s+the security scan found\s+(?:(\d+)\s+)?high-risk\s+pattern',
    caseSensitive: false,
  ).firstMatch(text);
  if (current != null) {
    return lines.reversed.take(3).toList().reversed.join('\n').trim();
  }
  final legacy = RegExp(
    r'Installation blocked:.*?\(([a-z_-]+) source \+ ([a-z_]+) verdict, (\d+) findings?\)',
    caseSensitive: false,
  ).firstMatch(text);
  if (legacy != null) {
    return lines.reversed.take(3).toList().reversed.join('\n').trim();
  }
  return null;
}

/// One configured hub source from `GET /api/skills/hub/sources`
/// (`hermes_cli/web_routers/skills.py:171-206`).
class SkillHubSource {
  const SkillHubSource({
    required this.id,
    required this.label,
    this.available,
    this.rateLimited = false,
    this.searchable = true,
  });

  final String id;
  final String label;
  final bool? available;
  final bool rateLimited;
  final bool searchable;
}

/// One official, featured or search-result skill from the Skills Hub
/// (`GET /api/skills/hub/{official,sources,search}`,
/// `hermes_cli/web_routers/skills.py:79-83,147-239`).
class SkillHubEntry {
  const SkillHubEntry({
    required this.name,
    required this.description,
    required this.source,
    required this.identifier,
    required this.trustLevel,
    this.repo,
    this.tags = const [],
    this.category,
    this.installed = false,
  });

  final String name;
  final String description;
  final String source;
  final String identifier;
  final String trustLevel;
  final String? repo;
  final List<String> tags;
  final String? category;
  final bool installed;
}

/// Configured hub sources, featured skills and installed identifiers
/// (`GET /api/skills/hub/sources`, `hermes_cli/web_routers/skills.py:171-206`).
class SkillHubSourcesCatalog {
  const SkillHubSourcesCatalog({
    required this.sources,
    required this.indexAvailable,
    required this.featured,
    required this.installedIdentifiers,
  });

  final List<SkillHubSource> sources;
  final bool indexAvailable;
  final List<SkillHubEntry> featured;
  final Set<String> installedIdentifiers;
}

/// Results from `GET /api/skills/hub/search`
/// (`hermes_cli/web_routers/skills.py:209-239`).
class SkillHubSearchResults {
  const SkillHubSearchResults({
    required this.results,
    required this.sourceCounts,
    required this.timedOut,
    required this.installedIdentifiers,
  });

  final List<SkillHubEntry> results;
  final Map<String, int> sourceCounts;
  final List<String> timedOut;
  final Set<String> installedIdentifiers;
}

/// Untrusted remote skill preview from `GET /api/skills/hub/preview`
/// (`hermes_cli/web_routers/skills.py:251-286`).
class SkillHubPreview {
  const SkillHubPreview({
    required this.name,
    required this.description,
    required this.source,
    required this.identifier,
    required this.trustLevel,
    this.repo,
    this.tags = const [],
    required this.skillMd,
    required this.files,
  });

  final String name;
  final String description;
  final String source;
  final String identifier;
  final String trustLevel;
  final String? repo;
  final List<String> tags;
  final String skillMd;
  final List<String> files;
}

/// One updatable hub skill from `GET /api/skills/hub/updates`
/// (`hermes_cli/web_routers/skills.py:127-144`).
class SkillHubUpdate {
  const SkillHubUpdate({
    required this.name,
    required this.identifier,
    required this.source,
  });

  final String name;
  final String identifier;
  final String source;
}

/// A full 40-character hexadecimal git commit SHA.
final RegExp fullCommitShaPattern = RegExp(r'^[0-9a-fA-F]{40}$');

/// True when [value] is a valid 40-character hex commit SHA.
bool isFullCommitSha(String value) =>
    fullCommitShaPattern.hasMatch(value.trim());

/// True when [identifier] uses an insecure (`http://`) or local (`file://`)
/// URL scheme (`hermes_cli/plugins_cmd_inspect.py:174`).
bool isInsecurePluginSource(String identifier) {
  final lower = identifier.trim().toLowerCase();
  return lower.startsWith('http://') || lower.startsWith('file://');
}

class PluginServerSummary {
  const PluginServerSummary({
    required this.name,
    required this.state,
    this.sentence = '',
  });

  final String name;
  final String state;
  final String sentence;
}

class PluginRecord {
  const PluginRecord({
    required this.name,
    required this.key,
    required this.description,
    required this.status,
    required this.hasDesktopHalf,
    this.version = '',
    this.source = '',
    this.portable = false,
    this.catalogName,
    this.catalogTier,
    this.installedSha,
    this.catalogSha,
    this.catalogVersion,
    this.updateAvailable = false,
    this.updateTarget,
    this.pinnedSha,
    this.tools = const [],
    this.hasSettingsSchema = false,
    this.missingRequiredSettings = const [],
    this.servers = const [],
  });

  final String name;
  final String key;
  final String description;
  final String status;
  final bool hasDesktopHalf;
  final String version;
  final String source;
  final bool portable;
  final String? catalogName;
  final String? catalogTier;
  final String? installedSha;
  final String? catalogSha;
  final String? catalogVersion;
  final bool updateAvailable;
  final String? updateTarget;
  final String? pinnedSha;
  final List<String> tools;
  final bool hasSettingsSchema;
  final List<String> missingRequiredSettings;
  final List<PluginServerSummary> servers;

  bool get enabled => status == 'enabled' || status == 'active';
  bool get removable => source.isEmpty ? true : source != 'bundled';
}

/// Curated plugin-catalog entry (`GET /api/dashboard/plugins/catalog` or
/// Desktop's `/docs/api/plugins.json`).
class PluginCatalogEntry {
  const PluginCatalogEntry({
    required this.name,
    required this.description,
    required this.repo,
    required this.sha,
    required this.tier,
    required this.category,
    this.title = '',
    this.maintainer = '',
    this.subdir = '',
    this.version = '',
    this.requiresHermes = '',
    this.docsUrl = '',
    this.platforms = const [],
    this.providesTools = const [],
    this.providesHooks = const [],
    this.providesMiddleware = const [],
    this.requiresEnv = const [],
    this.knownIssues = const [],
    this.installed = false,
    this.installedSha,
    this.updateAvailable = false,
    this.runtimeStatus,
    this.imageUrl,
    this.screenshots = const [],
    this.videoUrls = const [],
    this.tags = const [],
    this.topicCategories,
  });

  final Set<discover.DiscoverCategory>? topicCategories;
  final String name;
  final String title;
  final String description;
  final String repo;
  final String sha;
  final String subdir;
  final String tier;
  final String category;
  final String maintainer;
  final String version;
  final String requiresHermes;
  final String docsUrl;
  final List<String> platforms;
  final List<String> providesTools;
  final List<String> providesHooks;
  final List<String> providesMiddleware;
  final List<String> requiresEnv;
  final List<String> knownIssues;
  final bool installed;
  final String? installedSha;
  final bool updateAvailable;
  final String? runtimeStatus;
  final String? imageUrl;
  final List<String> screenshots;
  final List<String> videoUrls;
  final List<String> tags;

  String get displayName => title.trim().isNotEmpty ? title.trim() : name;

  String get installIdentifier => subdir.isNotEmpty ? '$repo#$subdir' : repo;
}

class RemovedPluginEntry {
  const RemovedPluginEntry({
    required this.name,
    this.repo = '',
    this.reason = '',
    this.date = '',
  });

  final String name;
  final String repo;
  final String reason;
  final String date;
}

class PluginCatalogFeed {
  const PluginCatalogFeed({
    required this.entries,
    this.removed = const [],
    this.generatedAt,
    required this.fromGateway,
  });

  final List<PluginCatalogEntry> entries;
  final List<RemovedPluginEntry> removed;
  final String? generatedAt;
  final bool fromGateway;
}

class PluginInspection {
  const PluginInspection({
    required this.ok,
    this.agent = false,
    this.desktop = false,
    this.agentName,
    this.desktopName,
    this.sha,
    this.warnings = const [],
    this.insecure = false,
    this.error,
    this.unsupported = false,
  });

  final bool ok;
  final bool agent;
  final bool desktop;
  final String? agentName;
  final String? desktopName;
  final String? sha;
  final List<String> warnings;
  final bool insecure;
  final String? error;
  final bool unsupported;
}

class PluginInstallOutcome {
  const PluginInstallOutcome({
    required this.ok,
    this.pluginName,
    this.enabled,
    this.keptDisabled = false,
    this.restartRequired = false,
    this.gatewayReloaded = false,
    this.missingEnv = const [],
    this.warnings = const [],
    this.knownIssues = const [],
    this.pythonDependencies = const [],
    this.missingDependencies = const [],
    this.liveSkills = const [],
    this.liveMcpServers = const [],
    this.deferredKinds = const [],
    this.consentRequired = false,
    this.scanBlocked = false,
    this.sourceMoved = false,
    this.exists = false,
    this.lines = const [],
    this.message,
    this.loadError,
  });

  final bool ok;
  final String? pluginName;
  final bool? enabled;
  final bool keptDisabled;
  final bool restartRequired;
  final bool gatewayReloaded;
  final List<String> missingEnv;
  final List<String> warnings;
  final List<String> knownIssues;
  final List<String> pythonDependencies;
  final List<String> missingDependencies;
  final List<String> liveSkills;
  final List<String> liveMcpServers;
  final List<String> deferredKinds;
  final bool consentRequired;
  final bool scanBlocked;
  final bool sourceMoved;
  final bool exists;
  final List<String> lines;
  final String? message;
  final String? loadError;
}

class PluginToggleOutcome {
  const PluginToggleOutcome({
    required this.ok,
    this.unchanged = false,
    this.restartRequired = false,
    this.gatewayReloaded = false,
    this.name,
    this.missingDependencies = const [],
  });

  final bool ok;
  final bool unchanged;
  final bool restartRequired;
  final bool gatewayReloaded;
  final String? name;
  final List<String> missingDependencies;
}

class PluginUpdateCheckRow {
  const PluginUpdateCheckRow({
    required this.name,
    required this.klass,
    this.current,
    this.latest,
    this.updateAvailable,
    this.needsFixing,
    this.minHermes,
    this.reason = '',
  });

  final String name;
  final String klass;
  final String? current;
  final String? latest;
  final bool? updateAvailable;
  final String? needsFixing;
  final String? minHermes;
  final String reason;
}

class PluginCatalogLookupResult {
  const PluginCatalogLookupResult({required this.status, this.entry});

  final String status;
  final PluginCatalogEntry? entry;
}

class PluginMutation {
  const PluginMutation({
    required this.ok,
    this.consentRequired = false,
    this.scanBlocked = false,
    this.unchanged = false,
    this.restartRequired = false,
    this.gatewayReloaded = false,
    this.name,
    this.sha,
    this.warnings = const [],
    this.pythonDependencies = const [],
    this.missingDependencies = const [],
    this.missingIn = const [],
    this.loadError,
    this.liveSkills = const [],
    this.liveMcpServers = const [],
    this.deferredKinds = const [],
    this.lines = const [],
    this.message,
  });

  final bool ok;
  final bool consentRequired;
  final bool scanBlocked;
  final bool unchanged;
  final bool restartRequired;
  final bool gatewayReloaded;
  final String? name;
  final String? sha;
  final List<String> warnings;
  final List<String> pythonDependencies;
  final List<String> missingDependencies;
  final List<String> missingIn;
  final String? loadError;
  final List<String> liveSkills;
  final List<String> liveMcpServers;
  final List<String> deferredKinds;
  final List<String> lines;
  final String? message;
}

/// Per-server MCP tool filter (`hermes_cli/mcp_config.py:526-546`).
/// When [include] is non-null, only those tools are exposed; otherwise when
/// [exclude] is non-empty, those tools are hidden.
class McpToolsFilter {
  const McpToolsFilter({this.include, this.exclude});

  final List<String>? include;
  final List<String>? exclude;

  bool get isEmpty => include == null && (exclude == null || exclude!.isEmpty);

  static McpToolsFilter? parse(Object? raw) {
    if (raw is! Map) return null;
    List<String>? readList(Object? value) {
      if (value is! List) return null;
      return [
        for (final item in value)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    }

    final include = readList(raw['include']);
    if (include != null) {
      return McpToolsFilter(include: include);
    }
    final exclude = readList(raw['exclude']);
    if (exclude != null && exclude.isNotEmpty) {
      return McpToolsFilter(exclude: exclude);
    }
    return null;
  }

  Map<String, Object?> toJson() {
    if (include != null) return {'include': include};
    if (exclude != null && exclude!.isNotEmpty) return {'exclude': exclude};
    return const {};
  }
}

/// Snapshot of a gateway-hosted MCP OAuth flow
/// (`tools/mcp/auth/flows.py:175-186` and `hermes_cli/web_routers/mcp.py:297`).
class McpOAuthFlow {
  const McpOAuthFlow({
    required this.flowId,
    required this.serverName,
    required this.status,
    this.authorizationUrl,
    this.error,
    this.discoveryError,
    this.tools = const [],
  });

  final String flowId;
  final String serverName;
  final String status;
  final String? authorizationUrl;
  final String? error;
  final String? discoveryError;
  final List<String> tools;

  bool get isApproved => status == 'approved';
  bool get isError => status == 'error' || status == 'expired';
  bool get isPending =>
      status == 'starting' || status == 'authorization_required';
}

class McpServerRecord {
  const McpServerRecord({
    required this.name,
    required this.enabled,
    required this.detail,
    this.transport = '',
    this.url,
    this.auth,
    this.source = 'config',
    this.plugin,
    this.toolsFilter,
  });

  final String name;
  final bool enabled;
  final String detail;
  final String transport;
  final String? url;
  final String? auth;
  final String source;
  final String? plugin;
  final McpToolsFilter? toolsFilter;

  bool get isPlugin =>
      source == 'plugin' || (plugin != null && plugin!.isNotEmpty);

  /// Plugin-provided servers return HTTP 409 on DELETE
  /// (`hermes_cli/web_routers/mcp.py:176-179`).
  bool get canRemove => !isPlugin;

  /// Matches `hermes_cli/web_routers/mcp.py:254-258`: OAuth applies to HTTP
  /// servers that do not use static header/API-key auth.
  bool get supportsOAuth {
    final hasUrl = url != null && url!.trim().isNotEmpty;
    final isHttp = transport == 'http' || hasUrl;
    if (!isHttp) return false;
    return auth != 'header';
  }
}

class McpServerSpec {
  const McpServerSpec.stdio({
    required this.command,
    this.args = const [],
    this.cwd,
  }) : url = null;

  const McpServerSpec.http({required this.url})
    : command = null,
      args = const [],
      cwd = null;

  final String? command;
  final List<String> args;
  final String? cwd;
  final String? url;

  Map<String, Object?> toJson() {
    if (url != null) return {'url': url};
    return {
      'command': command,
      'args': args,
      if (cwd != null && cwd!.isNotEmpty) 'cwd': cwd,
    };
  }

  @override
  String toString() => url != null ? 'http' : 'stdio';
}

class McpProbe {
  const McpProbe({required this.ok, required this.tools, this.error});

  final bool ok;
  final List<String> tools;
  final String? error;
}

/// Raw `mcp_servers` configuration read from `GET /api/config?include_defaults=false`
/// (`hermes_cli/web_routers/config_env.py:82-93`, `read_raw_config()`).
///
/// Contains only user-defined servers from `config.yaml` (never plugin-provided
/// servers). [redactedPaths] lists any credential paths that arrived masked on
/// read so the editor can warn the user and refuse saving a redaction marker
/// over a real secret.
class McpServersDocument {
  const McpServersDocument({
    required this.servers,
    this.redactedPaths = const [],
  });

  final Map<String, Map<String, Object?>> servers;
  final List<String> redactedPaths;
}

enum McpConfigParseErrorKind {
  syntaxError,
  rootNotObject,
  unwrappedSingleServer,
  wrapperNotObject,
  entryNameEmpty,
  entryNotObject,
}

class McpConfigParseException implements Exception {
  const McpConfigParseException({
    required this.kind,
    this.line,
    this.column,
    this.detail,
  });

  final McpConfigParseErrorKind kind;
  final int? line;
  final int? column;
  final String? detail;

  @override
  String toString() => switch (kind) {
    McpConfigParseErrorKind.syntaxError =>
      'Invalid JSON at line ${line ?? 1}, column ${column ?? 1}: ${detail ?? ''}',
    McpConfigParseErrorKind.rootNotObject =>
      'Configuration must be a JSON object.',
    McpConfigParseErrorKind.unwrappedSingleServer =>
      'Wrap the server in {"mcpServers": {"name": ...}} so it has a name.',
    McpConfigParseErrorKind.wrapperNotObject =>
      'mcpServers must be a JSON object.',
    McpConfigParseErrorKind.entryNameEmpty =>
      'Each MCP server must have a non-empty name.',
    McpConfigParseErrorKind.entryNotObject =>
      "Server '${detail ?? ''}' must be a JSON object.",
  };
}

/// Formats `mcp_servers` using the same `{"mcpServers": ...}` wrapper and
/// 2-space indentation as Hermes Desktop
/// (`apps/desktop/src/app/capabilities/mcp/mcp-doc.ts:5`).
String formatMcpServersJson(Map<String, Map<String, Object?>> servers) =>
    const JsonEncoder.withIndent('  ').convert({'mcpServers': servers});

/// Computes 1-based line and column numbers for a character offset in [text].
({int line, int column}) lineColumnForOffset(String text, int offset) {
  final clamped = offset.clamp(0, text.length);
  var line = 1;
  var lastNewline = -1;
  for (var i = 0; i < clamped; i++) {
    if (text.codeUnitAt(i) == 0x0A) {
      line++;
      lastNewline = i;
    }
  }
  return (line: line, column: clamped - lastNewline);
}

/// Parses and validates an MCP configuration JSON document on the device before
/// calling `PUT /api/mcp/servers`.
///
/// Mirrors Desktop's `parseServersDoc` + `normalizeEntry`
/// (`apps/desktop/src/app/capabilities/mcp/mcp-doc.ts:7-27`,
/// `apps/desktop/src/lib/mcp-servers.ts:16-24`) and the backend's
/// `_replace_mcp_servers` (`hermes_cli/mcp_config.py:286-306`):
/// accepts `{"mcpServers": {...}}`, `{"mcp_servers": {...}}` or a bare
/// `{"name": {...}}` map, rejects unwrapped single-server objects and
/// non-object entries, and normalises `type` to `transport` when absent.
Map<String, Map<String, Object?>> parseMcpServersJson(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (error) {
    final pos = lineColumnForOffset(raw, error.offset ?? 0);
    throw McpConfigParseException(
      kind: McpConfigParseErrorKind.syntaxError,
      line: pos.line,
      column: pos.column,
      detail: error.message,
    );
  }

  if (decoded is! Map) {
    throw const McpConfigParseException(
      kind: McpConfigParseErrorKind.rootNotObject,
    );
  }

  final Map<Object?, Object?> rawMap;
  final hasWrapper =
      decoded.containsKey('mcpServers') || decoded.containsKey('mcp_servers');
  if (hasWrapper) {
    final wrapper = decoded.containsKey('mcpServers')
        ? decoded['mcpServers']
        : decoded['mcp_servers'];
    if (wrapper is! Map) {
      throw const McpConfigParseException(
        kind: McpConfigParseErrorKind.wrapperNotObject,
      );
    }
    rawMap = wrapper;
  } else if (decoded['command'] is String || decoded['url'] is String) {
    throw const McpConfigParseException(
      kind: McpConfigParseErrorKind.unwrappedSingleServer,
    );
  } else {
    rawMap = decoded;
  }

  final out = <String, Map<String, Object?>>{};
  for (final entry in rawMap.entries) {
    final name = '${entry.key}';
    if (name.trim().isEmpty) {
      throw const McpConfigParseException(
        kind: McpConfigParseErrorKind.entryNameEmpty,
      );
    }
    final value = entry.value;
    if (value is! Map) {
      throw McpConfigParseException(
        kind: McpConfigParseErrorKind.entryNotObject,
        detail: name,
      );
    }
    final normalized = _copyJsonMap(value);
    if (normalized['type'] is String && !normalized.containsKey('transport')) {
      normalized['transport'] = normalized.remove('type');
    }
    out[name] = normalized;
  }
  return out;
}

Map<String, Object?> _copyJsonMap(Map<Object?, Object?> raw) {
  final out = <String, Object?>{};
  for (final entry in raw.entries) {
    out['${entry.key}'] = _copyJsonValue(entry.value);
  }
  return out;
}

Object? _copyJsonValue(Object? value) {
  if (value is Map) return _copyJsonMap(value);
  if (value is List) return [for (final item in value) _copyJsonValue(item)];
  return value;
}

final _mcpLegacyMaskRe = RegExp(r'^.{4}\.\.\..{4}$');
final _mcpMaskedHeaderSchemeRe = RegExp(
  r'^(?:Bearer|Basic|Token|Digest)\s+\*\*\*$',
  caseSensitive: false,
);
final _mcpSecretKeyRe = RegExp(
  r'(?:^|_|-)(?:api_?key|secret|token|password|passwd|authorization|auth_?token|access_?key|private_?key|credential|bearer|x-api-key)(?:$|_|-)',
  caseSensitive: false,
);

/// Returns dotted paths of any redacted credential sentinels inside [servers]
/// (`«redacted...`, `***`, `Bearer ***`, or `abcd...wxyz` masks in credential
/// fields). Mirrors `hermes_cli/web_routers/_common.py:169-180` and
/// `hermes_cli/config_credential_values.py:157-199`.
///
/// `${ENV_VAR}` references are never treated as redacted markers.
List<String> findRedactedMcpCredentialPaths(
  Map<String, Map<String, Object?>> servers,
) {
  final paths = <String>[];
  void walk(Object? node, String path, {required bool credentialContext}) {
    if (node is Map) {
      for (final entry in node.entries) {
        final key = '${entry.key}';
        final childPath = path.isEmpty ? key : '$path.$key';
        final nextContext =
            credentialContext ||
            key == 'env' ||
            key == 'headers' ||
            _mcpSecretKeyRe.hasMatch(key);
        walk(entry.value, childPath, credentialContext: nextContext);
      }
      return;
    }
    if (node is List) {
      for (var i = 0; i < node.length; i++) {
        walk(node[i], '$path[$i]', credentialContext: credentialContext);
      }
      return;
    }
    if (node is String) {
      final trimmed = node.trim();
      if (trimmed.isEmpty) return;
      if (trimmed.startsWith(r'${') && trimmed.endsWith('}')) return;
      if (trimmed.startsWith('«redacted')) {
        paths.add(path);
        return;
      }
      if (credentialContext &&
          (trimmed == '***' ||
              _mcpMaskedHeaderSchemeRe.hasMatch(trimmed) ||
              _mcpLegacyMaskRe.hasMatch(trimmed))) {
        paths.add(path);
      }
    }
  }

  for (final entry in servers.entries) {
    walk(entry.value, entry.key, credentialContext: false);
  }
  return paths;
}

/// One write-only environment key declared by a toolset provider
/// (`GET /api/tools/toolsets/{name}/config`, `hermes_cli/web_routers/tools.py:369-374`).
/// Only presence (`is_set`) is ever returned by the server.
class ToolsetEnvVar {
  const ToolsetEnvVar({
    required this.key,
    required this.prompt,
    required this.isSet,
    this.url,
  });

  final String key;
  final String prompt;
  final bool isSet;
  final String? url;
}

class ToolProviderRecord {
  const ToolProviderRecord({
    required this.name,
    required this.status,
    required this.active,
    this.setupKey,
    this.envVars = const [],
  });

  final String name;
  final String status;
  final bool active;
  final String? setupKey;
  final List<ToolsetEnvVar> envVars;
}

class ToolsetSetup {
  const ToolsetSetup({
    required this.name,
    required this.providers,
    this.activeProvider,
    this.label,
    this.description = '',
    this.enabled = true,
    this.configured = false,
    this.hasCategory = true,
  });

  final String name;
  final List<ToolProviderRecord> providers;
  final String? activeProvider;
  final String? label;
  final String description;
  final bool enabled;
  final bool configured;
  final bool hasCategory;

  String get displayName =>
      label != null && label!.trim().isNotEmpty ? label!.trim() : name;
}

/// Response from `PUT /api/tools/toolsets/{name}` (`hermes_cli/web_routers/tools.py:343-345`).
class ToolsetToggleResult {
  const ToolsetToggleResult({
    required this.name,
    required this.enabled,
    this.postSetupStarted,
  });

  final String name;
  final bool enabled;
  final String? postSetupStarted;
}

/// Response from `PUT /api/tools/toolsets/{name}/env` (`hermes_cli/web_routers/tools.py:628`).
class ToolsetEnvSaveResult {
  const ToolsetEnvSaveResult({
    required this.name,
    required this.saved,
    required this.skipped,
    required this.isSet,
  });

  final String name;
  final List<String> saved;
  final List<String> skipped;
  final Map<String, bool> isSet;
}

/// One model row from `GET /api/tools/toolsets/{name}/models`
/// (`hermes_cli/web_routers/tools.py:461-466`).
class ToolsetModelOption {
  const ToolsetModelOption({
    required this.id,
    required this.display,
    this.speed = '',
    this.strengths = '',
    this.price = '',
  });

  final String id;
  final String display;
  final String speed;
  final String strengths;
  final String price;
}

/// Model catalogue for a toolset backend (`GET /api/tools/toolsets/{name}/models`,
/// `hermes_cli/web_routers/tools.py:434-471`).
class ToolsetModelsCatalog {
  const ToolsetModelsCatalog({
    required this.name,
    required this.hasModels,
    required this.models,
    this.provider,
    this.plugin,
    this.current,
    this.defaultModel,
  });

  final String name;
  final bool hasModels;
  final String? provider;
  final String? plugin;
  final List<ToolsetModelOption> models;
  final String? current;
  final String? defaultModel;
}

class TerminalBackendRecord {
  const TerminalBackendRecord({
    required this.name,
    required this.label,
    required this.status,
    required this.active,
    required this.detail,
  });

  final String name;
  final String label;
  final String status;
  final bool active;
  final String detail;
}

class ConnectorAccount {
  const ConnectorAccount({
    required this.connectionId,
    required this.connector,
    required this.alias,
  });

  final String connectionId;
  final String connector;
  final String alias;
}

class ConnectorToolGrant {
  const ConnectorToolGrant({
    required this.revision,
    required this.tools,
    required this.disabled,
  });

  /// Member-layer revision. Null means this client must not write a grant.
  final String? revision;
  final List<String> tools;
  final List<String> disabled;
}

class VaultItem {
  const VaultItem({
    required this.id,
    required this.kind,
    required this.label,
    required this.origin,
    required this.backend,
    required this.removable,
  });

  final String id;
  final String kind;
  final String label;
  final String origin;
  final String backend;
  final bool removable;
}

class VaultSource {
  const VaultSource({
    required this.name,
    required this.label,
    required this.enabled,
    required this.installed,
    required this.needsUnlock,
    required this.unlocked,
  });

  final String name;
  final String label;
  final bool enabled;
  final bool installed;
  final bool needsUnlock;
  final bool unlocked;
}

class VaultInventory {
  const VaultInventory({required this.items, required this.sources});

  final List<VaultItem> items;
  final List<VaultSource> sources;
}

class VaultDraft {
  const VaultDraft.login({
    required this.label,
    required this.origin,
    required this.identifier,
    required this.password,
    this.otpSecret = '',
  }) : kind = 'login',
       cardNumber = '',
       cardName = '',
       expMonth = '',
       expYear = '',
       cvc = '',
       postal = '',
       line1 = '',
       line2 = '',
       city = '',
       state = '',
       country = '';

  const VaultDraft.address({
    required this.label,
    required this.origin,
    required this.line1,
    required this.city,
    required this.postal,
    required this.country,
    this.line2 = '',
    this.state = '',
  }) : kind = 'address',
       identifier = '',
       password = '',
       otpSecret = '',
       cardNumber = '',
       cardName = '',
       expMonth = '',
       expYear = '',
       cvc = '';

  const VaultDraft.payment({
    required this.label,
    required this.origin,
    required this.cardNumber,
    required this.cardName,
    required this.expMonth,
    required this.expYear,
    required this.cvc,
    required this.postal,
  }) : kind = 'payment',
       identifier = '',
       password = '',
       otpSecret = '',
       line1 = '',
       line2 = '',
       city = '',
       state = '',
       country = '';

  final String kind;
  final String label;
  final String origin;
  final String identifier;
  final String password;
  final String otpSecret;
  final String cardNumber;
  final String cardName;
  final String expMonth;
  final String expYear;
  final String cvc;
  final String postal;
  final String line1;
  final String line2;
  final String city;
  final String state;
  final String country;

  Map<String, String> secret() {
    if (label.trim().isEmpty) {
      throw const VaultFormException.reason(CapabilityFailure.enterALabel);
    }
    if (!validVaultOrigin(origin)) {
      throw const VaultFormException.reason(
        CapabilityFailure.enterAValidUrlLikeHttpsExampleCom,
      );
    }
    switch (kind) {
      case 'login':
        if (identifier.trim().isEmpty || password.isEmpty) {
          throw const VaultFormException.reason(
            CapabilityFailure.enterTheIdentifierAndPassword,
          );
        }
        return {
          'identifier_type': identifier.contains('@') ? 'email' : 'username',
          'identifier': identifier.trim(),
          'password': password,
          if (otpSecret.trim().isNotEmpty) 'otp_secret': otpSecret.trim(),
        };
      case 'payment':
        final number = cardNumber.replaceAll(RegExp(r'\s+'), '');
        final month = int.tryParse(expMonth.trim());
        if (!RegExp(r'^\d{12,19}$').hasMatch(number) ||
            cardName.trim().isEmpty ||
            month == null ||
            month < 1 ||
            month > 12 ||
            !RegExp(r'^\d{2,4}$').hasMatch(expYear.trim()) ||
            !RegExp(r'^\d{3,4}$').hasMatch(cvc)) {
          throw const VaultFormException.reason(
            CapabilityFailure.enterTheCardNameNumberExpiryAndSecurityCode,
          );
        }
        return {
          'card_number': number,
          'cardholder_name': cardName.trim(),
          'exp_month': expMonth.trim(),
          'exp_year': expYear.trim(),
          'cvc': cvc,
          'billing_postal_code': postal.trim(),
        };
      default:
        if (line1.trim().isEmpty ||
            city.trim().isEmpty ||
            postal.trim().isEmpty ||
            country.trim().isEmpty) {
          throw const VaultFormException.reason(
            CapabilityFailure.enterTheStreetCityPostalCodeAndCountry,
          );
        }
        return {
          'address_line1': line1.trim(),
          'city': city.trim(),
          'postal_code': postal.trim(),
          'country': country.trim(),
          if (line2.trim().isNotEmpty) 'address_line2': line2.trim(),
          if (state.trim().isNotEmpty) 'state': state.trim(),
        };
    }
  }
}

class AgentPolicy {
  const AgentPolicy({
    required this.approvalMode,
    required this.approvalTimeout,
    required this.confirmMcpReload,
    required this.allowlist,
    required this.checkpointsEnabled,
    required this.checkpointLimit,
    required this.browserPrivateUrls,
    required this.realBrowserProfile,
  });

  final String approvalMode;
  final int approvalTimeout;
  final bool confirmMcpReload;
  final List<String> allowlist;
  final bool checkpointsEnabled;
  final int checkpointLimit;
  final bool browserPrivateUrls;
  final bool realBrowserProfile;

  static const modes = ['manual', 'smart', 'off'];

  Map<String, Object?> toWrite() => {
    'approvals': {
      'mode': approvalMode,
      'timeout': approvalTimeout,
      'mcp_reload_confirm': confirmMcpReload,
    },
    'command_allowlist': allowlist,
    'checkpoints': {
      'enabled': checkpointsEnabled,
      'max_snapshots': checkpointLimit,
    },
    'browser': {
      'allow_private_urls': browserPrivateUrls,
      'use_real_profile': realBrowserProfile,
    },
  };
}

class SharedMetricsConsent {
  const SharedMetricsConsent({
    required this.enabled,
    required this.send,
    required this.decided,
    required this.reask,
  });

  final bool enabled;
  final bool send;
  final bool decided;
  final bool reask;
}

class CapabilityAdmin {
  CapabilityAdmin({
    required this._rest,
    this._rpc,
    this._guardedRest,
    this._guardedRpc,
    this._maySend,
    String? profile,
  }) : profile = _clean(profile);

  factory CapabilityAdmin.fromDashboard(
    DashboardClient dashboard, {
    CapabilityRpc? rpc,
    CapabilityGuardedRpc? guardedRpc,
    CapabilityMaySend? maySend,
    String? profile,
  }) {
    Future<CapabilityResponse> sendDashboard(
      String method,
      String path, {
      Map<String, String>? query,
      Object? body,
      Duration? timeout,
      CapabilityMaySend? maySend,
    }) async {
      final response = await dashboard.apiRequest(
        method,
        path,
        queryParameters: query,
        body: body,
        timeout: timeout ?? ApiClient.requestTimeout,
        maySend: maySend,
      );
      return CapabilityResponse(response.statusCode, response.body);
    }

    return CapabilityAdmin(
      profile: profile,
      rpc: rpc,
      guardedRpc: guardedRpc,
      maySend: maySend,
      guardedRest: sendDashboard,
      rest: (method, path, {query, body, timeout}) => sendDashboard(
        method,
        path,
        query: query,
        body: body,
        timeout: timeout,
        maySend: maySend,
      ),
    );
  }

  final CapabilityRest _rest;
  final CapabilityRpc? _rpc;
  final CapabilityGuardedRest? _guardedRest;
  final CapabilityGuardedRpc? _guardedRpc;
  final CapabilityMaySend? _maySend;
  final String? profile;

  static CapabilityMaySend? _combineMaySend(
    CapabilityMaySend? a,
    CapabilityMaySend? b,
  ) {
    if (a == null) return b;
    if (b == null) return a;
    return () => a() && b();
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Map<String, String> _query([Map<String, String>? extra]) {
    final query = {...?extra};
    final selected = profile;
    if (selected != null) query.putIfAbsent('profile', () => selected);
    return query;
  }

  static bool _looksLikeLostReply(Object error) {
    if (error is TimeoutException ||
        error is SocketException ||
        error is HttpException ||
        error is WebSocketException ||
        error is http.ClientException) {
      return true;
    }
    final lower = '$error'.toLowerCase();
    return lower.contains('timed out') ||
        lower.contains('timeout') ||
        lower.contains('socket') ||
        lower.contains('connection closed') ||
        lower.contains('connection reset') ||
        lower.contains('broken pipe');
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Duration? timeout,
    CapabilityMaySend? maySend,
    bool rawResponse = false,
  }) async {
    final gate = _combineMaySend(_maySend, maySend);
    if (gate != null && !gate()) {
      throw const CapabilityException.superseded();
    }
    final changesSkills =
        method != 'GET' &&
        (path == 'skills' || path.startsWith('skills/')) &&
        !path.endsWith('/scan') &&
        !path.endsWith('/preview');
    if (changesSkills) _capabilityCatalogueChanges.add('skills');
    final CapabilityResponse response;
    try {
      final guarded = _guardedRest;
      response = guarded != null
          ? await guarded(
              method,
              path,
              query: _query(query),
              body: body,
              timeout: timeout,
              maySend: gate,
            )
          : await _rest(
              method,
              path,
              query: _query(query),
              body: body,
              timeout: timeout,
            );
    } catch (error) {
      if (error is CapabilityException) rethrow;
      if (error is StateError && error.message == 'Request superseded') {
        throw const CapabilityException.superseded();
      }
      if (_looksLikeLostReply(error)) {
        throw CapabilityException(
          redactLogText('$error'),
          outcomeUnknown: true,
        );
      }
      rethrow;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CapabilityException(
        _refusal(response),
        statusCode: response.statusCode,
        outcomeUnknown:
            response.statusCode == 408 || response.statusCode == 504,
      );
    }
    if (changesSkills) _capabilityCatalogueChanges.add('skills:done');
    if (rawResponse) return response.body;
    final raw = response.body.trim();
    if (raw.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
  }

  String _refusal(CapabilityResponse response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final message =
            decoded['error'] ?? decoded['message'] ?? decoded['detail'];
        if (message is String && message.trim().isNotEmpty) {
          return redactLogText(message.trim());
        }
        if (message is List) {
          final parts = <String>[
            for (final item in message)
              if (item is Map && item['msg'] is String)
                '${item['msg']}'.trim()
              else if (item is String && item.trim().isNotEmpty)
                item.trim(),
          ].where((part) => part.isNotEmpty).toList();
          if (parts.isNotEmpty) {
            return redactLogText(parts.join('; '));
          }
        }
      }
    } on FormatException {
      // A non-JSON refusal still must not be copied through.
    }
    throw CapabilityException.reason(
      CapabilityFailure.theGatewayRefusedTheRequestStatus,
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> _call(
    String method,
    Map<String, dynamic> params, {
    Iterable<String> secrets = const [],
    CapabilityMaySend? maySend,
  }) async {
    final guarded = _guardedRpc;
    final rpc = _rpc;
    if (guarded == null && rpc == null) {
      throw CapabilityException.reason(
        CapabilityFailure.thisConnectionHasNoGatewaySocketSoMethodIsUnavailable,
        method: method,
      );
    }
    final gate = _combineMaySend(_maySend, maySend);
    if (gate != null && !gate()) {
      throw const CapabilityException.superseded();
    }
    final action = params['action'];
    final changesPlugins =
        method == 'plugins.manage' &&
        ({
              'toggle',
              'install',
              'install_desktop',
              'remove_desktop',
              'update',
              'remove',
              'update_all',
            }.contains(action) ||
            action == 'settings' && params['values'] != null);
    if (changesPlugins) _capabilityCatalogueChanges.add('plugins');
    final selected = profile;
    final payload = selected == null || params.containsKey('profile')
        ? params
        : {...params, 'profile': selected};
    try {
      final result = guarded != null
          ? await guarded(method, payload, maySend: gate)
          : await rpc!(method, payload);
      if (changesPlugins) _capabilityCatalogueChanges.add('plugins:done');
      return result;
    } on CapabilityException {
      rethrow;
    } on JsonRpcError catch (error) {
      throw CapabilityException(
        scrubSecrets(error.message, secrets),
        rpcCode: error.code,
        outcomeUnknown: _looksLikeLostReply(error.message),
      );
    } catch (error) {
      if (error is StateError && error.message == 'Request superseded') {
        throw const CapabilityException.superseded();
      }
      throw CapabilityException(
        scrubSecrets('$error', secrets),
        outcomeUnknown: _looksLikeLostReply(error),
      );
    }
  }

  static String _name(Object? value, CapabilityFailure fallback) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty ||
        text.contains('/') ||
        text.contains('\\') ||
        text.contains('..')) {
      throw CapabilityException.reason(fallback);
    }
    return text;
  }

  Future<List<SkillRecord>> skills() async {
    final decoded = await _send('GET', 'skills');
    return _rows(decoded, const ['skills']).map(_skill).toList();
  }

  SkillRecord _skill(Map row) => SkillRecord(
    name: '${row['name'] ?? ''}',
    description: '${row['description'] ?? ''}',
    enabled: row['enabled'] != false,
    locked: row['locked'] == true,
    provenance: '${row['provenance'] ?? ''}',
  );

  Future<String> skillContent(String name) async {
    final skill = _name(name, CapabilityFailure.chooseASkill);
    final decoded = await _send(
      'GET',
      'skills/content',
      query: {'name': skill},
    );
    final content = decoded is Map ? decoded['content'] : null;
    if (content is! String) {
      throw const CapabilityException.reason(
        CapabilityFailure.theSkillTextWasNotReturned,
      );
    }
    return content;
  }

  Future<void> setSkillEnabled(
    String name,
    bool enabled, {
    CapabilityMaySend? maySend,
  }) async {
    await _send(
      'PUT',
      'skills/toggle',
      body: {
        'name': _name(name, CapabilityFailure.chooseASkill),
        'enabled': enabled,
      },
      maySend: maySend,
    );
  }

  Future<void> setSkillLocked(String name, bool locked) async {
    await _send(
      'PUT',
      'skills/lock',
      body: {
        'name': _name(name, CapabilityFailure.chooseASkill),
        'locked': locked,
      },
    );
  }

  /// Creates a new local skill via `POST /api/skills`
  /// (`hermes_cli/web_routers/skills.py:480-492`, request model `SkillCreate`
  /// in `hermes_cli/web_models.py:559-563`).
  ///
  /// Enforces the backend's name, category, description and size rules on the
  /// device before sending (`tools/skill_manager_tool.py:106-192`).
  Future<SkillCreateResult> createSkill({
    required String name,
    required String description,
    required String body,
    String? category,
  }) async {
    final nameErr = validateSkillName(name);
    if (nameErr != null) throw CapabilityException.reason(nameErr);
    final categoryErr = validateSkillCategory(category);
    if (categoryErr != null) throw CapabilityException.reason(categoryErr);
    final descErr = validateSkillDescription(description);
    if (descErr != null) throw CapabilityException.reason(descErr);

    final cleanName = name.trim();
    final cleanCategory = _clean(category);
    final content = buildSkillMarkdown(
      name: cleanName,
      description: description,
      body: body,
    );
    final bodyErr = validateSkillBody(body, builtContent: content);
    if (bodyErr != null) throw CapabilityException.reason(bodyErr);

    final decoded = await _send(
      'POST',
      'skills',
      body: {'name': cleanName, 'content': content, 'category': ?cleanCategory},
    );
    if (decoded is Map && decoded['success'] == false) {
      final err = decoded['error'] ?? decoded['detail'];
      if (err is String && err.trim().isNotEmpty) {
        throw CapabilityException(redactLogText(err.trim()));
      }
      throw const CapabilityException.reason(
        CapabilityFailure.theSkillWasNotCreated,
      );
    }
    final map = decoded is Map ? decoded : const {};
    return SkillCreateResult(
      name: cleanName,
      path: _clean(map['path']?.toString()) ?? cleanName,
      message: '${map['message'] ?? ''}',
      category: _clean(map['category']?.toString()) ?? cleanCategory,
    );
  }

  Future<String> learningContent(String name) async {
    final skill = _name(name, CapabilityFailure.chooseASkill);
    final decoded = await _send('GET', 'learning/node', query: {'id': skill});
    if (decoded is! Map ||
        decoded['ok'] == false ||
        decoded['content'] is! String) {
      throw const CapabilityException.reason(
        CapabilityFailure.theSkillTextWasNotReturned,
      );
    }
    return decoded['content'] as String;
  }

  Future<void> saveLearningContent(String name, String content) async {
    final decoded = await _send(
      'PUT',
      'learning/node',
      body: {
        'id': _name(name, CapabilityFailure.chooseASkill),
        'content': content,
      },
    );
    _requireOk(decoded, CapabilityFailure.theSkillWasNotSaved);
  }

  Future<void> archiveSkill(String name, {CapabilityMaySend? maySend}) async {
    final decoded = await _send(
      'DELETE',
      'learning/node',
      body: {'id': _name(name, CapabilityFailure.chooseASkill)},
      maySend: maySend,
    );
    _requireOk(decoded, CapabilityFailure.theSkillWasNotArchived);
  }

  Future<SkillScan> scanHubSkill(
    String identifier, {
    CapabilityMaySend? maySend,
  }) async {
    final id = _identifier(identifier);
    final decoded = await _send(
      'GET',
      'skills/hub/scan',
      query: {'identifier': id},
      timeout: const Duration(seconds: 45),
      maySend: maySend,
    );
    return _scan(decoded);
  }

  /// Installs a hub skill via `POST /api/skills/hub/install`
  /// (`SkillInstallRequest` declares only `identifier` and `profile`, and
  /// `web_routers/skills.py:99-106` spawns `skills install <id> --yes` without
  /// `--force`). Both `policy=block` and `policy=ask` (`caution`) refuse
  /// remote install without dispatching `POST /api/skills/hub/install`.
  Future<HubInstallResult> installHubSkill(
    String identifier, {
    bool force = false,
    CapabilityMaySend? maySend,
    Future<void> Function()? beforeMutation,
  }) async {
    final id = _identifier(identifier);
    final scan = await scanHubSkill(id, maySend: maySend);
    if (scan.blocked || scan.caution) {
      return HubInstallResult(installed: false, scan: scan);
    }
    if (force) {
      // No supported remote caution-override contract exists on the gateway.
      return HubInstallResult(installed: false, scan: scan);
    }
    final gate = _combineMaySend(_maySend, maySend);
    if (gate != null && !gate()) {
      throw const CapabilityException.superseded();
    }
    if (beforeMutation != null) {
      await beforeMutation();
    }
    final decoded = await _send(
      'POST',
      'skills/hub/install',
      body: {'identifier': id},
      timeout: const Duration(seconds: 45),
      maySend: maySend,
    );
    _requireOk(decoded, CapabilityFailure.theSkillWasNotInstalled);
    final action = decoded is Map
        ? (decoded['name'] ?? decoded['action'])?.toString()
        : null;
    final rawPid = decoded is Map ? decoded['pid'] : null;
    final pid = rawPid is num ? rawPid.toInt() : null;
    return HubInstallResult(
      installed: _installConfirmed(decoded),
      scan: scan,
      action: action,
      pid: pid,
    );
  }

  /// Polls `GET /api/actions/{name}/status`
  /// (`hermes_cli/web_routers/actions.py:603-662`).
  Future<ActionStatusRecord> actionStatus(
    String name, {
    int lines = 200,
    CapabilityMaySend? maySend,
  }) async {
    final actionName = name.trim();
    if (actionName.isEmpty ||
        actionName.contains('/') ||
        actionName.contains('\\') ||
        actionName.contains('..')) {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    final decoded = await _send(
      'GET',
      'actions/${Uri.encodeComponent(actionName)}/status',
      query: {'lines': '${lines.clamp(1, 2000)}'},
      timeout: const Duration(seconds: 30),
      maySend: maySend,
    );
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    final rawExit = decoded['exit_code'];
    final rawPid = decoded['pid'];
    return ActionStatusRecord(
      name: _clean(decoded['name']?.toString()) ?? actionName,
      running: decoded['running'] == true,
      exitCode: rawExit is num ? rawExit.toInt() : null,
      pid: rawPid is num ? rawPid.toInt() : null,
      lines: _stringList(decoded['lines']),
    );
  }

  /// A spawned action (`ok`, `pid`, `name`) has not installed the skill.
  bool _installConfirmed(Object? decoded) {
    if (decoded is! Map || decoded['ok'] == false) return false;
    if (decoded['installed'] == true) return true;
    final status = '${decoded['status'] ?? ''}'.toLowerCase();
    return status == 'installed' ||
        status == 'succeeded' ||
        status == 'success';
  }

  Future<void> updateHubSkills({CapabilityMaySend? maySend}) async {
    final decoded = await _send(
      'POST',
      'skills/hub/update',
      body: const {},
      timeout: const Duration(seconds: 120),
      maySend: maySend,
    );
    _requireOk(decoded, CapabilityFailure.skillUpdatesDidNotStart);
  }

  Future<void> uninstallHubSkill(
    String name, {
    CapabilityMaySend? maySend,
  }) async {
    final decoded = await _send(
      'POST',
      'skills/hub/uninstall',
      body: {'name': _name(name, CapabilityFailure.chooseASkill)},
      maySend: maySend,
    );
    _requireOk(decoded, CapabilityFailure.theSkillWasNotRemoved);
  }

  /// Lists the built-in official optional-skills catalogue
  /// (`GET /api/skills/hub/official`, `hermes_cli/web_routers/skills.py:147-168`).
  Future<List<SkillHubEntry>> officialHubSkills() async {
    final decoded = await _send('GET', 'skills/hub/official');
    return _rows(decoded, const ['skills']).map(_hubEntry).toList();
  }

  /// Lists configured hub sources, featured skills and installed identifiers
  /// (`GET /api/skills/hub/sources`, `hermes_cli/web_routers/skills.py:171-206`).
  Future<SkillHubSourcesCatalog> skillHubSources() async {
    final decoded = await _send(
      'GET',
      'skills/hub/sources',
      timeout: const Duration(seconds: 45),
    );
    final map = decoded is Map ? decoded : const {};
    final installed = _installedIdSet(map['installed']);
    final sources = <SkillHubSource>[
      for (final row
          in map['sources'] is List ? map['sources'] as List : const [])
        if (row is Map && _clean(row['id']?.toString()) != null)
          SkillHubSource(
            id: _clean(row['id']?.toString())!,
            label:
                _clean(row['label']?.toString()) ??
                _clean(row['id']?.toString())!,
            available: row['available'] is bool
                ? row['available'] as bool
                : null,
            rateLimited: row['rate_limited'] == true,
            searchable: row['searchable'] != false,
          ),
    ];
    final featured = <SkillHubEntry>[
      for (final row
          in map['featured'] is List ? map['featured'] as List : const [])
        if (row is Map) _hubEntry(row, installedIds: installed),
    ];
    return SkillHubSourcesCatalog(
      sources: sources,
      indexAvailable: map['index_available'] == true,
      featured: featured,
      installedIdentifiers: installed,
    );
  }

  /// Searches configured hub sources (`GET /api/skills/hub/search`,
  /// `hermes_cli/web_routers/skills.py:209-239`).
  Future<SkillHubSearchResults> searchSkillsHub(
    String query, {
    String source = 'all',
    int limit = 20,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const SkillHubSearchResults(
        results: [],
        sourceCounts: {},
        timedOut: [],
        installedIdentifiers: {},
      );
    }
    final capped = limit.clamp(1, 50);
    final sourceFilter = source.trim().isEmpty ? 'all' : source.trim();
    final decoded = await _send(
      'GET',
      'skills/hub/search',
      query: {'q': trimmed, 'source': sourceFilter, 'limit': '$capped'},
      timeout: const Duration(seconds: 45),
    );
    final map = decoded is Map ? decoded : const {};
    final installed = _installedIdSet(map['installed']);
    final rawCounts = map['source_counts'] is Map
        ? map['source_counts'] as Map
        : const {};
    return SkillHubSearchResults(
      results: [
        for (final row
            in map['results'] is List ? map['results'] as List : const [])
          if (row is Map) _hubEntry(row, installedIds: installed),
      ],
      sourceCounts: {
        for (final entry in rawCounts.entries)
          if (entry.value is num) '${entry.key}': (entry.value as num).toInt(),
      },
      timedOut: [
        for (final item
            in map['timed_out'] is List ? map['timed_out'] as List : const [])
          if ('$item'.trim().isNotEmpty) '$item'.trim(),
      ],
      installedIdentifiers: installed,
    );
  }

  /// Fetches a skill's untrusted `SKILL.md` and file manifest without
  /// installing (`GET /api/skills/hub/preview`,
  /// `hermes_cli/web_routers/skills.py:251-286`).
  Future<SkillHubPreview> previewHubSkill(String identifier) async {
    final id = _identifier(identifier);
    final decoded = await _send(
      'GET',
      'skills/hub/preview',
      query: {'identifier': id},
      timeout: const Duration(seconds: 45),
    );
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.theSkillPreviewWasNotReturned,
      );
    }
    return SkillHubPreview(
      name: _clean(decoded['name']?.toString()) ?? id,
      description: '${decoded['description'] ?? ''}',
      source: '${decoded['source'] ?? ''}',
      identifier: _clean(decoded['identifier']?.toString()) ?? id,
      trustLevel: _clean(decoded['trust_level']?.toString()) ?? 'community',
      repo: _clean(decoded['repo']?.toString()),
      tags: _stringList(decoded['tags']),
      skillMd: decoded['skill_md'] is String
          ? decoded['skill_md'] as String
          : '',
      files: _stringList(decoded['files']),
    );
  }

  /// Checks configured hub sources for available updates
  /// (`GET /api/skills/hub/updates`, `hermes_cli/web_routers/skills.py:141-144`).
  Future<List<SkillHubUpdate>> skillHubUpdates({
    CapabilityMaySend? maySend,
  }) async {
    final decoded = await _send(
      'GET',
      'skills/hub/updates',
      // This read checks every installed upstream source. A real authenticated
      // check took 116.6s locally, leaving no mobile margin under the old 120s.
      timeout: const Duration(minutes: 5),
      maySend: maySend,
    );
    return _updateCheckRows(decoded, 'updates').map((row) {
      for (final key in ['identifier', 'source']) {
        if (row[key] != null && row[key] is! String) {
          throw const CapabilityException.reason(
            CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
          );
        }
      }
      return SkillHubUpdate(
        name: '${row['name'] ?? ''}',
        identifier: '${row['identifier'] ?? ''}',
        source: '${row['source'] ?? ''}',
      );
    }).toList();
  }

  SkillHubEntry _hubEntry(Map row, {Set<String> installedIds = const {}}) {
    final identifier = '${row['identifier'] ?? ''}'.trim();
    return SkillHubEntry(
      name: '${row['name'] ?? ''}',
      description: '${row['description'] ?? ''}',
      source: '${row['source'] ?? ''}',
      identifier: identifier,
      trustLevel: _clean(row['trust_level']?.toString()) ?? 'community',
      repo: _clean(row['repo']?.toString()),
      tags: _stringList(row['tags']),
      category: _clean(row['category']?.toString()),
      installed:
          row['installed'] == true ||
          (identifier.isNotEmpty && installedIds.contains(identifier)),
    );
  }

  Set<String> _installedIdSet(Object? raw) {
    if (raw is Map) {
      return {
        for (final key in raw.keys)
          if ('$key'.trim().isNotEmpty) '$key'.trim(),
      };
    }
    if (raw is List) {
      return {
        for (final item in raw)
          if ('$item'.trim().isNotEmpty) '$item'.trim(),
      };
    }
    return const {};
  }

  List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if ('$item'.trim().isNotEmpty) '$item'.trim(),
    ];
  }

  SkillScan _scan(Object? decoded) {
    final map = decoded is Map ? decoded : const {};
    final verdict = '${map['verdict'] ?? ''}'.toLowerCase();
    final policy = '${map['policy'] ?? ''}'.toLowerCase();
    final findings = <String>[
      for (final row
          in map['findings'] is List ? map['findings'] as List : const [])
        row is Map
            ? '${row['description'] ?? row['message'] ?? row['summary'] ?? row['pattern_id'] ?? row}'
            : '$row',
    ];
    final reason = '${map['policy_reason'] ?? ''}'.trim();
    if (reason.isNotEmpty && !findings.contains(reason)) {
      findings.insert(0, reason);
    }
    // Stock hub scans decide with policy: allow, ask, or block. Verdict is
    // safe, caution, or dangerous and is shown, not used as the gate.
    // Anything other than allow or ask fails closed and is never installed.
    final blocked = policy != 'allow' && policy != 'ask';
    final caution = policy == 'ask';
    return SkillScan(
      verdict: verdict.isEmpty ? (blocked ? 'blocked' : 'clean') : verdict,
      findings: findings,
      blocked: blocked,
      caution: caution,
    );
  }

  String _identifier(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.contains('\n') || trimmed.contains('\r')) {
      throw const CapabilityException.reason(
        CapabilityFailure.enterASkillOrPluginIdentifier,
      );
    }
    return trimmed;
  }

  void _requireOk(Object? decoded, CapabilityFailure fallback) {
    if (decoded is Map && decoded['ok'] == false) {
      final message = decoded['message'] ?? decoded['error'];
      if (message is String && message.trim().isNotEmpty) {
        throw CapabilityException(redactLogText(message.trim()));
      }
      throw CapabilityException.reason(fallback);
    }
  }

  Future<List<PluginRecord>> plugins() async {
    final decoded = await _call('plugins.manage', {'action': 'list'});
    return _rows(decoded, const ['plugins']).map(_pluginRecord).toList();
  }

  PluginRecord _pluginRecord(Map row) {
    final serversRaw = row['servers'];
    final servers = <PluginServerSummary>[
      if (serversRaw is List)
        for (final s in serversRaw)
          if (s is Map && '${s['name'] ?? ''}'.trim().isNotEmpty)
            PluginServerSummary(
              name: '${s['name']}'.trim(),
              state: '${s['state'] ?? 'unknown'}'.trim(),
              sentence: '${s['sentence'] ?? ''}'.trim(),
            ),
    ];
    final schemaRaw = row['settings_schema'];
    final missingRequired = <String>[];
    var hasSchema = false;
    if (schemaRaw is List && schemaRaw.isNotEmpty) {
      hasSchema = true;
      for (final item in schemaRaw) {
        if (item is Map && item['required'] == true) {
          final key = '${item['label'] ?? item['key'] ?? ''}'.trim();
          final type = '${item['type'] ?? ''}'.trim();
          final missing = type == 'secret'
              ? item['has_value'] != true
              : item['value'] == null || '${item['value']}'.trim().isEmpty;
          if (missing && key.isNotEmpty) missingRequired.add(key);
        }
      }
    }
    return PluginRecord(
      name: '${row['name'] ?? ''}',
      key: '${row['key'] ?? ''}',
      description: '${row['description'] ?? ''}',
      status: '${row['status'] ?? ''}',
      hasDesktopHalf: row['has_desktop_half'] == true,
      version: '${row['version'] ?? ''}',
      source: '${row['source'] ?? ''}',
      portable: row['portable'] == true,
      catalogName: _clean(row['catalog_name']?.toString()),
      catalogTier: _clean(row['catalog_tier']?.toString()),
      installedSha: _clean(row['installed_sha']?.toString()),
      catalogSha: _clean(row['catalog_sha']?.toString()),
      catalogVersion: _clean(row['catalog_version']?.toString()),
      updateAvailable: row['update_available'] == true,
      updateTarget: _clean(row['update_target']?.toString()),
      pinnedSha: _clean(row['pinned_sha']?.toString()),
      tools: _stringList(row['tools']),
      hasSettingsSchema: hasSchema,
      missingRequiredSettings: missingRequired,
      servers: servers,
    );
  }

  /// Fetches the gateway's curated plugin catalogue merged with installed state
  /// (`GET /api/dashboard/plugins/catalog`,
  /// `hermes_cli/web_routers/dashboard_ui.py:161-183`).
  Future<PluginCatalogFeed> dashboardPluginCatalog({
    CapabilityMaySend? maySend,
  }) async {
    final raw = await _send(
      'GET',
      'dashboard/plugins/catalog',
      timeout: const Duration(seconds: 30),
      maySend: maySend,
      rawResponse: true,
    );
    // Send only response bytes, never this admin's gateway/client closures.
    final body = raw as String;
    return body.length < 32768
        ? _parseGatewayPluginCatalog(body)
        : compute(_parseGatewayPluginCatalog, body);
  }

  static PluginCatalogFeed _parseGatewayPluginCatalog(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    final entries = <PluginCatalogEntry>[
      for (final row in _rows(decoded['entries'], const []))
        if (_clean(row['name']?.toString()) != null)
          _pluginCatalogEntry(row, camelCase: false),
    ];
    final removed = <RemovedPluginEntry>[
      for (final row in _rows(decoded['removed'], const []))
        if (_clean(row['name']?.toString()) != null)
          RemovedPluginEntry(
            name: _clean(row['name']?.toString())!,
            repo: '${row['repo'] ?? ''}',
            reason: '${row['reason'] ?? ''}',
            date: '${row['date'] ?? ''}',
          ),
    ];
    return PluginCatalogFeed(
      entries: entries,
      removed: removed,
      generatedAt: _clean(decoded['generated_at']?.toString()),
      fromGateway: true,
    );
  }

  /// Parses Desktop's canonical public plugin feed JSON
  /// (`https://nousresearch.github.io/hermes-agent/docs/api/plugins.json`,
  /// `website/scripts/extract-plugins.py:257-282`).
  static PluginCatalogFeed parsePublicPluginsJson(Object? decoded) {
    if (decoded is! List) {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    final entries = <PluginCatalogEntry>[
      for (final row in decoded)
        if (row is Map && _clean(row['name']?.toString()) != null)
          _pluginCatalogEntry(row, camelCase: true),
    ];
    return PluginCatalogFeed(entries: entries, fromGateway: false);
  }

  static PluginCatalogEntry _pluginCatalogEntry(
    Map row, {
    required bool camelCase,
  }) {
    final caps = row['capabilities'] is Map
        ? row['capabilities'] as Map
        : const {};
    List<String> strList(Object? raw) => [
      if (raw is List)
        for (final item in raw)
          if ('$item'.trim().isNotEmpty) '$item'.trim(),
    ];
    final rawImage = row['image'] is String
        ? (row['image'] as String).trim()
        : '';
    final mediaCandidates = <String>[
      ...strList(row['screenshots']),
      ...strList(row['videos']),
      if (row['video'] is String) row['video'] as String,
      if (row['demo_video'] is String) row['demo_video'] as String,
      if (row['demoVideo'] is String) row['demoVideo'] as String,
    ];
    if (isStreamableVideoUrl(rawImage)) {
      mediaCandidates.add(rawImage);
    }
    final partitioned = partitionMediaUrls(mediaCandidates);
    final imageUrl = isSafeRasterImageUrl(rawImage) ? rawImage : null;
    final title = _clean(row['title']?.toString()) ?? '';
    final name = _clean(row['name']?.toString()) ?? '';
    return PluginCatalogEntry(
      topicCategories: Set.unmodifiable(
        discover_categories.classifyDiscoverCategories(
          rawCategories: [_clean(row['category']?.toString()) ?? 'general'],
          tags: strList(row['tags']),
          title: title.isEmpty ? name : title,
          description: '${row['description'] ?? ''}',
          tools: strList(caps[camelCase ? 'providesTools' : 'provides_tools']),
          directory: discover.DiscoverDirectory.hermesCatalogue,
        ),
      ),
      name: name,
      title: _clean(row['title']?.toString()) ?? '',
      description: '${row['description'] ?? ''}',
      repo: '${row['repo'] ?? ''}',
      sha: '${row['sha'] ?? ''}'.toLowerCase(),
      subdir: '${row['subdir'] ?? ''}',
      tier: _clean(row['tier']?.toString()) ?? 'community',
      category: _clean(row['category']?.toString()) ?? 'general',
      maintainer: '${row['maintainer'] ?? ''}',
      version: '${row['version'] ?? ''}',
      requiresHermes:
          '${row[camelCase ? 'requiresHermes' : 'requires_hermes'] ?? ''}',
      docsUrl: '${row[camelCase ? 'docsUrl' : 'docs_url'] ?? ''}',
      platforms: strList(row['platforms']),
      providesTools: strList(
        caps[camelCase ? 'providesTools' : 'provides_tools'],
      ),
      providesHooks: strList(
        caps[camelCase ? 'providesHooks' : 'provides_hooks'],
      ),
      providesMiddleware: strList(
        caps[camelCase ? 'providesMiddleware' : 'provides_middleware'],
      ),
      requiresEnv: strList(caps[camelCase ? 'requiresEnv' : 'requires_env']),
      knownIssues: strList(row[camelCase ? 'knownIssues' : 'known_issues']),
      installed: row['installed'] == true,
      installedSha: _clean(row['installed_sha']?.toString()),
      updateAvailable: row['update_available'] == true,
      runtimeStatus: _clean(row['runtime_status']?.toString()),
      imageUrl: imageUrl,
      screenshots: partitioned.screenshots,
      videoUrls: partitioned.videos,
      tags: strList(row['tags']),
    );
  }

  /// Looks up one curated plugin-catalog entry by name via
  /// `plugins.catalog.lookup` (`tui_gateway/methods_plugin_catalog.py:21-41`).
  Future<PluginCatalogLookupResult> lookupCatalogPlugin(
    String name, {
    CapabilityMaySend? maySend,
  }) async {
    final trimmed = _name(name, CapabilityFailure.chooseAPlugin);
    final decoded = await _call('plugins.catalog.lookup', {
      'name': trimmed,
    }, maySend: maySend);
    final status = _clean(decoded['status']?.toString()) ?? 'unavailable';
    final rawEntry = decoded['entry'];
    final entry =
        rawEntry is Map && _clean(rawEntry['name']?.toString()) != null
        ? _pluginCatalogEntry(rawEntry, camelCase: false)
        : null;
    return PluginCatalogLookupResult(status: status, entry: entry);
  }

  /// Read-only pre-install inspection of a plugin source or catalog entry
  /// (`plugins.manage inspect`, `tui_gateway/methods_tools.py:1744-1752`).
  Future<PluginInspection> inspectPlugin(
    String identifier, {
    String? catalogName,
    CapabilityMaySend? maySend,
  }) async {
    final trimmedId = identifier.trim();
    final trimmedCatalog = _clean(catalogName);
    if (trimmedId.isEmpty && trimmedCatalog == null) {
      throw const CapabilityException.reason(
        CapabilityFailure.enterASkillOrPluginIdentifier,
      );
    }
    try {
      final decoded = await _call('plugins.manage', {
        'action': 'inspect',
        'identifier': trimmedId,
        'catalog_name': ?trimmedCatalog,
      }, maySend: maySend);
      final ok = decoded['ok'] == true;
      final rawSha = _clean(decoded['sha']?.toString());
      return PluginInspection(
        ok: ok,
        agent: ok && decoded['agent'] == true,
        desktop: ok && decoded['desktop'] == true,
        agentName: _clean(decoded['agent_name']?.toString()),
        desktopName: _clean(decoded['desktop_name']?.toString()),
        sha: rawSha != null && isFullCommitSha(rawSha)
            ? rawSha.toLowerCase()
            : null,
        warnings: _stringList(decoded['warnings']),
        insecure: decoded['insecure'] == true,
        error: ok ? null : _clean(decoded['error']?.toString()),
      );
    } on CapabilityException catch (error) {
      if (error.pluginActionUnsupported) {
        return PluginInspection(
          ok: false,
          unsupported: true,
          error: error.message,
        );
      }
      rethrow;
    }
  }

  _ParsedPluginActivation _parsePluginActivation(Object? rawActivation) {
    final activation = rawActivation is Map ? rawActivation : null;
    final liveNow = activation?['live_now'] is Map
        ? activation!['live_now'] as Map
        : null;
    final deferredRaw = activation?['deferred'] is Map
        ? activation!['deferred'] as Map
        : const {};
    return _ParsedPluginActivation(
      missingDependencies: _stringList(activation?['missing_dependencies']),
      missingIn: _stringList(activation?['missing_in']),
      loadError: _clean(activation?['load_error']?.toString()),
      liveSkills: [
        if (liveNow?['skills'] is List)
          for (final s in liveNow!['skills'] as List)
            if (s is Map && _clean(s['name']?.toString()) != null)
              _clean(s['name']?.toString())!,
      ],
      liveMcpServers: [
        if (liveNow?['mcp_servers'] is List)
          for (final s in liveNow!['mcp_servers'] as List)
            if (s is Map && _clean(s['name']?.toString()) != null)
              _clean(s['name']?.toString())!,
      ],
      deferredKinds: [
        for (final entry in deferredRaw.entries)
          if (entry.value is List && (entry.value as List).isNotEmpty)
            '${entry.key}',
      ],
    );
  }

  /// Detailed `plugins.manage install` preserving profile, 40-char commit `ref`,
  /// `inspected_sha`, activation details, `missing_env`, and restart status.
  ///
  /// When [identifier] is non-empty, `catalog_name` is intentionally omitted so
  /// the gateway cannot overwrite the confirmed `repo#subdir` server-side
  /// (`hermes_cli/plugins_cmd_install.py:947-952`).
  Future<PluginInstallOutcome> installPluginDetailed({
    String identifier = '',
    String? catalogName,
    String? ref,
    String? inspectedSha,
    bool force = false,
    bool enable = true,
    CapabilityMaySend? maySend,
  }) async {
    final trimmedCatalog = _clean(catalogName);
    final trimmedId = identifier.trim();
    if (trimmedCatalog == null && trimmedId.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.enterASkillOrPluginIdentifier,
      );
    }
    final cleanRef = _clean(ref);
    if (cleanRef != null && !isFullCommitSha(cleanRef)) {
      throw const CapabilityException.reason(
        CapabilityFailure.pluginRefMustBeFullSha,
      );
    }
    final cleanInspected = _clean(inspectedSha);
    if (cleanInspected != null && !isFullCommitSha(cleanInspected)) {
      throw const CapabilityException.reason(
        CapabilityFailure.pluginRefMustBeFullSha,
      );
    }
    final effectiveCatalog = trimmedId.isNotEmpty ? null : trimmedCatalog;
    final decoded = await _call('plugins.manage', {
      'action': 'install',
      'identifier': trimmedId,
      'catalog_name': ?effectiveCatalog,
      if (cleanRef != null) 'ref': cleanRef.toLowerCase(),
      if (cleanRef == null && cleanInspected != null)
        'inspected_sha': cleanInspected.toLowerCase(),
      'force': force,
      'enable': enable,
    }, maySend: maySend);
    final parsedActivation = _parsePluginActivation(decoded['activation']);
    final lines = <String>[
      for (final line
          in decoded['delta_lines'] is List
              ? decoded['delta_lines'] as List
              : const [])
        '$line',
      for (final finding
          in decoded['scan_findings'] is List
              ? decoded['scan_findings'] as List
              : const [])
        finding is Map
            ? '${finding['description'] ?? finding['pattern_id'] ?? finding}'
            : '$finding',
    ];
    final consentRequired = decoded['consent_required'] == true;
    final scanBlocked = decoded['scan_blocked'] == true;
    final ok = decoded['ok'] != false && !consentRequired && !scanBlocked;
    final message = _clean(decoded['error']?.toString());
    final lowerMsg = (message ?? '').toLowerCase();
    return PluginInstallOutcome(
      ok: ok,
      pluginName: _clean(
        (decoded['plugin_name'] ?? decoded['name'])?.toString(),
      ),
      enabled: decoded['enabled'] is bool ? decoded['enabled'] as bool : null,
      keptDisabled: decoded['kept_disabled'] == true,
      restartRequired: decoded['restart_required'] == true,
      gatewayReloaded: decoded['gateway_reloaded'] == true,
      missingEnv: _stringList(decoded['missing_env']),
      warnings: _stringList(decoded['warnings']),
      knownIssues: _stringList(decoded['known_issues']),
      pythonDependencies: _stringList(decoded['python_dependencies']),
      missingDependencies: parsedActivation.missingDependencies,
      loadError: parsedActivation.loadError,
      liveSkills: parsedActivation.liveSkills,
      liveMcpServers: parsedActivation.liveMcpServers,
      deferredKinds: parsedActivation.deferredKinds,
      consentRequired: consentRequired,
      scanBlocked: scanBlocked,
      sourceMoved: lowerMsg.contains('moved'),
      exists: lowerMsg.contains('already exists'),
      lines: lines,
      message: message,
    );
  }

  /// Toggles an installed plugin by its canonical [key] and returns whether a
  /// gateway restart is required.
  Future<PluginToggleOutcome> togglePluginDetailed(
    String key,
    bool enable, {
    CapabilityMaySend? maySend,
  }) async {
    final pluginKey = key.trim();
    if (pluginKey.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.thisGatewayDidNotGiveThePluginAStableKey,
      );
    }
    final decoded = await _call('plugins.manage', {
      'action': 'toggle',
      'key': pluginKey,
      'enable': enable,
    }, maySend: maySend);
    _requireOk(decoded, CapabilityFailure.thePluginWasNotChanged);
    final parsedActivation = _parsePluginActivation(decoded['activation']);
    return PluginToggleOutcome(
      ok: decoded['ok'] != false,
      unchanged: decoded['unchanged'] == true,
      restartRequired: decoded['restart_required'] == true,
      gatewayReloaded: decoded['gateway_reloaded'] == true,
      name: _clean(decoded['name']?.toString()),
      missingDependencies: parsedActivation.missingDependencies,
    );
  }

  /// Read-only update check for installed plugins (`plugins.manage check`,
  /// `tui_gateway/methods_tools.py:1875-1880`).
  Future<List<PluginUpdateCheckRow>> checkPluginUpdates({
    CapabilityMaySend? maySend,
  }) async {
    final decoded = await _call('plugins.manage', {
      'action': 'check',
    }, maySend: maySend);
    // Desktop also accepts refreshed inventory from older check adapters.
    // Prefer explicit fresh check rows; absent availability stays unknown.
    final rows = _updateCheckRows(
      decoded,
      decoded.containsKey('check_results') ? 'check_results' : 'plugins',
    );
    for (final row in rows) {
      if (row['update_available'] != null && row['update_available'] is! bool) {
        throw const CapabilityException.reason(
          CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
        );
      }
    }
    return [
      for (final row in rows)
        PluginUpdateCheckRow(
          name: '${row['name'] ?? ''}',
          klass: '${row['class'] ?? ''}',
          current: _clean(row['current']?.toString()),
          latest: _clean(row['latest']?.toString()),
          updateAvailable: row['update_available'] is bool
              ? row['update_available'] as bool
              : null,
          needsFixing: _clean(row['needs_fixing']?.toString()),
          minHermes: _clean(row['min_hermes']?.toString()),
          reason: '${row['reason'] ?? ''}',
        ),
    ];
  }

  Future<PluginMutation> installPlugin(
    String identifier, {
    bool force = false,
    bool acceptCapabilities = false,
  }) {
    return _pluginAction({
      'action': 'install',
      'identifier': _identifier(identifier),
      'force': force,
      'enable': true,
      if (acceptCapabilities) 'accept_capabilities': true,
    });
  }

  /// Installs a curated catalog plugin by its catalog name: the backend
  /// resolves the repository and pinned commit from its own catalog
  /// (Desktop `installAgentPlugin` with `catalog_name`). [profile] is the
  /// profile the install goes into; null keeps this admin's profile.
  Future<PluginMutation> installCatalogPlugin(
    String catalogName, {
    String? profile,
    bool force = false,
    bool enable = true,
    String? ref,
  }) {
    final target = _clean(profile);
    return _pluginAction({
      'action': 'install',
      'identifier': '',
      'catalog_name': _name(catalogName, CapabilityFailure.chooseAPlugin),
      'force': force,
      'enable': enable,
      if (ref != null && ref.trim().isNotEmpty) 'ref': ref.trim(),
      'profile': ?target,
    });
  }

  Future<PluginMutation> updatePlugin(
    String name, {
    bool force = false,
    bool acceptCapabilities = false,
    CapabilityMaySend? maySend,
  }) {
    return _pluginAction({
      'action': 'update',
      'name': _name(name, CapabilityFailure.chooseAPlugin),
      'force': force,
      if (acceptCapabilities) 'accept_capabilities': true,
    }, maySend: maySend);
  }

  Future<void> removePlugin(String name, {CapabilityMaySend? maySend}) async {
    final decoded = await _call('plugins.manage', {
      'action': 'remove',
      'name': _name(name, CapabilityFailure.chooseAPlugin),
    }, maySend: maySend);
    _requireOk(decoded, CapabilityFailure.thePluginWasNotRemoved);
  }

  Future<void> removePluginDesktopHalf(String name) async {
    final decoded = await _call('plugins.manage', {
      'action': 'remove_desktop',
      'name': _name(name, CapabilityFailure.chooseAPlugin),
    });
    _requireOk(decoded, CapabilityFailure.theDesktopHalfWasNotRemoved);
  }

  Future<void> togglePlugin(String key, bool enable) async {
    final pluginKey = key.trim();
    if (pluginKey.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.thisGatewayDidNotGiveThePluginAStableKey,
      );
    }
    final decoded = await _call('plugins.manage', {
      'action': 'toggle',
      'key': pluginKey,
      'enable': enable,
    });
    _requireOk(decoded, CapabilityFailure.thePluginWasNotChanged);
  }

  Future<PluginMutation> updateAllPlugins() =>
      _pluginAction({'action': 'update_all'});

  Future<PluginMutation> _pluginAction(
    Map<String, dynamic> params, {
    CapabilityMaySend? maySend,
  }) async {
    final decoded = await _call('plugins.manage', params, maySend: maySend);
    final parsedActivation = _parsePluginActivation(decoded['activation']);
    final lines = <String>[
      for (final line
          in decoded['delta_lines'] is List
              ? decoded['delta_lines'] as List
              : const [])
        '$line',
      for (final finding
          in decoded['scan_findings'] is List
              ? decoded['scan_findings'] as List
              : const [])
        finding is Map
            ? '${finding['description'] ?? finding['pattern_id'] ?? finding}'
            : '$finding',
    ];
    return PluginMutation(
      ok:
          decoded['ok'] != false &&
          decoded['consent_required'] != true &&
          decoded['scan_blocked'] != true,
      consentRequired: decoded['consent_required'] == true,
      scanBlocked: decoded['scan_blocked'] == true,
      unchanged: decoded['unchanged'] == true,
      restartRequired: decoded['restart_required'] == true,
      gatewayReloaded: decoded['gateway_reloaded'] == true,
      name: _clean((decoded['plugin_name'] ?? decoded['name'])?.toString()),
      sha: _clean(decoded['sha']?.toString()),
      warnings: _stringList(decoded['warnings']),
      pythonDependencies: _stringList(decoded['python_dependencies']),
      missingDependencies: parsedActivation.missingDependencies,
      missingIn: parsedActivation.missingIn,
      loadError: parsedActivation.loadError,
      liveSkills: parsedActivation.liveSkills,
      liveMcpServers: parsedActivation.liveMcpServers,
      deferredKinds: parsedActivation.deferredKinds,
      lines: lines,
      message: decoded['error']?.toString(),
    );
  }

  Future<List<McpServerRecord>> mcpServers() async {
    final decoded = await _send('GET', 'mcp/servers');
    return _rows(decoded, const ['servers']).map((row) {
      final url = _clean(row['url']?.toString());
      final command = _clean(row['command']?.toString());
      final detail = url ?? command ?? row['description'] ?? '';
      final rawTransport = _clean(row['transport']?.toString());
      final transport =
          rawTransport ??
          (url != null ? 'http' : (command != null ? 'stdio' : ''));
      final plugin = _clean(row['plugin']?.toString());
      final source =
          _clean(row['source']?.toString()) ??
          (plugin != null ? 'plugin' : 'config');
      return McpServerRecord(
        name: '${row['name'] ?? ''}',
        enabled: row['enabled'] != false,
        detail: '$detail',
        transport: transport,
        url: url,
        auth: _clean(row['auth']?.toString()),
        source: source,
        plugin: plugin,
        toolsFilter: McpToolsFilter.parse(row['tools']),
      );
    }).toList();
  }

  /// Reads the raw user-configured `mcp_servers` map from `config.yaml` via
  /// `GET /api/config?include_defaults=false`
  /// (`hermes_cli/web_routers/config_env.py:82-93`, `read_raw_config()`).
  ///
  /// Uses `include_defaults=false` so `${ENV_VAR}` templates remain unexpanded
  /// and only config-owned entries (never plugin-provided servers) are
  /// returned, matching `apps/desktop/src/lib/mcp-servers.ts:73-83`.
  Future<McpServersDocument> mcpServersConfig() async {
    final decoded = await _send(
      'GET',
      'config',
      query: const {'include_defaults': 'false'},
    );
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.gatewayConfigWasNotReturned,
      );
    }
    final raw = decoded['mcp_servers'];
    final servers = <String, Map<String, Object?>>{};
    if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.value is Map) {
          servers['${entry.key}'] = _copyJsonMap(entry.value as Map);
        }
      }
    }
    return McpServersDocument(
      servers: servers,
      redactedPaths: findRedactedMcpCredentialPaths(servers),
    );
  }

  /// Replaces the entire `mcp_servers` map in `config.yaml` via
  /// `PUT /api/mcp/servers` (`hermes_cli/web_routers/mcp.py:143-163`,
  /// request model `MCPServersReplace` in `hermes_cli/web_models.py:410-413`).
  ///
  /// Refuses on-device if any entry contains a redacted credential sentinel so
  /// saving can never overwrite a real secret with a redaction marker. Never
  /// logs the document.
  Future<void> replaceMcpServers(
    Map<String, Map<String, Object?>> servers,
  ) async {
    if (findRedactedMcpCredentialPaths(servers).isNotEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.redactedMcpCredentials,
      );
    }
    final decoded = await _send(
      'PUT',
      'mcp/servers',
      body: {'servers': servers},
    );
    _requireOk(decoded, CapabilityFailure.theMcpConfigWasNotSaved);
  }

  /// Removes a config-owned MCP server (`DELETE /api/mcp/servers/{name}`,
  /// `hermes_cli/web_routers/mcp.py:166`).
  Future<void> removeMcpServer(String name) async {
    final server = _name(name, CapabilityFailure.chooseAServer);
    final decoded = await _send(
      'DELETE',
      'mcp/servers/${Uri.encodeComponent(server)}',
    );
    _requireOk(decoded, CapabilityFailure.theServerWasNotRemoved);
  }

  /// Starts a dashboard-hosted PKCE OAuth flow for an HTTP MCP server
  /// (`POST /api/mcp/servers/{name}/auth`, `hermes_cli/web_routers/mcp.py:221`).
  Future<McpOAuthFlow> startMcpOAuth(String name) async {
    final server = _name(name, CapabilityFailure.chooseAServer);
    final decoded = await _send(
      'POST',
      'mcp/servers/${Uri.encodeComponent(server)}/auth',
      timeout: const Duration(seconds: 60),
    );
    return _parseMcpOAuthFlow(decoded, fallbackServer: server);
  }

  /// Polls a dashboard-hosted MCP OAuth flow
  /// (`GET /api/mcp/oauth/flows/{flow_id}`, `hermes_cli/web_routers/mcp.py:297`).
  Future<McpOAuthFlow> pollMcpOAuthFlow(String flowId) async {
    final id = _name(flowId, CapabilityFailure.oauthFlowWasNotReturned);
    final decoded = await _send(
      'GET',
      'mcp/oauth/flows/${Uri.encodeComponent(id)}',
    );
    return _parseMcpOAuthFlow(decoded, fallbackFlowId: id);
  }

  /// Cancels an in-flight MCP OAuth flow (`DELETE /api/mcp/oauth/flows/{flow_id}`,
  /// `hermes_cli/web_routers/mcp.py:309`), freeing the server's 409 lock slot.
  Future<String> cancelMcpOAuthFlow(String flowId) async {
    final id = _name(flowId, CapabilityFailure.oauthFlowWasNotReturned);
    final decoded = await _send(
      'DELETE',
      'mcp/oauth/flows/${Uri.encodeComponent(id)}',
    );
    return decoded is Map ? '${decoded['status'] ?? ''}' : '';
  }

  McpOAuthFlow _parseMcpOAuthFlow(
    Object? decoded, {
    String fallbackServer = '',
    String fallbackFlowId = '',
  }) {
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.oauthFlowWasNotReturned,
      );
    }
    final flowId = _clean(decoded['flow_id']?.toString()) ?? fallbackFlowId;
    final status = _clean(decoded['status']?.toString()) ?? '';
    if (status.isEmpty || (flowId.isEmpty && status != 'error')) {
      throw const CapabilityException.reason(
        CapabilityFailure.oauthFlowWasNotReturned,
      );
    }
    final authUrl = _clean(decoded['authorization_url']?.toString());
    if (authUrl != null && !validVaultOrigin(authUrl)) {
      throw const CapabilityException.reason(
        CapabilityFailure.invalidAuthorizationUrl,
      );
    }
    final rawTools = decoded['tools'];
    final tools = <String>[
      if (rawTools is List)
        for (final tool in rawTools)
          tool is Map ? '${tool['name'] ?? ''}' : '$tool',
    ].where((name) => name.isNotEmpty).toList();
    return McpOAuthFlow(
      flowId: flowId,
      serverName: _clean(decoded['server_name']?.toString()) ?? fallbackServer,
      status: status,
      authorizationUrl: authUrl,
      error: _clean(decoded['error']?.toString()),
      discoveryError: _clean(decoded['discovery_error']?.toString()),
      tools: tools,
    );
  }

  /// Persists a per-server include/exclude tool filter
  /// (`PUT /api/mcp/servers/{name}/tools`, `hermes_cli/web_routers/mcp.py:376`,
  /// body `MCPServerToolsUpdate` in `hermes_cli/web_models.py:419-422`).
  Future<McpToolsFilter?> setMcpServerTools(
    String name, {
    List<String>? include,
    List<String>? exclude,
  }) async {
    final server = _name(name, CapabilityFailure.chooseAServer);
    List<String>? cleanList(List<String>? items) {
      if (items == null) return null;
      final seen = <String>{};
      final out = <String>[];
      for (final item in items) {
        final trimmed = item.trim();
        if (trimmed.isNotEmpty && seen.add(trimmed)) {
          out.add(trimmed);
        }
      }
      return out;
    }

    final cleanInclude = cleanList(include);
    final cleanExclude = cleanList(exclude);
    final body = <String, Object?>{};
    if (cleanInclude != null) {
      body['include'] = cleanInclude;
    } else if (cleanExclude != null && cleanExclude.isNotEmpty) {
      body['exclude'] = cleanExclude;
    }
    final decoded = await _send(
      'PUT',
      'mcp/servers/${Uri.encodeComponent(server)}/tools',
      body: body,
    );
    _requireOk(decoded, CapabilityFailure.theToolFilterWasNotSaved);
    return decoded is Map ? McpToolsFilter.parse(decoded['tools']) : null;
  }

  Future<McpProbe> probeMcpServer(String name) async {
    final server = _name(name, CapabilityFailure.chooseAServer);
    final decoded = await _send(
      'POST',
      'mcp/servers/${Uri.encodeComponent(server)}/test',
      timeout: const Duration(seconds: 60),
    );
    final map = decoded is Map ? decoded : const {};
    return McpProbe(
      ok: map['ok'] == true,
      tools: [
        for (final tool
            in map['tools'] is List ? map['tools'] as List : const [])
          tool is Map ? '${tool['name']}' : '$tool',
      ],
      error: map['error']?.toString(),
    );
  }

  Future<void> setMcpEnabled(String name, bool enabled) async {
    final server = _name(name, CapabilityFailure.chooseAServer);
    await _send(
      'PUT',
      'mcp/servers/${Uri.encodeComponent(server)}/enabled',
      body: {'enabled': enabled},
    );
  }

  Future<void> addMcpServer(String name, McpServerSpec spec) async {
    final server = _name(name, CapabilityFailure.nameTheServer);
    if (spec.command == null &&
        (spec.url == null || !validVaultOrigin(spec.url!))) {
      throw const CapabilityException.reason(
        CapabilityFailure.giveTheServerACommandOrAnHttpSUrl,
      );
    }
    await _send(
      'POST',
      'mcp/servers',
      body: {'name': server, ...spec.toJson()},
    );
  }

  Future<String> mcpLogs({String? server}) async {
    final focused = _clean(server);
    final decoded = await _send(
      'GET',
      'logs',
      query: focused == null
          ? {'file': 'mcp', 'lines': '200'}
          : {'file': 'agent', 'lines': '200', 'search': focused},
    );
    return redactLogText(_logText(decoded));
  }

  String _logText(Object? decoded) {
    if (decoded is Map) {
      final lines = decoded['lines'] ?? decoded['entries'] ?? decoded['logs'];
      if (lines is List) {
        return [
          for (final line in lines)
            line is Map ? '${line['message'] ?? line['text'] ?? ''}' : '$line',
        ].join('\n');
      }
      final text = decoded['text'] ?? decoded['content'];
      if (text is String) return text;
    }
    return '';
  }

  Future<List<ToolsetSetup>> toolsets() async {
    final decoded = await _send('GET', 'tools/toolsets');
    return _rows(decoded, const ['toolsets']).map((row) {
      return ToolsetSetup(
        name: '${row['name'] ?? ''}',
        providers: const [],
        activeProvider: row['active_provider']?.toString(),
        label: _clean(row['label']?.toString()),
        description: '${row['description'] ?? ''}',
        enabled: row['enabled'] != false,
        configured: row['configured'] == true,
      );
    }).toList();
  }

  /// Enables or disables a configurable toolset (`PUT /api/tools/toolsets/{name}`,
  /// `hermes_cli/web_routers/tools.py:284-345`, body `ToolsetToggle`).
  Future<ToolsetToggleResult> setToolsetEnabled(
    String name,
    bool enabled,
  ) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final decoded = await _send(
      'PUT',
      'tools/toolsets/${Uri.encodeComponent(toolset)}',
      body: {'enabled': enabled},
    );
    _requireOk(decoded, CapabilityFailure.theToolsetWasNotUpdated);
    final map = decoded is Map ? decoded : const {};
    return ToolsetToggleResult(
      name: _clean(map['name']?.toString()) ?? toolset,
      enabled: map['enabled'] is bool ? map['enabled'] as bool : enabled,
      postSetupStarted: _clean(map['post_setup_started']?.toString()),
    );
  }

  Future<ToolsetSetup> toolsetSetup(String name) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final decoded = await _send(
      'GET',
      'tools/toolsets/${Uri.encodeComponent(toolset)}/config',
    );
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.toolBackendStatusWasNotReturned,
      );
    }
    final providers = <ToolProviderRecord>[
      for (final row
          in decoded['providers'] is List
              ? decoded['providers'] as List
              : const [])
        if (row is Map)
          ToolProviderRecord(
            name: '${row['name'] ?? ''}',
            status: '${row['status'] ?? ''}',
            active: row['is_active'] == true,
            setupKey:
                row['post_setup'] is String &&
                    (row['post_setup'] as String).isNotEmpty
                ? row['post_setup'] as String
                : null,
            envVars: [
              for (final ev
                  in row['env_vars'] is List
                      ? row['env_vars'] as List
                      : const [])
                if (ev is Map && _clean(ev['key']?.toString()) != null)
                  ToolsetEnvVar(
                    key: _clean(ev['key']?.toString())!,
                    prompt:
                        _clean(ev['prompt']?.toString()) ??
                        _clean(ev['key']?.toString())!,
                    isSet: ev['is_set'] == true,
                    url: _clean(ev['url']?.toString()),
                  ),
            ],
          ),
    ];
    return ToolsetSetup(
      name: '${decoded['name'] ?? toolset}',
      providers: providers,
      activeProvider: decoded['active_provider']?.toString(),
      hasCategory: decoded['has_category'] != false,
    );
  }

  /// Writes toolset-specific API keys (`PUT /api/tools/toolsets/{name}/env`,
  /// `hermes_cli/web_routers/tools.py:591-629`, body `ToolsetEnvUpdate`).
  /// Keys are write-only: secret values are never logged or returned and are
  /// scrubbed from any error message.
  Future<ToolsetEnvSaveResult> saveToolsetEnv(
    String name,
    Map<String, String> env,
  ) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final cleaned = <String, String>{};
    for (final entry in env.entries) {
      final key = entry.key.trim();
      final value = entry.value.trim();
      if (key.isNotEmpty && value.isNotEmpty) {
        cleaned[key] = value;
      }
    }
    if (cleaned.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.enterAtLeastOneApiKey,
      );
    }
    final secrets = cleaned.values;
    try {
      final decoded = await _send(
        'PUT',
        'tools/toolsets/${Uri.encodeComponent(toolset)}/env',
        body: {'env': cleaned},
      );
      _requireOk(decoded, CapabilityFailure.theApiKeysWereNotSaved);
      final map = decoded is Map ? decoded : const {};
      final rawIsSet = map['is_set'] is Map ? map['is_set'] as Map : const {};
      return ToolsetEnvSaveResult(
        name: _clean(map['name']?.toString()) ?? toolset,
        saved: [
          for (final item
              in map['saved'] is List ? map['saved'] as List : const [])
            '$item',
        ],
        skipped: [
          for (final item
              in map['skipped'] is List ? map['skipped'] as List : const [])
            '$item',
        ],
        isSet: {
          for (final entry in rawIsSet.entries)
            '${entry.key}': entry.value == true,
        },
      );
    } on CapabilityException catch (error) {
      if (error.reason != null) rethrow;
      throw CapabilityException(
        redactLogText(scrubSecrets(error.message, secrets)),
        statusCode: error.statusCode,
        rpcCode: error.rpcCode,
      );
    } catch (error) {
      throw CapabilityException(redactLogText(scrubSecrets('$error', secrets)));
    }
  }

  /// Reads the selectable model catalogue for a toolset backend
  /// (`GET /api/tools/toolsets/{name}/models`,
  /// `hermes_cli/web_routers/tools.py:434-471`).
  Future<ToolsetModelsCatalog> toolsetModels(
    String name, {
    String? provider,
  }) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final selectedProvider = _clean(provider);
    final decoded = await _send(
      'GET',
      'tools/toolsets/${Uri.encodeComponent(toolset)}/models',
      query: selectedProvider == null ? null : {'provider': selectedProvider},
    );
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.toolBackendStatusWasNotReturned,
      );
    }
    final models = <ToolsetModelOption>[
      for (final row
          in decoded['models'] is List ? decoded['models'] as List : const [])
        if (row is Map && _clean(row['id']?.toString()) != null)
          ToolsetModelOption(
            id: _clean(row['id']?.toString())!,
            display:
                _clean(row['display']?.toString()) ??
                _clean(row['id']?.toString())!,
            speed: '${row['speed'] ?? ''}',
            strengths: '${row['strengths'] ?? ''}',
            price: '${row['price'] ?? ''}',
          ),
    ];
    return ToolsetModelsCatalog(
      name: _clean(decoded['name']?.toString()) ?? toolset,
      hasModels: decoded['has_models'] == true && models.isNotEmpty,
      provider: _clean(decoded['provider']?.toString()),
      plugin: _clean(decoded['plugin']?.toString()),
      models: models,
      current: _clean(decoded['current']?.toString()),
      defaultModel: _clean(decoded['default']?.toString()),
    );
  }

  /// Persists the selected image/video generation model for a toolset backend
  /// (`PUT /api/tools/toolsets/{name}/model`,
  /// `hermes_cli/web_routers/tools.py:474-503`, body `ToolsetModelSelect`).
  Future<void> selectToolsetModel(
    String name,
    String model, {
    String? provider,
  }) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final modelId = model.trim();
    if (modelId.isEmpty) {
      throw const CapabilityException.reason(CapabilityFailure.chooseAModel);
    }
    final selectedProvider = _clean(provider);
    final decoded = await _send(
      'PUT',
      'tools/toolsets/${Uri.encodeComponent(toolset)}/model',
      body: {'model': modelId, 'provider': ?selectedProvider},
    );
    _requireOk(decoded, CapabilityFailure.theModelWasNotSaved);
  }

  Future<void> selectToolsetProvider(String name, String provider) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final selected = provider.trim();
    if (selected.isEmpty) {
      throw const CapabilityException.reason(CapabilityFailure.chooseAProvider);
    }
    await _send(
      'PUT',
      'tools/toolsets/${Uri.encodeComponent(toolset)}/provider',
      body: {'provider': selected},
    );
  }

  Future<void> runToolsetSetup(String name, String key) async {
    final toolset = _name(name, CapabilityFailure.chooseAToolset);
    final setup = key.trim();
    if (setup.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.thisProviderHasNoSetupAction,
      );
    }
    final decoded = await _send(
      'POST',
      'tools/toolsets/${Uri.encodeComponent(toolset)}/post-setup',
      body: {'key': setup},
    );
    _requireOk(decoded, CapabilityFailure.setupDidNotStart);
  }

  Future<List<TerminalBackendRecord>> terminalBackends() async {
    final decoded = await _send('GET', 'tools/terminal/backends');
    final rows = decoded is Map && decoded['backends'] is List
        ? decoded['backends'] as List
        : const [];
    return [
      for (final row in rows)
        if (row is Map)
          TerminalBackendRecord(
            name: '${row['name'] ?? ''}',
            label: '${row['label'] ?? row['name'] ?? ''}',
            status: '${row['status'] ?? ''}',
            active: row['active'] == true,
            detail: '${row['detail'] ?? ''}',
          ),
    ];
  }

  Future<void> selectTerminalBackend(String name) async {
    final backend = name.trim();
    if (backend.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.chooseATerminalBackend,
      );
    }
    await _send('PUT', 'tools/terminal/backend', body: {'backend': backend});
  }

  Future<List<ConnectorAccount>> connectorAccounts() async {
    final decoded = await _call('connectors.accounts', {});
    final rows = decoded['accounts'] is List
        ? decoded['accounts'] as List
        : decoded['connections'] is List
        ? decoded['connections'] as List
        : const [];
    return [
      for (final row in rows)
        if (row is Map)
          ConnectorAccount(
            connectionId: '${row['connection_id'] ?? row['id'] ?? ''}',
            connector: '${row['connector'] ?? row['slug'] ?? ''}',
            alias: '${row['alias'] ?? row['name'] ?? ''}',
          ),
    ];
  }

  Future<void> connectConnector(String connector, {String? alias}) async {
    final slug = connector.trim();
    if (slug.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.nameTheConnector,
      );
    }
    final named = _clean(alias);
    await _call('connectors.connect', {
      'connectors': [slug],
      'owner': {'type': 'account'},
      'reconnect': false,
      'alias': ?named,
    });
  }

  Future<void> removeConnectorAccount(String connectionId) async {
    final id = connectionId.trim();
    if (id.isEmpty) {
      throw const CapabilityException.reason(CapabilityFailure.chooseAnAccount);
    }
    await _call('connectors.accounts.remove', {'connection_id': id});
  }

  Future<ConnectorToolGrant> connectorTools(String slug) async {
    final connector = slug.trim();
    if (connector.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.nameTheConnector,
      );
    }
    final policy = await _call('connectors.policy.get', {});
    final tools = await _call('connectors.tools', {
      'slug': connector,
      'refresh': false,
    });
    final layers = policy['layers'] is List
        ? policy['layers'] as List
        : const [];
    Map? member;
    for (final layer in layers) {
      if (layer is Map && layer['kind'] == 'member') member = layer;
    }
    final body = member?['body'];
    final disabled = body is Map && body['tools'] is Map
        ? ((body['tools'] as Map)[connector] is List
              ? (body['tools'] as Map)[connector] as List
              : const [])
        : const [];
    final listed = tools['tools'] is List ? tools['tools'] as List : const [];
    return ConnectorToolGrant(
      revision: member?['revision']?.toString(),
      tools: [
        for (final tool in listed)
          tool is Map ? '${tool['name'] ?? tool['slug'] ?? ''}' : '$tool',
      ].where((name) => name.isNotEmpty).toList(),
      disabled: [for (final name in disabled) '$name'],
    );
  }

  Future<void> setDisabledTools({
    required String connector,
    required List<String> disabledTools,
    required String expectedRevision,
  }) async {
    final slug = connector.trim();
    final revision = expectedRevision.trim();
    if (slug.isEmpty || revision.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.reloadTheConnectorPolicyBeforeChangingToolGrants,
      );
    }
    await _call('connectors.policy.set', {
      'change': {
        'type': 'tools',
        'connector': slug,
        'disabled_tools': disabledTools,
      },
      'expected_revision': revision,
    });
  }

  Future<VaultInventory> vaultInventory() async {
    final items = await _call('vault.list', {});
    final sources = await _call('vault.sources', {});
    return VaultInventory(
      items: [
        for (final row
            in items['items'] is List ? items['items'] as List : const [])
          if (row is Map) _vaultItem(row),
      ],
      sources: [
        for (final row
            in sources['sources'] is List
                ? sources['sources'] as List
                : const [])
          if (row is Map)
            VaultSource(
              name: '${row['name'] ?? ''}',
              label: '${row['display_name'] ?? row['name'] ?? ''}',
              enabled: row['enabled'] == true,
              installed: row['installed'] == true,
              needsUnlock: row['needs_unlock'] == true,
              unlocked: row['unlocked'] == true,
            ),
      ],
    );
  }

  VaultItem _vaultItem(Map row) {
    final backend = '${row['backend'] ?? ''}'.trim();
    final local =
        backend.isEmpty ||
        backend == 'local' ||
        backend == 'hermes' ||
        backend == 'builtin';
    return VaultItem(
      id: '${row['id'] ?? ''}',
      kind: '${row['kind'] ?? ''}',
      label: '${row['label'] ?? ''}',
      origin: '${row['origin'] ?? ''}',
      backend: backend,
      removable: local && '${row['id'] ?? ''}'.trim().isNotEmpty,
    );
  }

  Future<void> addVaultItem(VaultDraft draft) async {
    final secret = draft.secret();
    try {
      await _call('vault.add', {
        'kind': draft.kind,
        'label': draft.label.trim(),
        'origin': draft.origin.trim(),
        'secret': secret,
      }, secrets: secret.values);
    } on CapabilityException catch (error) {
      if (error.reason != null) rethrow;
      throw CapabilityException(
        scrubSecrets(error.message, secret.values),
        statusCode: error.statusCode,
        rpcCode: error.rpcCode,
      );
    }
  }

  Future<void> removeVaultItem(String id) async {
    final item = id.trim();
    if (item.isEmpty) {
      throw const CapabilityException.reason(CapabilityFailure.chooseAnItem);
    }
    await _call('vault.remove', {'id': item});
  }

  Future<void> setVaultSourceEnabled(String name, bool enabled) async {
    await _call('vault.source.set', {
      'name': _name(name, CapabilityFailure.chooseASource),
      'enabled': enabled,
    });
  }

  Future<void> unlockVaultSource(String name, String password) async {
    if (password.isEmpty) {
      throw const VaultFormException.reason(
        CapabilityFailure.enterTheMasterPassword,
      );
    }
    try {
      await _call(
        'vault.unlock',
        {
          'name': _name(name, CapabilityFailure.chooseASource),
          'password': password,
        },
        secrets: [password],
      );
    } on CapabilityException catch (error) {
      if (error.reason != null) rethrow;
      throw CapabilityException(
        scrubSecrets(error.message, [password]),
        rpcCode: error.rpcCode,
      );
    }
  }

  Future<void> lockVaultSource(String name) async {
    await _call('vault.lock', {
      'name': _name(name, CapabilityFailure.chooseASource),
    });
  }

  Future<AgentPolicy> agentPolicy() async {
    final decoded = await _send('GET', 'config');
    if (decoded is! Map) {
      throw const CapabilityException.reason(
        CapabilityFailure.gatewayConfigWasNotReturned,
      );
    }
    final approvals = decoded['approvals'] is Map
        ? decoded['approvals'] as Map
        : const {};
    final checkpoints = decoded['checkpoints'] is Map
        ? decoded['checkpoints'] as Map
        : const {};
    final browser = decoded['browser'] is Map
        ? decoded['browser'] as Map
        : const {};
    final rawMode = approvals['mode'];
    final mode = rawMode == false
        ? 'off'
        : rawMode == null
        ? 'manual'
        : '$rawMode';
    return AgentPolicy(
      approvalMode: AgentPolicy.modes.contains(mode) ? mode : 'manual',
      approvalTimeout: approvals['timeout'] is num
          ? (approvals['timeout'] as num).toInt()
          : 60,
      confirmMcpReload: approvals['mcp_reload_confirm'] != false,
      allowlist: [
        for (final command
            in decoded['command_allowlist'] is List
                ? decoded['command_allowlist'] as List
                : const [])
          '$command',
      ],
      checkpointsEnabled: checkpoints['enabled'] == true,
      checkpointLimit: checkpoints['max_snapshots'] is num
          ? (checkpoints['max_snapshots'] as num).toInt()
          : 20,
      browserPrivateUrls: browser['allow_private_urls'] == true,
      realBrowserProfile: browser['use_real_profile'] == true,
    );
  }

  Future<void> saveAgentPolicy(AgentPolicy policy) async {
    if (!AgentPolicy.modes.contains(policy.approvalMode)) {
      throw const CapabilityException.reason(
        CapabilityFailure.chooseAKnownApprovalMode,
      );
    }
    if (policy.approvalTimeout < 1 || policy.checkpointLimit < 1) {
      throw const CapabilityException.reason(
        CapabilityFailure.useAPositiveLimit,
      );
    }
    final decoded = await _send(
      'PUT',
      'config',
      body: {'config': policy.toWrite()},
    );
    _requireOk(decoded, CapabilityFailure.thePolicyWasNotSaved);
  }

  Future<SharedMetricsConsent> sharedMetrics() async {
    return _metrics(await _call('shared_metrics.status', {}));
  }

  Future<SharedMetricsConsent> setSharedMetrics({
    required bool enabled,
    required bool send,
  }) async {
    return _metrics(
      await _call('shared_metrics.set', {
        'enabled': enabled,
        'send': enabled && send,
      }),
    );
  }

  SharedMetricsConsent _metrics(Map<String, dynamic> decoded) =>
      SharedMetricsConsent(
        enabled: decoded['enabled'] == true,
        send: decoded['enabled'] == true && decoded['send'] == true,
        decided: decoded['decided'] == true,
        reask: decoded['reask'] == true,
      );
}

/// A check must actually return check rows. Generic catalogue extraction is
/// intentionally permissive, but treating an error/unknown check envelope as
/// [] would falsely claim that all installed items are up to date.
List<Map> _updateCheckRows(Object? decoded, String key) {
  final Object? rows = decoded is List
      ? decoded
      : decoded is Map
      ? decoded[key]
      : null;
  if (rows is! List) {
    throw const CapabilityException.reason(
      CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
    );
  }
  final result = <Map>[];
  for (final row in rows) {
    if (row is! Map ||
        row['name'] is! String ||
        (row['name'] as String).trim().isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
      );
    }
    result.add(row);
  }
  return result;
}

List<Map> _rows(Object? decoded, List<String> keys) {
  if (decoded is List) return decoded.whereType<Map>().toList();
  if (decoded is Map) {
    for (final key in keys) {
      final value = decoded[key];
      if (value is List) return value.whereType<Map>().toList();
    }
  }
  return const [];
}

class _ParsedPluginActivation {
  const _ParsedPluginActivation({
    this.missingDependencies = const [],
    this.missingIn = const [],
    this.loadError,
    this.liveSkills = const [],
    this.liveMcpServers = const [],
    this.deferredKinds = const [],
  });

  final List<String> missingDependencies;
  final List<String> missingIn;
  final String? loadError;
  final List<String> liveSkills;
  final List<String> liveMcpServers;
  final List<String> deferredKinds;
}
