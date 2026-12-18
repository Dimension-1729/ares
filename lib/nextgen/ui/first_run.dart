// First-run onboarding: welcome -> where Hermes runs -> (install on a
// computer over SSH, by command or QR | this phone | an existing server) ->
// Nous Portal sign-in -> first agent -> done.
//
// Modelled on the official Hermes Mobile flow (one decision per screen, sign
// in before settings, narrated waits, plain-language first agent), with what
// Ares adds: Hermes on this phone, and installing Hermes on a computer from
// the phone. Every connection still goes through NgConnectScreen /
// NgLocalRuntimeScreen, so sign-in and saving are unchanged.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/desktop/desktop_os.dart';
import '../../core/models/provider_oauth.dart';
import '../../core/screens/provider_oauth_screen.dart';
import '../../core/screens/whatsapp_qr_section.dart' show NgQrCodeView;
import '../../core/services/connection_manager.dart';
import '../../core/services/hermes_ssh_installer.dart';
import '../../core/services/lan_discovery_service.dart';
import '../../core/services/local_runtime_platform.dart';
import '../../core/services/managed_server_installer.dart';
import '../../core/services/ssh_host_key_trust.dart';
import '../../core/services/turn_notification_service.dart';
import '../../core/workspace/ssh_terminal_dialog.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'brand.dart';
import 'cloud_providers_page.dart';
import 'connect_screen.dart';
import 'local_runtime_screen.dart';
import 'provider_logos.dart';
import 'widgets.dart';

/// Set once first-run setup has finished or been bypassed. While it is unset
/// and nothing is saved, Ares opens on [NgFirstRunFlow].
const ngFirstRunDoneKey = 'ng_first_run_done';

const hermesInstallCommandPosix =
    'curl -fsSL https://hermesagent.com/install.sh | bash';
const hermesInstallCommandWindows =
    'iex (irm https://hermesagent.com/install.ps1)';
const hermesExposeCommand = 'hermes webapp --host 0.0.0.0';
const hermesInstallGuideUrl =
    'https://hermesagent.com/docs/getting-started/installation';
const nousPortalUrl = 'https://portal.nousresearch.com';
const hermesNousSignInCommand = 'hermes auth add nous';

/// Ports a freshly installed Hermes answers on: the gateway Webapp (current
/// Hermes) and the standalone dashboard (older Hermes).
const _discoveryExtraPorts = [9120];

/// Readable column on wide windows.
EdgeInsets _pagePadding(BuildContext context, {double top = 8}) {
  final width = MediaQuery.sizeOf(context).width;
  final side = math.max(24.0, (width - 600) / 2);
  return EdgeInsets.fromLTRB(side, top, side, 32);
}

const _soulHeading = '## Who you are';

/// Adds (or, on a second save, replaces) the first-run section of a SOUL,
/// keeping everything else the agent's SOUL says.
@visibleForTesting
String mergeFirstRunSoul(String soul, String name, String purpose) {
  final section =
      '$_soulHeading\n\nYour name is $name.'
      '${purpose.isEmpty ? '' : ' You mainly help with: $purpose'}\n';
  final start = soul.indexOf(_soulHeading);
  if (start < 0) {
    final kept = soul.trimRight();
    return kept.isEmpty ? section : '$kept\n\n$section';
  }
  final next = soul.indexOf('\n## ', start + _soulHeading.length);
  final before = soul.substring(0, start);
  final after = next < 0 ? '' : soul.substring(next + 1);
  return '$before$section${after.isEmpty ? '' : '\n$after'}';
}

/// The first screen of a fresh install.
class NgFirstRunFlow extends StatefulWidget {
  const NgFirstRunFlow({
    super.key,
    required this.connManager,
    required this.onConnected,
    this.localRuntime,
  });

  final ConnectionManager connManager;

  /// Called once setup is finished with the saved connection.
  final ValueChanged<SavedConnection> onConnected;
  final LocalRuntimeController? localRuntime;

  @override
  State<NgFirstRunFlow> createState() => _NgFirstRunFlowState();
}

class _NgFirstRunFlowState extends State<NgFirstRunFlow> {
  LocalRuntimeController get _local =>
      widget.localRuntime ?? LocalRuntimeController.instance;

  @override
  void initState() {
    super.initState();
    if (isAnyLocalRuntimeEnabled || widget.localRuntime != null) {
      unawaited(_local.refresh().catchError((Object _) {}));
    }
  }

  bool _finished = false;

  /// Hands the saved connection to the app. Never gated on this state still
  /// being mounted: a home rebuild must not strand the user on a setup page.
  void _finish(BuildContext from, SavedConnection saved) {
    if (_finished) return;
    _finished = true;
    final navigator = Navigator.of(from);
    final onConnected = widget.onConnected;
    unawaited(
      widget.connManager.prefs
          .setBool(ngFirstRunDoneKey, true)
          .catchError((Object _) => false),
    );
    navigator.popUntil((route) => route.isFirst);
    onConnected(saved);
  }

  /// A connection was saved: continue with Nous, first agent and done.
  void _afterConnect(BuildContext from, SavedConnection saved) {
    Navigator.of(from).push(
      MaterialPageRoute<void>(
        builder: (after) => NgFirstRunAfterConnect(
          connection: saved,
          onFinished: () => _finish(after, saved),
        ),
      ),
    );
  }

