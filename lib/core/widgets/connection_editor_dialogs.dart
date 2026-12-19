import 'dart:async';
import 'dart:io' as io;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/client_certificate.dart';
import '../services/client_certificate_service.dart';
import '../services/connection_manager.dart';
import '../services/gateway_headers.dart';
import '../theme/hermes_theme.dart';
import 'tailnet_connection_card.dart';

String localizedApiHealthMessage(
  AppLocalizations l10n,
  ApiHealthCheckResult result, {
  required bool apiKeyProvided,
}) {
  if (result.isHealthy) return '';
  final endpoint = result.endpoint.toString();
  final statusCode = result.statusCode;
  if (statusCode == 401 || statusCode == 403) {
    return apiKeyProvided
        ? l10n.release_misc_api_key_rejected(endpoint, statusCode!)
        : l10n.release_misc_api_key_required;
  }
  if (statusCode == 404) {
    return l10n.release_misc_gateway_not_found(endpoint);
  }
  if (statusCode != null) {
    return l10n.release_misc_gateway_http_error(endpoint, statusCode);
  }
  return l10n.release_misc_gateway_unreachable(endpoint);
}

/// Opens the legacy REST/API-server connection create/edit dialog and returns
/// the saved [SavedConnection] when committed, or null if cancelled.
Future<SavedConnection?> showLegacyConnectionDialog(
  BuildContext context, {
  required ConnectionManager connManager,
  SavedConnection? existing,
  String? initialHost,
  int? initialPort,
  String? initialLabel,
}) async {
  SavedConnection? saved;
  await showDialog<void>(
    context: context,
    builder: (_) => LegacyConnectionEditorDialog(
      connManager: connManager,
      initialConnection: existing,
      initialHost: initialHost,
      initialPort: initialPort,
      initialLabel: initialLabel,
      onCertificateFilesReleased: connManager.cleanupUnreferencedCertificates,
      onSave:
          (
            label,
            host,
            port,
            apiKey, {
            gatewayPrefix,
            dashboardPrefix,
            dashboardProxied = false,
            desktopGatewayUrl,
            dashboardPort,
            dashboardUsername,
            dashboardPassword,
            gatewayProfile,
            clientCertificate,
            clearClientCertificate = false,
            deploymentToken,
            customHeaders = const <String, String>{},
          }) async {
            if (existing == null) {
              final before = connManager
                  .getConnections()
                  .map((c) => c.id)
                  .toSet();
              await connManager.saveConnection(
                label,
                host,
                port,
                apiKey,
                gatewayPrefix: gatewayPrefix,
                dashboardPrefix: dashboardPrefix,
                dashboardProxied: dashboardProxied,
                desktopGatewayUrl: desktopGatewayUrl,
                dashboardPort: dashboardPort,
                dashboardUsername: dashboardUsername,
                dashboardPassword: dashboardPassword,
                gatewayProfile: gatewayProfile,
                clientCertificate: clientCertificate,
                deploymentToken: deploymentToken,
                customHeaders: customHeaders,
              );
              final all = connManager.getConnections();
              saved =
                  all.where((c) => !before.contains(c.id)).lastOrNull ??
                  all.lastOrNull;
            } else {
              await connManager.updateConnection(
                existing.id,
                label,
                host,
                port,
                apiKey,
                gatewayPrefix: gatewayPrefix,
                dashboardPrefix: dashboardPrefix,
                dashboardProxied: dashboardProxied,
                desktopGatewayUrl: desktopGatewayUrl,
                dashboardPort: dashboardPort,
                dashboardUsername: dashboardUsername,
                dashboardPassword: dashboardPassword,
                gatewayProfile: gatewayProfile,
                clientCertificate: clientCertificate,
                clearClientCertificate: clearClientCertificate,
                deploymentToken: deploymentToken,
                customHeaders: customHeaders,
                clearDeploymentToken: deploymentToken == null,
                clearCustomHeaders: customHeaders.isEmpty,
              );
              saved = connManager
                  .getConnections()
                  .where((c) => c.id == existing.id)
                  .firstOrNull;
            }
          },
    ),
  );
  return saved;
}

/// Validates and updates the API key on a non-single-login connection.
Future<bool> showApiKeyUpdateDialog(
  BuildContext context, {
  required ConnectionManager connManager,
  required SavedConnection connection,
}) async {
  final l10n = context.l10n;
  final ctrl = TextEditingController(text: connection.apiKey);
  var validating = false;
  String? error;
  var updated = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(ctx.l10n.update_api_key),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(ctx).colorScheme.error),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Theme.of(ctx).colorScheme.onErrorContainer,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            TextField(
              controller: ctrl,
              decoration: InputDecoration(
                labelText: ctx.l10n.api_key,
                hintText: ctx.l10n.api_server_key_from_hermes_env,
              ),
              obscureText: true,
              enabled: !validating,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: validating ? null : () => Navigator.pop(ctx),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: validating
                ? null
                : () async {
                    final key = ctrl.text.trim();
                    if (key.isEmpty) return;
                    setDialogState(() {
                      validating = true;
                      error = null;
                    });
                    try {
                      // Same route as the connection's real calls: a
                      // tailnet connection is probed through its tailnet.
                      final client = ApiClient(
                        baseUrl: connection.baseUrl,
                        apiKey: key,
                        pathPrefix: connection.gatewayPrefix ?? '',
                        gatewayProfile: connection.gatewayProfile,
                        clientCertificate: connection.clientCertificate,
                        customHeaders: connection.customHeaders,
                        httpClient: ApiClient.transportFor(connection),
                      );
                      final ApiHealthCheckResult result;
                      try {
                        result = await client.checkHealth();
                      } finally {
                        client.close();
                      }
                      if (!ctx.mounted) return;
                      if (result.isHealthy) {
                        await connManager.updateApiKey(connection.id, key);
                        updated = true;
                        if (!ctx.mounted) return;
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(ctx).pop();
                      } else {
                        setDialogState(() {
                          error = localizedApiHealthMessage(
                            l10n,
                            result,
                            apiKeyProvided: true,
                          );
                          validating = false;
                        });
                      }
                    } on CredentialStorageException {
                      if (!ctx.mounted) return;
                      setDialogState(() {
                        error =
                            ctx.l10n.the_api_key_could_not_be_stored_securely;
                        validating = false;
                      });
                    } catch (_) {
                      if (!ctx.mounted) return;
                      setDialogState(() {
                        error = ctx.l10n.cannot_reach(
                          connection.host,
                          connection.port,
                        );
                        validating = false;
                      });
                    }
                  },
            child: validating
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: HermesTokens.of(ctx).onSurface,
                    ),
                  )
                : Text(ctx.l10n.save),
          ),
        ],
      ),
    ),
  ).whenComplete(ctrl.dispose);

  return updated;
}

/// Validates and updates dashboard/proxy credentials on a connection.
Future<bool> showDashboardAuthDialog(
  BuildContext context, {
  required ConnectionManager connManager,
  required SavedConnection connection,
}) async {
  final l10n = context.l10n;
  final gatewayPrefixCtrl = TextEditingController(
    text: connection.gatewayPrefix ?? '',
  );
  final dashboardPrefixCtrl = TextEditingController(
    text: connection.dashboardPrefix ?? '',
  );
  final portCtrl = TextEditingController(
    text: connection.dashboardPortOverride?.toString() ?? '',
  );
  final userCtrl = TextEditingController(
    text: connection.dashboardUsername ?? '',
  );
  final passCtrl = TextEditingController(
    text: connection.dashboardPassword ?? '',
  );
  var proxied = connection.dashboardProxied;
  var validating = false;
  String? error;
  var updated = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(ctx.l10n.dashboard_proxy_settings),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  ctx
                      .l10n
                      .used_for_hosted_path_prefixes_and_for_the_settings_memory,
                  style: TextStyle(
                    color: HermesTokens.of(ctx).muted,
                    fontSize: 12,
                  ),
                ),
              ),
              if (error != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Theme.of(ctx).colorScheme.error),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Theme.of(ctx).colorScheme.onErrorContainer,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(ctx).colorScheme.onErrorContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              TextField(
                controller: gatewayPrefixCtrl,
                decoration: InputDecoration(
                  labelText: ctx.l10n.gateway_path_prefix,
                  hintText: ctx.l10n.e_g_profile_peter,
                ),
                autocorrect: false,
                enabled: !validating,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: dashboardPrefixCtrl,
                decoration: InputDecoration(
                  labelText: ctx.l10n.dashboard_path_prefix,
                  hintText: ctx.l10n.e_g_dashboard,
                ),
                autocorrect: false,
                enabled: !validating,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                value: proxied,
                contentPadding: EdgeInsets.zero,
                title: Text(ctx.l10n.dashboard_behind_proxy),
                subtitle: Text(
                  ctx.l10n.proxy_injects_auth_app_sends_clean_requests,
                ),
                onChanged: validating
                    ? null
                    : (v) => setDialogState(() => proxied = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: portCtrl,
                decoration: InputDecoration(
                  labelText: ctx.l10n.dashboard_port,
                  hintText: ctx.l10n.leave_blank_for_default_9119,
                ),
                keyboardType: TextInputType.number,
                enabled: !validating,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: userCtrl,
                decoration: InputDecoration(
                  labelText: ctx.l10n.username_optional,
                ),
                autocorrect: false,
                enabled: !validating,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                decoration: InputDecoration(
                  labelText: ctx.l10n.password_optional,
                ),
                obscureText: true,
                enabled: !validating,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: validating ? null : () => Navigator.pop(ctx),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: validating
                ? null
                : () async {
                    final portText = portCtrl.text.trim();
                    final port = portText.isEmpty
                        ? null
                        : int.tryParse(portText);
                    if (portText.isNotEmpty && (port == null || port <= 0)) {
                      setDialogState(
                        () => error = ctx.l10n.invalid_port_number,
                      );
                      return;
                    }
                    final user = userCtrl.text.trim();
                    final pass = passCtrl.text.trim();
                    final gatewayPrefix = gatewayPrefixCtrl.text.trim();
                    final dashboardPrefix = dashboardPrefixCtrl.text.trim();

                    setDialogState(() {
                      validating = true;
                      error = null;
                    });

                    if (gatewayPrefix != (connection.gatewayPrefix ?? '')) {
                      final apiClient = ApiClient(
                        baseUrl: connection.baseUrl,
                        apiKey: connection.apiKey,
                        pathPrefix: gatewayPrefix,
                        gatewayProfile: connection.gatewayProfile,
                        clientCertificate: connection.clientCertificate,
                        customHeaders: connection.customHeaders,
                        httpClient: ApiClient.transportFor(connection),
                      );
                      final ApiHealthCheckResult result;
                      try {
                        result = await apiClient.checkHealth();
                      } finally {
                        apiClient.close();
                      }
                      if (!ctx.mounted) return;
                      if (!result.isHealthy) {
                        setDialogState(() {
                          error = localizedApiHealthMessage(
                            l10n,
                            result,
                            apiKeyProvided: connection.apiKey.isNotEmpty,
                          );
                          validating = false;
                        });
                        return;
                      }
                    }

                    final client = DashboardClient.fromConnection(
                      connection.copyWith(
                        dashboardPortOverride: port,
                        dashboardPrefix: dashboardPrefix,
                        dashboardProxied: proxied,
                        dashboardUsername: user,
                        dashboardPassword: pass,
                      ),
                    );
                    try {
                      await client.getModelInfo();
                      client.close();
                      if (!ctx.mounted) return;
                      await connManager.updateDashboardAuth(
                        connection.id,
                        dashboardPort: port,
                        username: user,
                        password: pass,
                        gatewayPrefix: gatewayPrefix,
                        dashboardPrefix: dashboardPrefix,
                        dashboardProxied: proxied,
                      );
                      updated = true;
                      if (!ctx.mounted) return;
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(ctx).pop();
                    } on CredentialStorageException {
                      client.close();
                      if (!ctx.mounted) return;
                      setDialogState(() {
                        error = ctx
                            .l10n
                            .the_dashboard_credentials_could_not_be_stored_securely;
                        validating = false;
                      });
                    } catch (_) {
                      client.close();
                      if (!ctx.mounted) return;
                      setDialogState(() {
                        error = ctx.l10n
                            .could_not_reach_authenticate_the_dashboard_at_check_the_port(
                              port ?? connection.dashboardPort,
                              connection.host,
                            );
                        validating = false;
                      });
                    }
                  },
            child: validating
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: HermesTokens.of(ctx).onSurface,
                    ),
                  )
                : Text(ctx.l10n.save),
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    gatewayPrefixCtrl.dispose();
    dashboardPrefixCtrl.dispose();
    portCtrl.dispose();
    userCtrl.dispose();
    passCtrl.dispose();
  });

  return updated;
}