  void _openExisting(BuildContext from) {
    Navigator.of(from).push(
      MaterialPageRoute<void>(
        builder: (route) => NgConnectScreen(
          connManager: widget.connManager,
          firstRun: false,
          localRuntime: widget.localRuntime,
          onCancel: () => Navigator.of(route).pop(),
          // An existing Hermes is set up already: no Nous or first-agent
          // steps that could change it.
          onConnected: (saved) => _finish(route, saved),
        ),
      ),
    );
  }

  void _openWhere(BuildContext from) {
    Navigator.of(from).push(
      MaterialPageRoute<void>(
        builder: (route) => _NgWherePage(
          local: _local,
          onPhone: () => Navigator.of(route).push(
            MaterialPageRoute<void>(
              builder: (phone) => NgLocalRuntimeScreen(
                connManager: widget.connManager,
                controller: _local,
                onConnected: (saved) => _afterConnect(phone, saved),
              ),
            ),
          ),
          onComputer: () => Navigator.of(route).push(
            MaterialPageRoute<void>(
              builder: (install) => NgInstallHermesPage(
                onFound: (address, {username, password, fresh = true}) =>
                    Navigator.of(install).push(
                      MaterialPageRoute<void>(
                        builder: (connect) => NgConnectScreen(
                          connManager: widget.connManager,
                          firstRun: false,
                          initialAddress: address,
                          initialUsername: username,
                          initialPassword: password,
                          autoTestInitialAddress: true,
                          onCancel: () => Navigator.of(connect).pop(),
                          onConnected: (saved) => fresh
                              ? _afterConnect(connect, saved)
                              : _finish(connect, saved),
                        ),
                      ),
                    ),
              ),
            ),
          ),
          onServer: () => _openExisting(route),
        ),
      ),
    );
  }