class LegacyConnectionEditorDialog extends StatefulWidget {
  final ConnectionManager connManager;
  final SavedConnection? initialConnection;
  final Future<void> Function() onCertificateFilesReleased;
  final Future<void> Function(
    String label,
    String host,
    int? port,
    String apiKey, {
    String? gatewayPrefix,
    String? dashboardPrefix,
    bool dashboardProxied,
    String? desktopGatewayUrl,
    int? dashboardPort,
    String? dashboardUsername,
    String? dashboardPassword,
    String? gatewayProfile,
    ClientCertificateConfig? clientCertificate,
    bool clearClientCertificate,
    String? deploymentToken,
    Map<String, String> customHeaders,
  })
  onSave;
  final String? initialHost;
  final int? initialPort;
  final String? initialLabel;

  const LegacyConnectionEditorDialog({
    required this.connManager,
    required this.onSave,
    required this.onCertificateFilesReleased,
    this.initialConnection,
    this.initialHost,
    this.initialPort,
    this.initialLabel,
    super.key,
  });

  @override
  State<LegacyConnectionEditorDialog> createState() =>
      _LegacyConnectionEditorDialogState();
}

class _LegacyConnectionEditorDialogState
    extends State<LegacyConnectionEditorDialog> {
  late final TextEditingController _label;
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _apiKey;
  late final TextEditingController _gatewayPrefix;
  late final TextEditingController _dashboardPrefix;
  late final TextEditingController _dashPort;
  late final TextEditingController _dashUser;
  late final TextEditingController _dashPass;
  late final TextEditingController _desktopGatewayUrl;
  late final TextEditingController _gatewayProfile;
  late final TextEditingController _deploymentToken;
  late final TextEditingController _customHeaders;
  late final TextEditingController _certificatePassword;
  late final ClientCertificateService _certificateService;
  final _certificateFileLease = ClientCertificateFileLease();
  Future<void>? _certificateCleanup;
  late bool _showDashboard;
  late bool _dashboardProxied;
  late bool _useClientCertificate;
  ClientCertificateConfig? _clientCertificate;
  List<int>? _pemCertificateBytes;
  String? _pemCertificateName;
  List<int>? _pemPrivateKeyBytes;
  List<int>? _pendingCertificateBytes;
  String? _pendingCertificateName;
  bool _pendingPasswordBytes = false;
  Timer? _certificateRetryTimer;
  bool _pickingCertificate = false;
  int _certificateSelection = 0;
  bool _importingCertificate = false;
  bool _validating = false;
  String? _error;
  bool _certificateSaved = false;
  bool _didInitializeDefaultLabel = false;

  bool get _isEditing => widget.initialConnection != null;
  bool get _certificateBusy => _pickingCertificate || _importingCertificate;

  static const List<String> _certificatePickerExtensions = [
    'pem',
    'crt',
    'cer',
    'key',
    'p12',
    'pfx',
  ];
  static const int _maxCertificateFileBytes = 1024 * 1024;

  @override
  void initState() {
    super.initState();
    final conn = widget.initialConnection;
    _label = TextEditingController(
      text: widget.initialLabel ?? conn?.label ?? '',
    );
    _host = TextEditingController(
      text: conn == null
          ? (widget.initialHost ?? '')
          : conn.useHttps
          ? 'https://${conn.host}'
          : conn.host,
    );
    _port = TextEditingController(
      text: (widget.initialPort ?? conn?.port ?? 8642).toString(),
    );
    _apiKey = TextEditingController(text: conn?.apiKey ?? '');
    _gatewayPrefix = TextEditingController(text: conn?.gatewayPrefix ?? '');
    _dashboardPrefix = TextEditingController(text: conn?.dashboardPrefix ?? '');
    _dashPort = TextEditingController(
      text: conn?.dashboardPortOverride?.toString() ?? '',
    );
    _dashUser = TextEditingController(text: conn?.dashboardUsername ?? '');
    _dashPass = TextEditingController(text: conn?.dashboardPassword ?? '');
    _desktopGatewayUrl = TextEditingController(
      text: conn?.desktopGatewayUrl ?? '',
    );
    _gatewayProfile = TextEditingController(text: conn?.gatewayProfile ?? '');
    _deploymentToken = TextEditingController(text: conn?.deploymentToken ?? '');
    _customHeaders = TextEditingController(
      text: headersBlockFromMap(
        conn?.customHeaders ?? const <String, String>{},
      ),
    );
    _certificateService = ClientCertificateService();
    _certificatePassword = TextEditingController();
    _certificatePassword.addListener(_onCertificatePasswordChanged);
    _clientCertificate = conn?.clientCertificate;
    if (_clientCertificate case final certificate?) {
      _certificateFileLease.retainIdentity(certificate);
    }
    _useClientCertificate = conn?.clientCertificate != null;
    _host.addListener(_onHostChanged);
    _dashboardProxied = conn?.dashboardProxied ?? false;
    _showDashboard =
        conn?.gatewayPrefix?.isNotEmpty == true ||
        conn?.gatewayProfile?.isNotEmpty == true ||
        conn?.dashboardPrefix?.isNotEmpty == true ||
        conn?.dashboardPortOverride != null ||
        conn?.dashboardUsername?.isNotEmpty == true ||
        conn?.dashboardPassword?.isNotEmpty == true ||
        conn?.deploymentToken?.isNotEmpty == true ||
        conn?.customHeaders.isNotEmpty == true ||
        _dashboardProxied ||
        conn?.desktopGatewayUrl?.isNotEmpty == true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitializeDefaultLabel) {
      _didInitializeDefaultLabel = true;
      if (widget.initialLabel == null && widget.initialConnection == null) {
        _label.text = context.l10n.nav_home;
      }
    }
  }

  void _onHostChanged() {
    if (mounted) setState(() {});
  }

  bool get _isHttpsInput {
    final normalized = SavedConnection.normalizeHostAndPort(
      _host.text.trim(),
      int.tryParse(_port.text.trim()),
    );
    return normalized.useHttps;
  }

  bool get _pickerFiltersByExtension => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => false,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.fuchsia => true,
  };

  Future<List<int>?> _fileBytes(PlatformFile file) async {
    if (file.size > _maxCertificateFileBytes) {
      throw const ClientCertificateImportException(
        'Certificate file too large.',
      );
    }
    final bytes = file.bytes;
    if (bytes != null) {
      if (bytes.length > _maxCertificateFileBytes) {
        throw const ClientCertificateImportException(
          'Certificate file too large.',
        );
      }
      return bytes;
    }
    final path = file.path;
    if (path == null) return null;
    final contents = <int>[];
    await for (final chunk in io.File(
      path,
    ).openRead(0, _maxCertificateFileBytes + 1)) {
      contents.addAll(chunk);
      if (contents.length > _maxCertificateFileBytes) {
        throw const ClientCertificateImportException(
          'Certificate file too large.',
        );
      }
    }
    return contents;
  }

  Future<List<PlatformFile>> _pickCertificateFiles() async {
    final filterByExtension = _pickerFiltersByExtension;
    try {
      final result = await FilePicker.pickFiles(
        type: filterByExtension ? FileType.custom : FileType.any,
        allowedExtensions: filterByExtension
            ? _certificatePickerExtensions
            : null,
        allowMultiple: true,
        withData: false,
      );
      final files = result?.files ?? const <PlatformFile>[];
      for (final file in files) {
        if (file.size > _maxCertificateFileBytes) {
          if (!mounted) return const <PlatformFile>[];
          setState(() => _error = context.l10n.certificate_import_failed);
          return const <PlatformFile>[];
        }
      }
      return files;
    } catch (_) {
      if (!mounted) return const <PlatformFile>[];
      setState(() => _error = context.l10n.certificate_import_failed);
      return const <PlatformFile>[];
    }
  }

  bool _isCurrentCertificateSelection(int selection) =>
      mounted && _useClientCertificate && selection == _certificateSelection;

  Future<void> _pickCertificateIdentity() async {
    if (!mounted || !_useClientCertificate || _certificateBusy || _validating) {
      return;
    }
    final selection = ++_certificateSelection;
    _certificateRetryTimer?.cancel();
    setState(() => _pickingCertificate = true);
    try {
      await _certificateFileLease.run(
        () => _pickCertificateIdentityOwned(selection),
      );
    } catch (_) {
      if (_isCurrentCertificateSelection(selection)) {
        setState(() => _error = context.l10n.certificate_import_failed);
      }
    } finally {
      if (mounted) setState(() => _pickingCertificate = false);
    }
  }

  Future<void> _pickCertificateIdentityOwned(int selection) async {
    final files = await _pickCertificateFiles();
    if (!_isCurrentCertificateSelection(selection) || files.isEmpty) return;
    _clearPendingCertificatePick();
    for (final file in files) {
      if (!_isCurrentCertificateSelection(selection)) return;
      final bytes = await _fileBytes(file);
      if (!_isCurrentCertificateSelection(selection)) return;
      if (bytes == null) {
        if (!mounted) return;
        setState(() => _error = context.l10n.certificate_import_failed);
        return;
      }
      final config = await _runCertificateImport(
        () => _certificateService.importIdentityDocument(
          bytes: bytes,
          password: _certificatePassword.text,
          label: file.name,
          stagedCertificateBytes: _pemCertificateBytes,
          stagedCertificateName: _pemCertificateName,
          stagedPrivateKeyBytes: _pemPrivateKeyBytes,
        ),
      );
      if (!_isCurrentCertificateSelection(selection)) return;
      if (config == null) {
        if (_looksLikeCertificateBytes(bytes)) {
          _pemCertificateBytes = bytes;
          _pemCertificateName = file.name;
        } else if (_looksLikePrivateKeyBytes(bytes)) {
          _pemPrivateKeyBytes = bytes;
        }
        _pendingCertificateBytes = _pendingPasswordBytes ? bytes : null;
        _pendingCertificateName = _pendingPasswordBytes ? file.name : null;
        if (mounted) setState(() {});
      } else {
        _clearPendingCertificatePick();
        _pemCertificateBytes = null;
        _pemCertificateName = null;
        _pemPrivateKeyBytes = null;
      }
      if (_clientCertificate != null) return;
    }
  }

  void _clearPendingCertificatePick() {
    _certificateRetryTimer?.cancel();
    _pendingCertificateBytes = null;
    _pendingCertificateName = null;
    _pendingPasswordBytes = false;
  }

  void _onCertificatePasswordChanged() {
    if (!_pendingPasswordBytes && _pendingCertificateBytes == null) return;
    _certificateRetryTimer?.cancel();
    _certificateRetryTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      unawaited(_retryPendingCertificateImport());
    });
  }

  Future<void> _retryPendingCertificateImport() async {
    final bytes = _pendingCertificateBytes;
    final name = _pendingCertificateName;
    if (bytes == null || name == null) return;
    if (_certificatePassword.text.isEmpty) return;
    if (!mounted || !_useClientCertificate || _certificateBusy || _validating) {
      return;
    }
    final config = await _runCertificateImport(
      () => _certificateService.importIdentityDocument(
        bytes: bytes,
        password: _certificatePassword.text,
        label: name,
        stagedCertificateBytes: _pemCertificateBytes,
        stagedCertificateName: _pemCertificateName,
        stagedPrivateKeyBytes: _pemPrivateKeyBytes,
      ),
    );
    if (!mounted) return;
    if (config != null) {
      _clearPendingCertificatePick();
      _pemCertificateBytes = null;
      _pemCertificateName = null;
      _pemPrivateKeyBytes = null;
      if (_clientCertificate != null) setState(() {});
    }
  }

  static bool _looksLikePrivateKeyBytes(List<int> bytes) {
    try {
      return String.fromCharCodes(bytes).contains('PRIVATE KEY-----');
    } catch (_) {
      return false;
    }
  }

  static bool _looksLikeCertificateBytes(List<int> bytes) {
    if (bytes.length > 2 && bytes[0] == 0x30 && bytes[1] == 0x82) return false;
    try {
      return String.fromCharCodes(
        bytes,
      ).contains('-----BEGIN CERTIFICATE-----');
    } catch (_) {
      return false;
    }
  }

  Future<ClientCertificateConfig?> _runCertificateImport(
    Future<ClientCertificateConfig?> Function() import,
  ) => _certificateFileLease.run(
    () => _importCertificate(import, _certificateSelection),
  );

  Future<ClientCertificateConfig?> _importCertificate(
    Future<ClientCertificateConfig?> Function() import,
    int selection,
  ) async {
    if (!_isCurrentCertificateSelection(selection)) return null;
    _scheduleCertificateCleanup();
    setState(() {
      _importingCertificate = true;
      _error = null;
    });
    try {
      final config = await import();
      if (config == null) {
        if (mounted) setState(() => _importingCertificate = false);
        return null;
      }
      if (!_isCurrentCertificateSelection(selection)) {
        await _certificateService.discard(config);
        _certificateFileLease.releaseIdentity(config);
        return null;
      }
      final previous = _clientCertificate;
      if (previous != null) {
        await _certificateService.discard(previous);
        _certificateFileLease.releaseIdentity(previous);
      }
      if (!_isCurrentCertificateSelection(selection)) {
        await _certificateService.discard(config);
        _certificateFileLease.releaseIdentity(config);
        return null;
      }
      setState(() {
        _clientCertificate = config;
        _useClientCertificate = true;
        _certificateSaved = false;
        _pemCertificateBytes = null;
        _pemCertificateName = null;
        _pemPrivateKeyBytes = null;
        _pendingCertificateBytes = null;
        _pendingCertificateName = null;
        _pendingPasswordBytes = false;
        _importingCertificate = false;
      });
      return config;
    } on ClientCertificateImportException catch (e) {
      if (!mounted) return null;
      setState(() {
        _error = e.message;
        _pendingPasswordBytes = e.passwordRelated;
        _importingCertificate = false;
      });
      return null;
    } catch (_) {
      if (!mounted) return null;
      setState(() {
        _error = context.l10n.certificate_import_failed;
        _importingCertificate = false;
      });
      return null;
    }
  }

  void _removeClientCertificate() {
    _certificateSelection++;
    final previous = _clientCertificate;
    if (previous != null && !_certificateSaved) {
      unawaited(_certificateService.discard(previous));
      _certificateFileLease.releaseIdentity(previous);
    }
    setState(() {
      _clientCertificate = null;
      _useClientCertificate = false;
      _certificateSaved = false;
      _pemCertificateBytes = null;
      _pemCertificateName = null;
      _pemPrivateKeyBytes = null;
    });
    _clearPendingCertificatePick();
  }

  Future<void> _validateAndSave() =>
      _certificateFileLease.run(_validateAndSaveOwned);

  Future<void> _validateAndSaveOwned() async {
    final l10n = context.l10n;
    _scheduleCertificateCleanup();
    final label = _label.text.trim();
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    final apiKey = _apiKey.text.trim();
    final gatewayPrefix = _gatewayPrefix.text.trim();
    final dashboardPrefix = _dashboardPrefix.text.trim();

    if (label.isEmpty || host.isEmpty || (port != null && port <= 0)) return;
    if (_certificateBusy) return;
    final clientCertificate = _useClientCertificate ? _clientCertificate : null;
    if (_useClientCertificate && clientCertificate == null) {
      setState(() {
        _error = _pendingPasswordBytes
            ? context.l10n.enter_the_certificate_password_to_finish_loading_it
            : context.l10n.client_certificate_required;
      });
      return;
    }

    final parsedHeaders = parseRemoteHeadersBlock(_customHeaders.text);
    if (parsedHeaders.problems.isNotEmpty) {
      setState(() {
        _error = describeHeaderIssue(context.l10n, parsedHeaders.issues.first);
        _showDashboard = true;
      });
      return;
    }

    setState(() {
      _validating = true;
      _error = null;
    });

    try {
      final normalized = SavedConnection.normalizeHostAndPort(host, port);
      final baseUrl = SavedConnection(
        id: '',
        label: '',
        host: normalized.host,
        port: normalized.port,
        apiKey: '',
        useHttps: normalized.useHttps,
      ).baseUrl;
      final client = ApiClient(
        baseUrl: baseUrl,
        apiKey: apiKey,
        pathPrefix: gatewayPrefix,
        clientCertificate: clientCertificate,
        customHeaders: parsedHeaders.headers,
      );
      final ApiHealthCheckResult result;
      try {
        result = await client.checkHealth();
      } finally {
        client.close();
      }
      if (!mounted) return;
      if (!result.isHealthy) {
        setState(() {
          _error = localizedApiHealthMessage(
            l10n,
            result,
            apiKeyProvided: apiKey.isNotEmpty,
          );
          _validating = false;
        });
        return;
      }

      final dashPortText = _dashPort.text.trim();
      final dashUser = _dashUser.text.trim();
      final dashPass = _dashPass.text.trim();
      final desktopGatewayUrl = _desktopGatewayUrl.text.trim();
      final gatewayProfile = _gatewayProfile.text.trim();
      final deploymentToken = _deploymentToken.text.trim();
      if (gatewayProfile.contains('/') ||
          gatewayProfile.contains(RegExp(r'\s'))) {
        setState(() {
          _error =
              context.l10n.hermes_profile_must_be_a_plain_profile_name_such_as;
          _validating = false;
          _showDashboard = true;
        });
        return;
      }
      final dashPort = dashPortText.isEmpty ? null : int.tryParse(dashPortText);

      if (dashPortText.isNotEmpty ||
          dashUser.isNotEmpty ||
          dashPass.isNotEmpty ||
          deploymentToken.isNotEmpty ||
          desktopGatewayUrl.isNotEmpty ||
          dashboardPrefix.isNotEmpty ||
          _dashboardProxied) {
        final dashClient = DashboardClient.fromConnection(
          SavedConnection(
            id: '',
            label: '',
            host: normalized.host,
            port: normalized.port,
            apiKey: '',
            useHttps: normalized.useHttps,
            dashboardPortOverride: dashPort,
            dashboardPrefix: dashboardPrefix,
            dashboardProxied: _dashboardProxied,
            dashboardUsername: dashUser.isEmpty ? null : dashUser,
            dashboardPassword: dashPass.isEmpty ? null : dashPass,
            desktopGatewayUrl: desktopGatewayUrl,
            gatewayProfile: gatewayProfile,
            clientCertificate: clientCertificate,
            deploymentToken: deploymentToken.isEmpty ? null : deploymentToken,
            customHeaders: parsedHeaders.headers,
          ),
        );
        try {
          await dashClient.getModelInfo();
        } catch (_) {
          dashClient.close();
          if (!mounted) return;
          setState(() {
            _error = context
                .l10n
                .gateway_connected_but_the_dashboard_could_not_be_reached_or;
            _validating = false;
            _showDashboard = true;
          });
          return;
        }
        dashClient.close();
        if (!mounted) return;
      }

      var savedCertificate = clientCertificate;
      if (savedCertificate != null &&
          await _certificateService.isStaged(savedCertificate)) {
        savedCertificate = await _certificateService.commit(savedCertificate);
        _clientCertificate = savedCertificate;
      }

      await widget.onSave(
        label,
        host,
        port,
        apiKey,
        gatewayPrefix: gatewayPrefix,
        dashboardPrefix: dashboardPrefix,
        dashboardProxied: _dashboardProxied,
        desktopGatewayUrl: desktopGatewayUrl,
        dashboardPort: dashPort,
        dashboardUsername: dashUser.isEmpty ? null : dashUser,
        dashboardPassword: dashPass.isEmpty ? null : dashPass,
        gatewayProfile: gatewayProfile.isEmpty ? null : gatewayProfile,
        clientCertificate: savedCertificate,
        clearClientCertificate: savedCertificate == null,
        deploymentToken: deploymentToken.isEmpty ? null : deploymentToken,
        customHeaders: parsedHeaders.headers,
      );
      _certificateSaved = true;
      if (mounted) Navigator.pop(context);
    } on CredentialStorageException {
      if (!mounted) return;
      setState(() {
        _error = context.l10n.the_connection_could_not_be_stored_securely;
        _validating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = context.l10n.cannot_reach_check_the_host_and_port(
          host,
          port ?? '',
        );
        _validating = false;
      });
    }
  }

  void _scheduleCertificateCleanup() {
    _certificateCleanup ??= _certificateFileLease.whenClosed.then(
      (_) => _releaseCertificateFiles(),
    );
  }

  Future<void> _releaseCertificateFiles() async {
    try {
      final certificate = _clientCertificate;
      if (certificate != null) await _certificateService.discard(certificate);
    } catch (_) {}
    await widget.onCertificateFilesReleased();
  }

  @override
  void dispose() {
    _certificateSelection++;
    unawaited(_certificateFileLease.close());
    _certificateRetryTimer?.cancel();
    _certificatePassword.removeListener(_onCertificatePasswordChanged);
    _host.removeListener(_onHostChanged);
    _label.dispose();
    _host.dispose();
    _port.dispose();
    _apiKey.dispose();
    _gatewayPrefix.dispose();
    _dashboardPrefix.dispose();
    _dashPort.dispose();
    _dashUser.dispose();
    _dashPass.dispose();
    _desktopGatewayUrl.dispose();
    _gatewayProfile.dispose();
    _deploymentToken.dispose();
    _customHeaders.dispose();
    _certificatePassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isEditing
            ? context.l10n.edit_gateway_connection
            : context.l10n.add_gateway_connection,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            TextField(
              controller: _label,
              decoration: InputDecoration(labelText: context.l10n.label),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _host,
              decoration: InputDecoration(
                labelText: context.l10n.host,
                hintText: context.l10n.example_host_hint,
              ),
              keyboardType: TextInputType.text,
              autocorrect: false,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _port,
              decoration: InputDecoration(
                labelText: context.l10n.port,
                hintText:
                    context.l10n.leave_blank_for_default_8642_443_with_https,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKey,
              decoration: InputDecoration(
                labelText: context.l10n.api_key,
                hintText: context.l10n.api_server_key_from_hermes_env,
              ),
              obscureText: true,
            ),
            const SizedBox(height: 4),
            InkWell(
              onTap: _validating
                  ? null
                  : () => setState(() => _showDashboard = !_showDashboard),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      _showDashboard ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: HermesTokens.of(context).muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        context.l10n.custom_proxy_and_dashboard_details,
                        style: TextStyle(
                          color: HermesTokens.of(context).muted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showDashboard) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _gatewayPrefix,
                decoration: InputDecoration(
                  labelText: context.l10n.gateway_path_prefix,
                  hintText: context.l10n.example_profile_prefix_hint_full,
                ),
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dashboardPrefix,
                decoration: InputDecoration(
                  labelText: context.l10n.dashboard_path_prefix,
                  hintText: context.l10n.e_g_dashboard_proxy_path_before_api,
                ),
                autocorrect: false,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                value: _dashboardProxied,
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.dashboard_behind_proxy),
                subtitle: Text(
                  context.l10n.nginx_injects_auth_app_sends_clean_requests,
                ),
                onChanged: (v) => setState(() => _dashboardProxied = v),
              ),
              TextField(
                controller: _dashPort,
                decoration: InputDecoration(
                  labelText: context.l10n.dashboard_port,
                  hintText: context.l10n.leave_blank_for_default_9119,
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dashUser,
                decoration: InputDecoration(
                  labelText: context.l10n.dashboard_username_optional,
                ),
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dashPass,
                decoration: InputDecoration(
                  labelText: context.l10n.dashboard_password_optional,
                ),
                obscureText: true,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _desktopGatewayUrl,
                decoration: InputDecoration(
                  labelText: context.l10n.desktop_gateway_url_optional,
                  hintText: 'https://hermes-desktop.example.lan',
                  helperText: context
                      .l10n
                      .enables_file_attachments_through_the_desktop_remote_gateway,
                ),
                keyboardType: TextInputType.url,
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _gatewayProfile,
                decoration: InputDecoration(
                  labelText: context.l10n.hermes_profile_optional,
                  hintText: context.l10n.e_g_sol,
                  helperText: context
                      .l10n
                      .profile_this_connection_chats_as_when_the_dashboard_serves_several,
                  helperMaxLines: 3,
                ),
                autocorrect: false,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _deploymentToken,
                decoration: InputDecoration(
                  labelText: context.l10n.deployment_token_label,
                  hintText: context.l10n.deployment_token_hint,
                  helperText: context.l10n.deployment_token_helper,
                  helperMaxLines: 2,
                ),
                obscureText: true,
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('connection_custom_headers_field'),
                controller: _customHeaders,
                decoration: InputDecoration(
                  labelText: context.l10n.custom_headers_label,
                  hintText: context.l10n.custom_headers_hint,
                  helperText: context.l10n.custom_headers_helper,
                  helperMaxLines: 3,
                ),
                maxLines: 4,
                minLines: 2,
                autocorrect: false,
              ),
            ],
            if (widget.initialConnection case final tailnetConnection?)
              TailnetConnectionCard(
                connection: tailnetConnection,
                connectionManager: widget.connManager,
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  context.sharedL10n.tailnet_save_first,
                  key: const Key('tailnet_save_first'),
                ),
              ),
            if (_isHttpsInput || _useClientCertificate) ...[
              const Divider(height: 24),
              SwitchListTile(
                key: const Key('connection_client_certificate_toggle'),
                contentPadding: EdgeInsets.zero,
                value: _useClientCertificate,
                title: Text(context.l10n.client_certificate_mtls),
                subtitle: Text(
                  _isHttpsInput
                      ? context.l10n.client_certificate_mtls_description
                      : context.l10n.client_certificate_https_only,
                ),
                onChanged: _validating || _certificateBusy
                    ? null
                    : (value) {
                        final previous = _clientCertificate;
                        if (!value && previous != null && !_certificateSaved) {
                          unawaited(_certificateService.discard(previous));
                          _certificateFileLease.releaseIdentity(previous);
                        }
                        setState(() {
                          _useClientCertificate = value;
                          if (!value) {
                            _certificateSelection++;
                            _clearPendingCertificatePick();
                            _certificateSaved = false;
                            _clientCertificate = null;
                            _pemCertificateBytes = null;
                            _pemCertificateName = null;
                            _pemPrivateKeyBytes = null;
                          }
                        });
                      },
              ),
              if (_useClientCertificate) ...[
                if (_clientCertificate case final certificate?) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_user_outlined, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.l10n.client_certificate_loaded(
                                  certificate.label,
                                ),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const Key(
                              'connection_client_certificate_remove',
                            ),
                            onPressed: _validating || _certificateBusy
                                ? null
                                : _removeClientCertificate,
                            child: Text(context.l10n.remove_certificate),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('connection_client_certificate_pick'),
                      onPressed: _validating || _certificateBusy
                          ? null
                          : _pickCertificateIdentity,
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: Text(context.l10n.choose_certificate),
                    ),
                  ),
                  if (_pemCertificateName case final name?) Text(name),
                  if (_pendingPasswordBytes) ...[
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('connection_client_certificate_password'),
                      controller: _certificatePassword,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: context.l10n.certificate_password,
                        helperText:
                            context.l10n.this_certificate_is_password_protected,
                        helperMaxLines: 2,
                      ),
                      obscureText: true,
                      enabled: !_validating && !_certificateBusy,
                    ),
                  ],
                ],
                if (_certificateBusy) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ],
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _validating ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _validating || _certificateBusy ? null : _validateAndSave,
          child: _validating
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: HermesTokens.of(context).onSurface,
                  ),
                )
              : Text(
                  _isEditing ? context.l10n.save_changes : context.l10n.connect,
                ),
        ),
      ],
    );
  }
}