  Widget _highlights(NgColors c) => Column(
    key: const ValueKey('ng-first-run-highlights'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (icon, text) in [
        (Icons.forum_outlined, ngL.ng_fr_highlight_chat),
        (Icons.devices_rounded, ngL.ng_fr_highlight_places),
        (Icons.auto_awesome_outlined, ngL.ng_fr_highlight_models),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                ),
                child: Icon(icon, size: 18, color: c.accentText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text, style: NgType.body.copyWith(color: c.text2)),
              ),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Scaffold(
      key: const ValueKey('ng-first-run-welcome'),
      backgroundColor: c.background,
      body: NgGlow(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: _pagePadding(context, top: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 56),
                // Brand at the optical centre of the free space (one part
                // above, two below); the buttons stay at the bottom.
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox.shrink(),
                    Column(
                      children: [
                        const NgSetupBrandHeader(
                          key: ValueKey('setup-brand-header'),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          ngL.ng_fr_tagline,
                          textAlign: TextAlign.center,
                          style: NgType.title.copyWith(color: c.text),
                        ),
                        const SizedBox(height: 28),
                        _highlights(c),
                      ],
                    ),
                    const SizedBox.shrink(),
                    Column(
                      children: [
                        const SizedBox(height: 32),
                        NgPrimaryButton(
                          key: const ValueKey('ng-first-run-start'),
                          label: ngL.ng_fr_get_started,
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => _openWhere(context),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const ValueKey('ng-first-run-existing'),
                          onPressed: () => _openExisting(context),
                          child: Text(ngL.ng_fr_existing),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          ngL.ng_fr_welcome_footnote,
                          textAlign: TextAlign.center,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NgWherePage extends StatelessWidget {
  const _NgWherePage({
    required this.local,
    required this.onPhone,
    required this.onComputer,
    required this.onServer,
  });

  final LocalRuntimeController local;
  final VoidCallback onPhone;
  final VoidCallback onComputer;
  final VoidCallback onServer;

  Widget _option(
    NgColors c, {
    required Key key,
    required IconData icon,
    required String title,
    required String body,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: NgCard(
      key: key,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(NgRadii.md),
            ),
            child: Icon(icon, color: c.accentText),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: NgType.heading.copyWith(color: c.text)),
                const SizedBox(height: 3),
                Text(body, style: NgType.bodySmall.copyWith(color: c.text2)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.text3),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Scaffold(
      key: const ValueKey('ng-first-run-where'),
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: NgGlow(
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: local,
            builder: (context, _) => ListView(
              padding: _pagePadding(context),
              children: [
                Text(
                  ngL.ng_fr_where_title,
                  style: NgType.display.copyWith(color: c.text),
                ),
                const SizedBox(height: 10),
                Text(
                  ngL.ng_fr_where_body,
                  style: NgType.body.copyWith(color: c.text2),
                ),
                const SizedBox(height: 28),
                if (local.isSupported && !local.capabilities.desktopHost)
                  _option(
                    c,
                    key: const ValueKey('ng-first-run-where-phone'),
                    icon: Icons.phone_android_rounded,
                    title: ngL.ng_fr_where_phone,
                    body: ngL.ng_fr_where_phone_body,
                    onTap: onPhone,
                  ),
                _option(
                  c,
                  key: const ValueKey('ng-first-run-where-computer'),
                  icon: Icons.computer_rounded,
                  title: ngL.ng_fr_where_computer,
                  body: ngL.ng_fr_where_computer_body,
                  onTap: onComputer,
                ),
                _option(
                  c,
                  key: const ValueKey('ng-first-run-where-server'),
                  icon: Icons.dns_rounded,
                  title: ngL.ng_fr_where_server,
                  body: ngL.ng_fr_where_server_body,
                  onTap: onServer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [fresh] is false for a Hermes that was already installed: Ares then
/// skips the setup steps that would change it.
typedef NgInstallFound =
    void Function(
      Uri address, {
      String? username,
      String? password,
      bool fresh,
    });

enum _InstallTab { ssh, command, qr }

/// Install Hermes on a computer: over SSH from Ares, by command, or by QR.
class NgInstallHermesPage extends StatefulWidget {
  const NgInstallHermesPage({
    super.key,
    required this.onFound,
    this.installer,
    this.hostKeyResolver,
    this.promptLogin,
    this.discover,
  });

  final NgInstallFound onFound;
  @visibleForTesting
  final HermesSshInstaller? installer;
  @visibleForTesting
  final HostKeyResolver? hostKeyResolver;
  @visibleForTesting
  final Future<SshLogin?> Function(BuildContext context)? promptLogin;

  /// One network sweep; defaults to dashboards on 9119 and 9120.
  @visibleForTesting
  final Future<List<DiscoveredHermesServer>> Function()? discover;

  @override
  State<NgInstallHermesPage> createState() => _NgInstallHermesPageState();
}

class _NgInstallHermesPageState extends State<NgInstallHermesPage> {
  late HermesSshInstaller _installer = _newInstaller();
  _InstallTab _tab = _InstallTab.ssh;
  bool _prompting = false;
  int _installRun = 0;
  LanDiscoveryService? _discovery;

  HermesSshInstaller _newInstaller() =>
      widget.installer ?? HermesSshInstaller(isCurrent: () => mounted);
  bool _windows = false;

  // SSH install state.
  bool _installing = false;
  HermesInstallStep? _step;
  String? _error;
  String? _doneHost;
  HermesInstallResult? _result;
  String? _lastHost, _lastUser, _lastPin;
  int? _lastPort;

  // Network search state.
  bool _searching = false;
  List<DiscoveredHermesServer> _found = const [];
  int _searchGeneration = 0;
  Timer? _searchTimer;

  late final QrImage _qr = QrImage(
    QrCode.fromData(
      data: hermesInstallGuideUrl,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ),
  );

  @override
  void dispose() {
    _stopSearch();
    _installer.close();
    super.dispose();
  }

  void _stopSearch() {
    _searchTimer?.cancel();
    _searchTimer = null;
    _searchGeneration++;
    _discovery?.cancel();
    _discovery = null;
    _searching = false;
  }

  void _setTab(_InstallTab tab) {
    if (tab == _InstallTab.ssh) _stopSearch();
    setState(() => _tab = tab);
    if (tab != _InstallTab.ssh && !_searching && _found.isEmpty) {
      unawaited(_search());
    }
  }

  /// Stops a running SSH install (closes the connection) and resets.
  void _cancelInstall() {
    _installRun++;
    _installer.close();
    _installer = _newInstaller();
    setState(() {
      _installing = false;
      _step = null;
      _error = null;
    });
  }

  Future<void> _search() async {
    final generation = ++_searchGeneration;
    _searchTimer?.cancel();
    _discovery?.cancel();
    setState(() => _searching = true);
    List<DiscoveredHermesServer> found;
    try {
      final discover = widget.discover;
      if (discover != null) {
        found = await discover();
      } else {
        final service = LanDiscoveryService.dashboards(
          extraPorts: _discoveryExtraPorts,
        );
        _discovery = service;
        found = await service.discover();
      }
    } catch (_) {
      found = const [];
    }
    if (!mounted || generation != _searchGeneration) return;
    _discovery = null;
    setState(() {
      _searching = false;
      _found = found;
    });
    // Keep looking quietly while the user runs the command, only while this
    // page is the one on screen.
    if (found.isEmpty && _tab != _InstallTab.ssh) {
      _searchTimer = Timer(const Duration(seconds: 8), () {
        if (mounted &&
            _tab != _InstallTab.ssh &&
            (ModalRoute.of(context)?.isCurrent ?? true)) {
          unawaited(_search());
        }
      });
    }
  }

  Future<String?> _hostKey(SshLogin login) async {
    final host = login.host.trim();
    final manual = login.pin.trim();
    if (manual.isNotEmpty || host.isEmpty) return manual;
    final resolver = widget.hostKeyResolver ?? const HostKeyResolver();
    final result = await resolver.resolve(
      host: host,
      port: login.port,
      manualFingerprint: '',
    );
    if (!mounted) return null;
    switch (result) {
      case HostKeyTrusted(:final fingerprint):
        return fingerprint;
      case HostKeyUnreachable():
        _fail(ngL.ng_boosterhost_err_unreachable);
        return null;
      case HostKeyMismatch():
        _fail(ngL.ng_boosterhost_err_host_key);
        return null;
      case HostKeyNeedsConfirmation(:final fingerprint):
        final trusted = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            key: const Key('ng-first-run-trust-key'),
            title: Text(ngL.maintenance_ux_trust_title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ngL.maintenance_ux_trust_body(host)),
                  const SizedBox(height: 10),
                  SelectableText(
                    fingerprint,
                    textDirection: TextDirection.ltr,
                    style: NgType.code,
                  ),
                  const SizedBox(height: 10),
                  Text(ngL.maintenance_ux_trust_note),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(ngL.ng_cancel),
              ),
              FilledButton(
                key: const Key('ng-first-run-trust-key-accept'),
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(ngL.maintenance_ux_trust_accept),
              ),
            ],
          ),
        );
        if (trusted != true || !mounted) return null;
        await resolver.store.remember(host, login.port, fingerprint);
        return fingerprint;
    }
  }

  void _fail(String text) {
    if (!mounted) return;
    setState(() {
      _error = text;
      _installing = false;
      _step = null;
    });
  }

  String _reasonText(String reason) => switch (reason) {
    'unsupported_os' => ngL.ng_fr_err_unsupported_os,
    'no_git' => ngL.ng_fr_err_no_git,
    'no_curl' || 'no_bash' => ngL.ng_fr_err_no_curl,
    'download_failed' => ngL.ng_fr_err_download,
    'missing_system_library' => ngL.ng_fr_err_library,
    'install_failed' || 'not_found_after_install' => ngL.ng_fr_err_install,
    'not_listening' || 'webapp_failed' => ngL.ng_fr_err_listen,
    'existing_not_reachable' => ngL.ng_fr_err_existing_unreachable,
    _ => ngL.ng_fr_err_generic,
  };

  Future<void> _installOverSsh() async {
    if (_installing || _prompting) return;
    _prompting = true;
    final SshLogin? login;
    try {
      login = widget.promptLogin != null
          ? await widget.promptLogin!(context)
          : await showDialog<SshLogin>(
              context: context,
              builder: (_) => SshTerminalDialog(
                title: ngL.ng_fr_ssh_button,
                body: ngL.ng_fr_ssh_dialog_body,
                initialHost: _lastHost,
                initialPort: _lastPort ?? 22,
                initialUser: _lastUser,
                initialPin: _lastPin,
                fingerprintOptional: true,
                hostHelperText: ngL.ng_fr_ssh_host_helper,
              ),
            );
    } finally {
      _prompting = false;
    }
    if (login == null || !mounted || _installing) return;
    final hostName = login.host.trim();
    final port = login.port > 0 ? login.port : 22;
    final user = login.user.trim();
    _lastHost = hostName;
    _lastPort = port;
    _lastUser = user;
    if (login.pin.trim().isNotEmpty) _lastPin = login.pin.trim();
    // Check the details before touching the network or remembering a key.
    try {
      ManagedServerHost(hostName, port, user, 'SHA256:${'A' * 43}').validate();
    } on FormatException {
      _fail(ngL.ng_boosterhost_err_details);
      return;
    }
    if (login.password.isEmpty || port > 65535) {
      _fail(ngL.ng_boosterhost_err_details);
      return;
    }
    final run = ++_installRun;
    bool current() => mounted && run == _installRun;
    setState(() {
      _installing = true;
      _error = null;
      _doneHost = null;
      _result = null;
      _step = HermesInstallStep.connecting;
    });
    try {
      final pin = await _hostKey((
        host: hostName,
        port: port,
        user: user,
        pin: login.pin,
        password: '',
      ));
      if (!current()) return;
      if (pin == null) {
        if (_error == null) {
          setState(() {
            _installing = false;
            _step = null;
          });
        }
        return;
      }
      final host = ManagedServerHost(hostName, port, user, pin);
      try {
        host.validate();
      } on FormatException {
        _fail(ngL.ng_boosterhost_err_details);
        return;
      }
      final result = await _installer.run(
        host,
        login.password,
        onStep: (step) {
          if (current()) setState(() => _step = step);
        },
      );
      if (!current()) return;
      setState(() {
        _installing = false;
        _step = null;
        _result = result;
        _doneHost = host.host;
      });
    } on HermesInstallException catch (e) {
      if (current()) _fail(_reasonText(e.reason));
    } on FormatException catch (e) {
      if (!current()) return;
      _fail(
        e.message == 'invalid_ssh_identity' ||
                e.message == 'missing_ssh_credential'
            ? ngL.ng_boosterhost_err_details
            : ngL.ng_boosterhost_err_receipt,
      );
    } on StateError {
      // Cancelled or the page closed: _cancelInstall already reset state.
      if (current()) {
        setState(() {
          _installing = false;
          _step = null;
        });
      }
    } catch (_) {
      if (current()) _fail(ngL.ng_boosterhost_err_connect);
    }
  }

  void _connectInstalled() {
    final result = _result;
    final host = _doneHost;
    if (result == null || host == null) return;
    widget.onFound(
      Uri(scheme: 'http', host: host, port: result.port),
      username: result.username,
      password: result.password,
      fresh: !result.alreadyInstalled,
    );
  }

  Widget _codeBox(NgColors c, String text, Key key) => InkWell(
    key: key,
    borderRadius: BorderRadius.circular(NgRadii.md),
    onTap: () {
      unawaited(Clipboard.setData(ClipboardData(text: text)));
      ngToast(context, ngL.ng_copied);
    },
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(NgRadii.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              textDirection: TextDirection.ltr,
              style: NgType.code.copyWith(color: c.text),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.copy_rounded, size: 18, color: c.text3),
        ],
      ),
    ),
  );

  Widget _stepRow(NgColors c, HermesInstallStep step, String label) {
    final current = _step;
    final order = HermesInstallStep.values;
    final done =
        current != null && order.indexOf(step) < order.indexOf(current);
    final active = current == step;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: done
                ? Icon(Icons.check_circle_rounded, size: 20, color: c.success)
                : active
                ? CircularProgressIndicator(strokeWidth: 2, color: c.accent)
                : Icon(
                    Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: c.text3,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: NgType.body.copyWith(
                color: active || done ? c.text : c.text3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _sshTab(NgColors c) {
    final result = _result;
    return [
      Text(ngL.ng_fr_ssh_body, style: NgType.body.copyWith(color: c.text2)),
      const SizedBox(height: 20),
      if (_installing) ...[
        NgCard(
          key: const ValueKey('ng-first-run-ssh-progress'),
          child: Column(
            children: [
              _stepRow(
                c,
                HermesInstallStep.connecting,
                ngL.ng_fr_step_connecting,
              ),
              _stepRow(c, HermesInstallStep.checking, ngL.ng_fr_step_checking),
              _stepRow(
                c,
                HermesInstallStep.installing,
                ngL.ng_fr_step_installing,
              ),
              _stepRow(c, HermesInstallStep.signIn, ngL.ng_fr_step_sign_in),
              _stepRow(c, HermesInstallStep.opening, ngL.ng_fr_step_opening),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            key: const ValueKey('ng-first-run-ssh-cancel'),
            onPressed: _cancelInstall,
            child: Text(ngL.ng_cancel),
          ),
        ),
      ] else if (result != null) ...[
        NgCard(
          key: const ValueKey('ng-first-run-ssh-done'),
          color: c.successSoft,
          borderColor: c.success.withValues(alpha: 0.4),
          child: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: c.success),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  result.alreadyInstalled
                      ? ngL.ng_fr_ssh_existing(_doneHost ?? '')
                      : ngL.ng_fr_ssh_done(_doneHost ?? ''),
                  style: NgType.body.copyWith(color: c.text),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        NgPrimaryButton(
          key: const ValueKey('ng-first-run-ssh-connect'),
          label: ngL.ng_fr_ssh_connect,
          icon: Icons.link_rounded,
          onPressed: _connectInstalled,
        ),
      ] else ...[
        if (_error != null) ...[
          NgCard(
            key: const ValueKey('ng-first-run-ssh-error'),
            color: c.warningSoft,
            borderColor: c.warning.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_error!, style: NgType.body.copyWith(color: c.text)),
                const SizedBox(height: 6),
                Text(
                  ngL.ng_fr_ssh_log,
                  style: NgType.caption.copyWith(color: c.text2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        NgPrimaryButton(
          key: const ValueKey('ng-first-run-ssh-install'),
          label: ngL.ng_fr_ssh_button,
          icon: Icons.download_rounded,
          onPressed: _installOverSsh,
        ),
      ],
      if (result == null) ...[
        const SizedBox(height: 20),
        NgCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.laptop_mac_rounded, size: 18, color: c.text2),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ngL.ng_fr_ssh_mac,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.terminal_rounded, size: 18, color: c.text2),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ngL.ng_fr_ssh_linux,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _commandTab(NgColors c) {
    final install = _windows
        ? hermesInstallCommandWindows
        : hermesInstallCommandPosix;
    return [
      NgSegmented<bool>(
        values: const [false, true],
        selected: _windows,
        labelOf: (w) => w ? ngL.ng_fr_cmd_windows : ngL.ng_fr_cmd_posix,
        onChanged: (w) => setState(() => _windows = w),
      ),
      const SizedBox(height: 18),
      Text(
        _windows
            ? ngL.ng_fr_cmd_step1_powershell
            : ngL.ng_fr_cmd_step1_terminal,
        style: NgType.label.copyWith(color: c.text2),
      ),
      const SizedBox(height: 8),
      _codeBox(c, install, const ValueKey('ng-first-run-install-command')),
      const SizedBox(height: 16),
      Text(ngL.ng_fr_cmd_step2, style: NgType.label.copyWith(color: c.text2)),
      const SizedBox(height: 8),
      _codeBox(
        c,
        hermesExposeCommand,
        const ValueKey('ng-first-run-expose-command'),
      ),
      const SizedBox(height: 16),
      Text(ngL.ng_fr_cmd_step3, style: NgType.label.copyWith(color: c.text2)),
      const SizedBox(height: 16),
      NgSecondaryButton(
        key: const ValueKey('ng-first-run-share'),
        label: isDesktopOs ? ngL.ng_copy : ngL.ng_fr_cmd_share,
        icon: isDesktopOs ? Icons.copy_rounded : Icons.ios_share_rounded,
        onPressed: () {
          final text = ngL.ng_fr_share_text(
            install,
            hermesExposeCommand,
            hermesInstallGuideUrl,
          );
          if (isDesktopOs) {
            // Desktop runners have no phone share sheet. Copy the same text.
            unawaited(Clipboard.setData(ClipboardData(text: text)));
            ngToast(context, ngL.ng_copied);
          } else {
            unawaited(SharePlus.instance.share(ShareParams(text: text)));
          }
        },
      ),
    ];
  }

  List<Widget> _qrTab(NgColors c) => [
    Center(
      child: NgQrCodeView(
        key: const ValueKey('ng-first-run-qr'),
        image: _qr,
        semanticLabel: hermesInstallGuideUrl,
      ),
    ),
    const SizedBox(height: 14),
    Text(
      ngL.ng_fr_qr_body,
      textAlign: TextAlign.center,
      style: NgType.body.copyWith(color: c.text2),
    ),
    const SizedBox(height: 6),
    Center(
      child: TextButton(
        onPressed: () => unawaited(
          Clipboard.setData(const ClipboardData(text: hermesInstallGuideUrl)),
        ),
        child: Text(
          hermesInstallGuideUrl.replaceFirst('https://', ''),
          textDirection: TextDirection.ltr,
          style: NgType.caption.copyWith(color: c.accentText),
        ),
      ),
    ),
  ];

  Widget _searchCard(NgColors c) => NgCard(
    key: const ValueKey('ng-first-run-search'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (_searching)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.accent,
                ),
              )
            else
              Icon(Icons.wifi_find_rounded, size: 20, color: c.text2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _found.isEmpty ? ngL.ng_fr_searching : ngL.ng_fr_found,
                style: NgType.label.copyWith(color: c.text),
              ),
            ),
            if (!_searching)
              TextButton(
                onPressed: () => unawaited(_search()),
                child: Text(ngL.ng_fr_search_again),
              ),
          ],
        ),
        for (final server in _found)
          NgRow(
            key: ValueKey('ng-first-run-found-${server.displayName}'),
            icon: Icons.dns_rounded,
            title: server.label,
            subtitle: server.displayName,
            onTap: () => widget.onFound(Uri.parse(server.connectionUrl)),
          ),
        if (_found.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            ngL.ng_fr_not_found_hint,
            style: NgType.caption.copyWith(color: c.text3),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return PopScope(
      canPop: !_installing,
      child: Scaffold(
        key: const ValueKey('ng-first-run-install'),
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
        body: NgGlow(
          child: SafeArea(
            top: false,
            child: ListView(
              padding: _pagePadding(context),
              children: [
                Text(
                  ngL.ng_fr_install_title,
                  style: NgType.display.copyWith(color: c.text),
                ),
                const SizedBox(height: 18),
                IgnorePointer(
                  ignoring: _installing,
                  child: NgSegmented<_InstallTab>(
                    values: _InstallTab.values,
                    selected: _tab,
                    labelOf: (t) => switch (t) {
                      _InstallTab.ssh => ngL.ng_fr_tab_ssh,
                      _InstallTab.command => ngL.ng_fr_tab_command,
                      _InstallTab.qr => ngL.ng_fr_tab_qr,
                    },
                    onChanged: _setTab,
                  ),
                ),
                const SizedBox(height: 20),
                ...switch (_tab) {
                  _InstallTab.ssh => _sshTab(c),
                  _InstallTab.command => _commandTab(c),
                  _InstallTab.qr => _qrTab(c),
                },
                if (_tab != _InstallTab.ssh) ...[
                  const SizedBox(height: 20),
                  _searchCard(c),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _AfterStep { nous, agent, done }

/// Nous Portal sign-in, the first agent, then done. One route.
class NgFirstRunAfterConnect extends StatefulWidget {
  const NgFirstRunAfterConnect({
    super.key,
    required this.connection,
    required this.onFinished,
    this.client,
    this.openUrl,
    this.notifications,
  });

  final SavedConnection connection;
  final VoidCallback onFinished;
  @visibleForTesting
  final DashboardClient? client;
  @visibleForTesting
  final Future<bool> Function(Uri url)? openUrl;
  @visibleForTesting
  final TurnNotificationService? notifications;

  @override
  State<NgFirstRunAfterConnect> createState() => _NgFirstRunAfterConnectState();
}

class _NgFirstRunAfterConnectState extends State<NgFirstRunAfterConnect> {
  late final DashboardClient _client =
      widget.client ?? DashboardClient.fromConnection(widget.connection);
  late final bool _ownsClient = widget.client == null;
  _AfterStep _step = _AfterStep.nous;
  bool? _nousSignedIn;
  bool _checkingNous = false;
  final _name = TextEditingController(text: 'Hermes');
  final _purpose = TextEditingController();
  bool _saving = false;
  String? _agentError;
  bool? _notificationsOn;

  TurnNotificationService get _notifications =>
      widget.notifications ?? TurnNotificationService.shared;

  @override
  void initState() {
    super.initState();
    unawaited(_checkNous());
  }

  @override
  void dispose() {
    _name.dispose();
    _purpose.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  /// Ares only runs provider sign-in over HTTPS or on this device.
  bool get _signInOnComputer => _client.providerOAuthUnavailableReason != null;

  String get _profile {
    final p = widget.connection.gatewayProfile?.trim();
    return p == null || p.isEmpty ? 'default' : p;
  }

  int _nousGeneration = 0;

  Future<void> _checkNous() async {
    final generation = ++_nousGeneration;
    setState(() => _checkingNous = true);
    bool? signedIn;
    try {
      if (_client.providerOAuthUnavailableReason == null) {
        final data = await _client.getProviderOAuthCatalog();
        final rows = data['providers'];
        if (rows is List) {
          for (final row in rows) {
            if (row is Map) {
              final p = OAuthProvider.fromJson(Map<String, dynamic>.from(row));
              if (p.id == 'nous') signedIn = p.loggedIn;
            }
          }
        }
      }
    } catch (_) {
      signedIn = null;
    }
    if (signedIn == null) {
      // Read-only Portal status: reachable where provider sign-in is not
      // (plain HTTP), and after a sign-in done on the computer itself.
      try {
        final portal = await _client.getPortal();
        final loggedIn = portal['logged_in'];
        if (loggedIn is bool) signedIn = loggedIn;
      } catch (_) {}
    }
    if (!mounted || generation != _nousGeneration) return;
    setState(() {
      _checkingNous = false;
      _nousSignedIn = signedIn;
    });
  }

  Future<void> _signInNous() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProviderOAuthScreen(
          connection: widget.connection,
          dashboardClient: _client,
          autoStartProviderId: 'nous',
        ),
      ),
    );
    if (mounted) await _checkNous();
  }

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    final open =
        widget.openUrl ??
        (u) => launchUrl(u, mode: LaunchMode.externalApplication);
    try {
      await open(uri);
    } catch (_) {}
  }

  Future<void> _saveAgent() async {
    if (_saving) return;
    final name = _name.text.trim().isEmpty ? 'Hermes' : _name.text.trim();
    final purpose = _purpose.text.trim();
    setState(() {
      _saving = true;
      _agentError = null;
    });
    var failed = false;
    final profile = Uri.encodeComponent(_profile);
    try {
      if (_profile == 'default' && name != 'Hermes') {
        // Core keeps the default profile's folder and records the new name
        // as its display name only.
        final r = await _client.apiRequest(
          'PATCH',
          'profiles/$profile',
          body: {'new_name': name},
        );
        if (r.statusCode >= 300) failed = true;
      }
      if (purpose.isNotEmpty) {
        final r = await _client.apiRequest(
          'PUT',
          'profiles/$profile/description',
          body: {'description': purpose},
        );
        if (r.statusCode >= 300) failed = true;
      }
      if (purpose.isNotEmpty || name != 'Hermes') {
        // Add to the agent's SOUL rather than replace what is there.
        final current = await _client.apiRequest(
          'GET',
          'profiles/$profile/soul',
        );
        // Only a missing SOUL counts as empty: any other failed read must
        // never lead to overwriting the agent's existing SOUL.
        String? soul;
        if (current.statusCode == 404) {
          soul = '';
        } else if (current.statusCode < 300) {
          final decoded = jsonDecode(current.body);
          if (decoded is String) soul = decoded;
          if (decoded is Map && decoded['content'] is String) {
            soul = decoded['content'] as String;
          }
        }
        if (soul == null) {
          failed = true;
        } else {
          final r = await _client.apiRequest(
            'PUT',
            'profiles/$profile/soul',
            body: {'content': mergeFirstRunSoul(soul, name, purpose)},
          );
          if (r.statusCode >= 300) failed = true;
        }
      }
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _agentError = failed ? ngL.ng_fr_agent_failed : null;
      if (!failed) _step = _AfterStep.done;
    });
    if (!failed) unawaited(_readNotifications());
  }

  Future<void> _readNotifications() async {
    bool? on;
    try {
      await _notifications.ensureInitialized();
      on = _notifications.permissionGranted;
    } catch (_) {
      on = false;
    }
    if (mounted) setState(() => _notificationsOn = on);
  }

  Future<void> _allowNotifications() async {
    bool on;
    try {
      await _notifications.ensureInitialized(requestPermission: true);
      on = _notifications.permissionGranted;
    } catch (_) {
      on = false;
    }
    if (mounted) setState(() => _notificationsOn = on);
  }

  void _back() {
    switch (_step) {
      case _AfterStep.nous:
        break;
      case _AfterStep.agent:
        setState(() => _step = _AfterStep.nous);
      case _AfterStep.done:
        setState(() => _step = _AfterStep.agent);
    }
  }

  Widget _dots(NgColors c) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final s in _AfterStep.values)
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: s == _step ? 22 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: s == _step ? c.accent : c.strokeStrong,
            borderRadius: BorderRadius.circular(NgRadii.full),
          ),
        ),
    ],
  );

  List<Widget> _nous(NgColors c) => [
    Center(
      child: Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.well,
          borderRadius: BorderRadius.circular(NgRadii.lg),
          border: Border.all(color: c.strokeStrong),
        ),
        // The shared provider logo tints the white Nous art with the theme's
        // text colour, so it reads in light and dark.
        child: const NgProviderLogo(provider: 'nous', size: 44),
      ),
    ),
    const SizedBox(height: 20),
    Text(
      ngL.ng_fr_nous_title,
      textAlign: TextAlign.center,
      style: NgType.display.copyWith(color: c.text),
    ),
    const SizedBox(height: 10),
    Text(
      ngL.ng_fr_nous_body,
      textAlign: TextAlign.center,
      style: NgType.body.copyWith(color: c.text2),
    ),
    const SizedBox(height: 24),
    if (_checkingNous && _nousSignedIn == null)
      Center(
        child: Text(
          ngL.ng_fr_nous_checking,
          style: NgType.caption.copyWith(color: c.text3),
        ),
      )
    else if (_nousSignedIn == true)
      NgCard(
        key: const ValueKey('ng-first-run-nous-done'),
        color: c.successSoft,
        borderColor: c.success.withValues(alpha: 0.4),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: c.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                ngL.ng_fr_nous_done,
                style: NgType.label.copyWith(color: c.text),
              ),
            ),
          ],
        ),
      ),
    const SizedBox(height: 16),
    if (_nousSignedIn == true)
      NgPrimaryButton(
        key: const ValueKey('ng-first-run-nous-continue'),
        label: ngL.ng_continue,
        onPressed: () => setState(() => _step = _AfterStep.agent),
      )
    else if (_signInOnComputer) ...[
      // Provider sign-in only travels over HTTPS or loopback; a computer on
      // the home Wi-Fi is plain HTTP, so the sign-in runs on it instead.
      NgCard(
        key: const ValueKey('ng-first-run-nous-on-computer'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ngL.ng_fr_nous_on_computer,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(NgRadii.md),
              onTap: () {
                unawaited(
                  Clipboard.setData(
                    const ClipboardData(text: hermesNousSignInCommand),
                  ),
                );
                ngToast(context, ngL.ng_copied);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                decoration: BoxDecoration(
                  color: c.well,
                  borderRadius: BorderRadius.circular(NgRadii.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        hermesNousSignInCommand,
                        textDirection: TextDirection.ltr,
                        style: NgType.code.copyWith(color: c.text),
                      ),
                    ),
                    Icon(Icons.copy_rounded, size: 18, color: c.text3),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      NgPrimaryButton(
        key: const ValueKey('ng-first-run-nous-check'),
        label: ngL.ng_fr_nous_check_again,
        icon: Icons.refresh_rounded,
        busy: _checkingNous,
        onPressed: () => unawaited(_checkNous()),
      ),
    ] else
      NgPrimaryButton(
        key: const ValueKey('ng-first-run-nous-sign-in'),
        label: ngL.ng_fr_nous_sign_in,
        icon: Icons.login_rounded,
        onPressed: () => unawaited(_signInNous()),
      ),
    const SizedBox(height: 10),
    NgSecondaryButton(
      key: const ValueKey('ng-first-run-nous-plans'),
      label: ngL.ng_fr_nous_plans,
      icon: Icons.open_in_new_rounded,
      onPressed: () => unawaited(_open(nousPortalUrl)),
    ),
    const SizedBox(height: 6),
    Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          key: const ValueKey('ng-first-run-nous-other'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NgCloudProvidersPage(
                connection: widget.connection,
                client: _client,
              ),
            ),
          ),
          child: Text(ngL.ng_fr_nous_other),
        ),
        if (_nousSignedIn != true)
          TextButton(
            key: const ValueKey('ng-first-run-nous-skip'),
            onPressed: () => setState(() => _step = _AfterStep.agent),
            child: Text(ngL.ng_onboarding_cloud_skip),
          ),
      ],
    ),
  ];

  List<Widget> _agent(NgColors c) {
    final chips = [
      ngL.ng_fr_agent_chip_research,
      ngL.ng_fr_agent_chip_coding,
      ngL.ng_fr_agent_chip_planning,
      ngL.ng_fr_agent_chip_writing,
      ngL.ng_fr_agent_chip_home,
    ];
    return [
      Text(
        ngL.ng_fr_agent_title,
        style: NgType.display.copyWith(color: c.text),
      ),
      const SizedBox(height: 22),
      NgField(
        key: const ValueKey('ng-first-run-agent-name'),
        controller: _name,
        label: ngL.ng_fr_agent_name,
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 16),
      NgField(
        key: const ValueKey('ng-first-run-agent-purpose'),
        controller: _purpose,
        label: ngL.ng_fr_agent_purpose,
        hint: ngL.ng_fr_agent_hint,
        minLines: 3,
        maxLines: 6,
        keyboardType: TextInputType.multiline,
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final chip in chips)
            NgPill(
              chip,
              icon: Icons.add_rounded,
              onTap: () {
                final text = _purpose.text.trim();
                if (text.toLowerCase().contains(chip.toLowerCase())) return;
                _purpose.text = text.isEmpty ? chip : '$text, $chip';
                _purpose.selection = TextSelection.collapsed(
                  offset: _purpose.text.length,
                );
              },
            ),
        ],
      ),
      if (_agentError != null) ...[
        const SizedBox(height: 14),
        Text(
          _agentError!,
          key: const ValueKey('ng-first-run-agent-error'),
          style: NgType.bodySmall.copyWith(color: c.warning),
        ),
      ],
      const SizedBox(height: 24),
      NgPrimaryButton(
        key: const ValueKey('ng-first-run-agent-save'),
        label: ngL.ng_fr_agent_save,
        busy: _saving,
        onPressed: _saveAgent,
      ),
      if (_agentError != null)
        Center(
          child: TextButton(
            key: const ValueKey('ng-first-run-agent-skip'),
            onPressed: () {
              setState(() => _step = _AfterStep.done);
              unawaited(_readNotifications());
            },
            child: Text(ngL.ng_onboarding_cloud_skip),
          ),
        ),
    ];
  }

  List<Widget> _done(NgColors c) {
    final name = _name.text.trim().isEmpty ? 'Hermes' : _name.text.trim();
    return [
      const SizedBox(height: 12),
      const Center(child: NgBrandLogo(size: 96)),
      const SizedBox(height: 24),
      Text(
        ngL.ng_fr_done_title,
        textAlign: TextAlign.center,
        style: NgType.display.copyWith(color: c.text),
      ),
      const SizedBox(height: 10),
      Text(
        ngL.ng_fr_done_body(name),
        textAlign: TextAlign.center,
        style: NgType.body.copyWith(color: c.text2),
      ),
      const SizedBox(height: 28),
      if (_notificationsOn != null)
        NgCard(
          child: _notificationsOn == true
              ? Row(
                  key: const ValueKey('ng-first-run-notifications-on'),
                  children: [
                    Icon(Icons.notifications_active_rounded, color: c.success),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ngL.ng_fr_done_notifications_on,
                        style: NgType.label.copyWith(color: c.text),
                      ),
                    ),
                  ],
                )
              : NgRow(
                  key: const ValueKey('ng-first-run-notifications'),
                  icon: Icons.notifications_none_rounded,
                  title: ngL.ng_fr_done_notifications,
                  subtitle: ngL.ng_fr_done_notifications_body,
                  onTap: () => unawaited(_allowNotifications()),
                ),
        ),
      const SizedBox(height: 20),
      NgPrimaryButton(
        key: const ValueKey('ng-first-run-finish'),
        label: ngL.ng_fr_done_start,
        icon: Icons.chat_bubble_outline_rounded,
        onPressed: widget.onFinished,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    // The connection is already saved: Back steps through these pages but
    // never returns to the sign-in screens behind them.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _back();
      },
      child: Scaffold(
        key: ValueKey('ng-first-run-${_step.name}'),
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          leading: _step == _AfterStep.nous
              ? null
              : IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _saving ? null : _back,
                ),
          title: _dots(c),
          centerTitle: true,
        ),
        body: NgGlow(
          child: SafeArea(
            top: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: ListView(
                key: ValueKey(_step),
                padding: _pagePadding(context, top: 16),
                children: switch (_step) {
                  _AfterStep.nous => _nous(c),
                  _AfterStep.agent => _agent(c),
                  _AfterStep.done => _done(c),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
