// Kyllene-style onboarding: one dashboard address, one sign-in.
//
// Step 1 tests the address (`/api/status`) and shows what the gateway offers;
// it can find dashboards on the local network and store a Cloudflare Access
// service token. Step 2 signs in with a username/password or in the browser,
// picks a profile when the dashboard hosts several, and saves the connection.
import '../../core/desktop/desktop_os.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../core/models/client_certificate.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/l10n.dart';
import '../../core/services/tailnet_onboarding.dart';
import '../../core/services/tailnet_runtime.dart';
import '../../core/services/tailnet_settings.dart';
import 'tailnet_setup_form.dart';
import '../../core/services/connection_manager.dart';
import '../../core/services/dashboard_api_client.dart';
import '../../core/services/desktop_local_runtime/desktop_local_runtime_config.dart';
import '../../core/services/gateway_headers.dart';
import '../../core/services/hermes_sign_in.dart';
import '../../core/services/lan_discovery_service.dart';
import '../../core/services/local_runtime_platform.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import 'brand.dart' show NgSetupBrandHeader;
import 'certificate_picker.dart';
import 'cloud_providers_page.dart';
import 'local_runtime_screen.dart';
import 'sign_in_web_page.dart';
import 'gateway_label.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';

class NgConnectScreen extends StatefulWidget {
  const NgConnectScreen({
    super.key,
    required this.connManager,
    required this.onConnected,
    this.existing,
    this.initialAddress,
    this.initialLabel,
    this.initialUsername,
    this.initialPassword,
    this.autoTestInitialAddress = false,
    this.fleetEnrollment = false,
    this.firstRun = true,
    this.onCancel,
    this.localRuntime,
    this.macLoopbackConnect,
    this.probeMacLoopback,
  });

  final ConnectionManager connManager;
  final ValueChanged<SavedConnection> onConnected;
  final LocalRuntimeController? localRuntime;

  /// Overrides [offersMacLoopbackConnect] (for tests).
  final bool? macLoopbackConnect;

  /// Overrides probing `http://127.0.0.1:9119` (for tests).
  final Future<ProbeResult> Function(GatewayUrl url)? probeMacLoopback;

  /// A saved connection to sign in to again (address pre-filled).
  final SavedConnection? existing;

  /// Credential-free suggestion. Unlike a saved account, never auto-probe it.
  final Uri? initialAddress;
  final String? initialLabel;

  /// Sign-in details first-run setup just created on the computer (SSH
  /// install). Pre-filled, never auto-submitted.
  final String? initialUsername;
  final String? initialPassword;

  /// Test [initialAddress] as soon as the screen opens. Only first-run setup
  /// sets this, for an address it found or installed itself.
  final bool autoTestInitialAddress;
  final bool fleetEnrollment;
  final bool firstRun;
  final VoidCallback? onCancel;

  @override
  State<NgConnectScreen> createState() => _NgConnectScreenState();
}

class _NgConnectScreenState extends State<NgConnectScreen> {
  final _address = TextEditingController();
  final _clientId = TextEditingController();
  final _clientSecret = TextEditingController();
  final _customHeaders = TextEditingController();
  final _deploymentToken = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _tailnetKey = TextEditingController();
  final _tailnetControl = TextEditingController();
  final _tailnetHostname = TextEditingController(text: 'ares-android');
  // Gateway name (#547). Untouched, it follows the tested address.
  final _label = TextEditingController();
  bool _labelTouched = false;
  bool _showTailnet = false;
  bool _tailnetEphemeral = false;
  String? _tailnetError;
  TailnetOnboarding? _tailnet;
  int _operation = 0;

  bool _current(int operation) =>
      mounted &&
      operation == _operation &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  void _cancelTailnet({bool hide = true}) {
    _operation++;
    final lease = _tailnet;
    _tailnet = null;
    if (lease != null) unawaited(lease.cancel().catchError((Object _) {}));
    _tailnetKey.clear();
    if (!mounted) return;
    setState(() {
      if (hide) _showTailnet = false;
      _testing = false;
      _signingIn = false;
      _signInStep = false;
      _probe = null;
      _tailnetError = null;
      _clearPendingProfileChoice();
    });
  }

  void _leaveSignIn() {
    if (_showTailnet) {
      _cancelTailnet(hide: false);
    } else {
      _operation++;
      setState(() {
        _signInStep = false;
        _signingIn = false;
        _clearPendingProfileChoice();
      });
    }
  }

  http.Client _gatewayClient(ClientCertificateConfig? certificate) {
    if (_showTailnet) {
      final lease = _tailnet;
      if (lease == null) throw StateError('Tailscale setup is not ready');
      return lease.createClient(certificate);
    }
    final existing = widget.existing;
    if (existing != null && existing.tailnetEnabled) {
      return TailnetRuntime.factoryForConnection(
        existing,
      ).createRestClient(certificate);
    }
    return signInHttpClient(certificate);
  }

  void _tailnetChanged() {
    if (_showTailnet && (_tailnet != null || _testing)) {
      _cancelTailnet(hide: false);
    }
  }

  bool _testing = false;
  ProbeResult? _probe;
  String? _addressError;
  bool _probingMacLoopback = false;
  String? _macLoopbackError;
  bool _showAccess = false;
  bool _showCustomHeaders = false;
  bool _showCertificate = false;
  bool _showTokenField = false;
  late final NgCertificateController _certificate = NgCertificateController(
    initial: widget.existing?.clientCertificate,
  );
  bool _signInStep = false;
  bool _signingIn = false;
  bool _waitingForBrowser = false;
  String? _signInError;
  bool _obscure = true;
  bool _obscureToken = true;
  String? _profile;
  // Set once signed in on a gateway whose status probe hid its profiles.
  SavedConnection? _pendingProfileChoice;
  Future<SavedConnection> Function(String?)? _persistPending;
  List<String> _signedInProfiles = const [];

  @override
  void initState() {
    super.initState();
    _certificate.addListener(_onCertificate);
    _address.addListener(_tailnetChanged);
    _tailnetControl.addListener(_tailnetChanged);
    _tailnetHostname.addListener(_tailnetChanged);
    TailnetRuntime.instance.addListener(_onTailnetAvailability);
    final localCtrl = widget.localRuntime ?? LocalRuntimeController.instance;
    if (isAnyLocalRuntimeEnabled || widget.localRuntime != null) {
      unawaited(localCtrl.refresh());
    }
    final existing = widget.existing;
    if (widget.initialAddress != null) {
      _address.text = widget.initialAddress.toString();
      if (widget.initialUsername != null) {
        _username.text = widget.initialUsername!;
      }
      if (widget.initialPassword != null) {
        _password.text = widget.initialPassword!;
        // The generated password belongs to that one address: drop it as
        // soon as the address is changed.
        final initial = widget.initialAddress.toString();
        void forget() {
          if (_address.text != initial &&
              _password.text == widget.initialPassword) {
            _password.clear();
            _address.removeListener(forget);
          }
        }

        _address.addListener(forget);
      }
      if (widget.autoTestInitialAddress && widget.existing == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_test());
        });
      }
    }
    if (existing != null) {
      _address.text =
          existing.singleLoginUrl ??
          existing.desktopGatewayUrl ??
          existing.baseUrl;
      _username.text = existing.dashboardUsername ?? '';
      _customHeaders.text = headersBlockFromMap(existing.customHeaders);
      _showCustomHeaders = existing.customHeaders.isNotEmpty;
      _deploymentToken.text = existing.deploymentToken ?? '';
      _showTokenField =
          existing.signInMethod == 'token' ||
          existing.deploymentToken?.isNotEmpty == true;
      _showCertificate = existing.clientCertificate != null;
      _profile = existing.gatewayProfile;
      _label.text = existing.label;
      _labelTouched = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _signInAgain());
    }
  }

  void _onCertificate() {
    if (mounted) setState(() {});
  }

  void _onTailnetAvailability() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _operation++;
    TailnetRuntime.instance.removeListener(_onTailnetAvailability);
    final lease = _tailnet;
    if (lease != null) unawaited(lease.cancel().catchError((Object _) {}));
    _address.removeListener(_tailnetChanged);
    _tailnetControl.removeListener(_tailnetChanged);
    _tailnetHostname.removeListener(_tailnetChanged);
    _tailnetKey.dispose();
    _tailnetControl.dispose();
    _tailnetHostname.dispose();
    _certificate.removeListener(_onCertificate);
    for (final c in [
      _address,
      _clientId,
      _clientSecret,
      _customHeaders,
      _deploymentToken,
      _username,
      _password,
      _label,
    ]) {
      c.dispose();
    }
    _certificate.dispose();
    super.dispose();
  }

  GatewayUrl? get _url => switch (_probe) {
    final ProbeResult p => p.url,
    null => null,
  };

  GatewayStatus? get _status => switch (_probe) {
    ProbeReachable(:final status) => status,
    _ => null,
  };

  /// The pending choice belongs to one probe and sign-in. Leaving the step
  /// or testing another address must not keep it: the sign-in view would
  /// otherwise offer the old gateway's profiles and connect the old gateway.
  void _clearPendingProfileChoice() {
    _pendingProfileChoice = null;
    _persistPending = null;
    _signedInProfiles = const [];
  }

  /// Signing in again to a saved gateway: once it answers, its address needs
  /// no second look, so the sign-in is the first thing shown. An address that
  /// no longer answers stays on screen to be corrected.
  Future<void> _signInAgain() async {
    await _test();
    if (!mounted || _status == null) return;
    setState(() {
      _signInStep = true;
      _signInError = null;
    });
  }

  Future<void> _test() async {
    if (_testing || _signingIn) return;
    final operation = ++_operation;
    FocusScope.of(context).unfocus();
    final GatewayUrl url;
    try {
      url = GatewayUrl.parse(_address.text);
    } on InvalidGatewayUrlException catch (e) {
      setState(() => _addressError = e.toString());
      return;
    }
    final id = _clientId.text.trim();
    final secret = _clientSecret.text.trim();
    if (id.isEmpty != secret.isEmpty) {
      setState(() => _addressError = ngL.ng_enter_both_the_client_id_and);
      return;
    }
    if (id.isNotEmpty) {
      await HermesSignInVault.instance.setAccessToken(
        url.host,
        AccessToken(id, secret),
      );
      _clientId.clear();
      _clientSecret.clear();
    }
    final parsedHeaders = parseRemoteHeadersBlock(_customHeaders.text);
    if (parsedHeaders.problems.isNotEmpty) {
      setState(() {
        _addressError = describeHeaderIssue(ngL, parsedHeaders.issues.first);
        _showCustomHeaders = true;
      });
      return;
    }
    setState(() {
      _addressError = null;
      _testing = true;
      _tailnetError = null;
      _probe = null;
      _clearPendingProfileChoice();
    });
    ProbeResult result;
    try {
      if (_showTailnet) {
        final previous = _tailnet;
        _tailnet = null;
        if (previous != null) await previous.cancel();
        if (!_current(operation)) return;
        final settings = TailnetConnectionSettings(
          enabled: true,
          controlUrl: _tailnetControl.text.trim(),
          hostname: _tailnetHostname.text.trim(),
          ephemeral: _tailnetEphemeral,
        );
        settings.validate();
        final key = _tailnetKey.text.trim();
        if (key.isEmpty) throw const FormatException();
        final owners = widget.connManager.getConnections();
        final opening = TailnetOnboarding.open(
          manager: widget.connManager,
          url: url,
          settings: settings,
          authKey: key,
          isCurrent: () =>
              _current(operation) &&
              _showTailnet &&
              owners.every((owner) => owner.isSnapshotCurrent),
          onStaged: (lease) => _tailnet = lease,
        );
        _tailnetKey.clear();
        // Address edits revoke the operation through its controller listener.
        _tailnet = await opening;
        if (!_current(operation) ||
            owners.any((owner) => !owner.isSnapshotCurrent)) {
          await _tailnet!.cancel();
          return;
        }
      }
      final existing = widget.existing;
      if (existing != null && existing.tailnetEnabled) {
        final service = TailnetRuntime.instance.service;
        if (service == null ||
            url.host != existing.host ||
            url.port != existing.port) {
          throw StateError('Saved Tailscale gateway changed');
        }
        final native = await service.start(existing);
        if (!_current(operation)) return;
        if (!native.isRunning) throw StateError('Saved Tailscale node stopped');
      }
      result = await GatewayProbe(clientFactory: _gatewayClient).probe(
        url,
        certificate: _certificate.config,
        customHeaders: parsedHeaders.headers,
      );
    } catch (error) {
      if (!mounted || !_current(operation)) return;
      final message = error is TailnetOnboardingBusy
          ? context.l10n.ng_h1cp_cloud_err_busy
          : error is TailnetRegistrationFailed
          ? context.l10n.tailnet_registration_failed
          : error is FormatException
          ? context.l10n.tailnet_validation
          : context.l10n.tailnet_operation_failed;
      setState(() {
        _testing = false;
        _tailnetError = message;
        if (!_showTailnet) _addressError = message;
      });
      return;
    }
    if (!_current(operation)) return;
    if (_showTailnet && result is! ProbeReachable) {
      final lease = _tailnet;
      _tailnet = null;
      if (lease != null) await lease.cancel();
      if (!_current(operation)) return;
    }
    setState(() {
      _testing = false;
      _probe = result;
      if (!_labelTouched) {
        _label.text = ngSuggestGatewayLabel(
          result.url,
          widget.connManager.getConnections(),
          fallback: result.url.uri == widget.initialAddress
              ? widget.initialLabel
              : null,
        );
      }
      if (result is ProbeAccessBlocked) _showAccess = true;
      if (result is ProbeClientCertRequired) _showCertificate = true;
      final profiles = _status?.profiles ?? const [];
      if (_profile != null &&
          profiles.isNotEmpty &&
          !profiles.contains(_profile)) {
        _profile = null;
      }
    });
  }

  /// Profiles from the authenticated API and the one holding the user's
  /// visible chats, when that is clear. Best effort: any failure keeps what
  /// the probe offered and the server default.
  Future<(List<String>, String?)> _profilesAndOwner(
    SavedConnection saved,
    List<String> probed, {
    bool countChats = true,
  }) async {
    final client = DashboardApiClient.fromConnection(saved);
    try {
      final profiles = probed.isNotEmpty ? probed : await client.listProfiles();
      if (profiles.length < 2 || !countChats) return (profiles, null);
      try {
        final owner = profileHoldingVisibleChats(
          await client.visibleChatCounts(profiles),
        );
        return (profiles, owner);
      } catch (_) {
        // A failed count must not cost the chooser the profiles we have.
        return (profiles, null);
      }
    } catch (_) {
      return (probed, null);
    } finally {
      client.close();
    }
  }

  Future<void> _findOnNetwork() async {
    if (_showTailnet) _cancelTailnet();
    final picked = await showNgSheet<DiscoveredHermesServer>(
      context,
      builder: (_) => _DiscoverySheet(
        known: knownDiscoveryTargets(widget.connManager.getConnections()),
      ),
    );
    if (picked == null || !mounted) return;
    _address.text = picked.connectionUrl;
    await _test();
  }

  Map<String, String> get _customHeadersMap =>
      parseRemoteHeadersBlock(_customHeaders.text).headers;

  Future<void> _save(
    String method, {
    String? username,
    String? password,
    String? deploymentToken,
  }) async {
    final signedInUsername = username ?? _username.text;
    final signedInPassword = password ?? _password.text;
    final signedInToken = deploymentToken ?? _deploymentToken.text.trim();
    final operation = _operation;
    final lease = _tailnet;
    if (!_current(operation) ||
        (_showTailnet && (lease == null || !lease.isCurrent))) {
      throw StateError('Connection setup expired');
    }
    final url = _url!;
    final certificate = await _certificate.commit();
    final customHeaders = _customHeadersMap;
    final token = signedInToken;
    Future<SavedConnection> persist(String? profile) =>
        widget.connManager.saveSingleLoginConnection(
          url: url,
          signInMethod: method,
          fleetKind: widget.fleetEnrollment
              ? (widget.initialAddress == null ? 'direct' : 'cloud')
              : null,
          label: _label.text.trim().isNotEmpty
              ? ngCleanGatewayLabel(_label.text)
              : widget.existing?.label ??
                    (url.uri == widget.initialAddress
                        ? widget.initialLabel
                        : null),
          username: method == 'password' ? signedInUsername : null,
          password: method == 'password' ? signedInPassword : null,
          profile: profile,
          clientCertificate: certificate,
          clearClientCertificate: _certificate.cleared,
          deploymentToken: method == 'token' ? token : null,
          clearDeploymentToken: method != 'token',
          customHeaders: customHeaders,
          clearCustomHeaders: customHeaders.isEmpty,
          tailnetBootstrapId: lease?.provisionalId,
          isCurrent: () => _current(operation) && (lease?.isCurrent ?? true),
        );
    var saved = await persist(_profile);
    lease?.handOff(saved);
    // A multiplexed gateway answers a request without a profile from its
    // default store, so chats kept in another profile would never show. A
    // gated gateway hides its profiles from the status probe, so they are read
    // again now that the sign-in works. When none was chosen and the default
    // holds no chats while exactly one other profile does, use that one.
    final probed = _status?.profiles ?? const <String>[];
    final (profiles, owner) = await _profilesAndOwner(
      saved,
      probed,
      countChats: _profile == null,
    );
    if (!_current(operation)) return;
    if (_profile == null && owner != null) {
      _profile = owner;
      saved = await persist(owner);
    }
    if (probed.isEmpty && profiles.length > 1) {
      // The chooser was not on the sign-in page: offer it now.
      unawaited(widget.connManager.cleanupUnreferencedCertificates());
      if (!_current(operation)) return;
      setState(() {
        _signedInProfiles = profiles;
        _pendingProfileChoice = saved;
        // A profile removed on the server falls back to the server default.
        _profile = profiles.contains(saved.gatewayProfile)
            ? saved.gatewayProfile
            : null;
        _persistPending = persist;
        _signInStep = true;
      });
      return;
    }
    // A replaced or removed identity is no longer referenced.
    unawaited(widget.connManager.cleanupUnreferencedCertificates());
    if (!_current(operation)) return;
    widget.onConnected(saved);
  }

  Future<void> _finishProfileChoice() async {
    final saved = _pendingProfileChoice!;
    setState(() {
      _signingIn = true;
      _signInError = null;
    });
    try {
      final chosen = saved.gatewayProfile?.trim();
      final wanted = _profile;
      final result = (chosen ?? '') == (wanted ?? '')
          ? saved
          : await _persistPending!(wanted);
      if (!mounted) return;
      widget.onConnected(result);
    } catch (e) {
      if (mounted) {
        setState(() => _signInError = ngL.ng_couldn_t_save_the_sign_in(e));
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Widget _profileChooser(NgColors c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(
          ngL.ng_profile,
          style: NgType.label.copyWith(color: c.text2),
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text(ngL.ng_server_default),
            selected: _profile == null,
            onSelected: (_) => setState(() => _profile = null),
          ),
          for (final p
              in _pendingProfileChoice != null
                  ? _signedInProfiles
                  : _status!.profiles)
            ChoiceChip(
              label: Text(p),
              selected: _profile == p,
              onSelected: (_) => setState(() => _profile = p),
            ),
        ],
      ),
    ],
  );

  Future<void> _runSignIn(
    Future<SignInResult> Function() authenticate,
    String method,
    int operation, {
    String? username,
    String? password,
    String? token,
  }) async {
    try {
      final result = await authenticate();
      if (_current(operation)) {
        await _handle(
          result,
          method,
          username: username,
          password: password,
          token: token,
        );
      }
    } catch (_) {
      if (_current(operation)) {
        setState(() {
          _signingIn = false;
          _waitingForBrowser = false;
          _signInError = context.l10n.tailnet_operation_failed;
        });
      }
    }
  }

  Future<void> _passwordSignIn() async {
    if (_signingIn) return;
    final user = _username.text.trim();
    final pass = _password.text;
    if (user.isEmpty || pass.isEmpty) {
      setState(() => _signInError = ngL.ng_enter_your_username_and_password);
      return;
    }
    setState(() {
      _signingIn = true;
      _signInError = null;
    });
    final operation = _operation;
    await _runSignIn(
      () =>
          HermesSignIn(
            clientFactory: _gatewayClient,
            isCurrent: () => _current(operation),
          ).passwordSignIn(
            _url!,
            username: user,
            password: pass,
            certificate: _certificate.config,
            customHeaders: _customHeadersMap,
          ),
      'password',
      operation,
      username: user,
      password: pass,
    );
  }

  Future<void> _tokenSignIn() async {
    if (_signingIn) return;
    final token = _deploymentToken.text.trim();
    if (token.isEmpty) {
      setState(() => _signInError = ngL.ng_enter_a_deployment_token);
      return;
    }
    setState(() {
      _signingIn = true;
      _signInError = null;
    });
    final operation = _operation;
    await _runSignIn(
      () =>
          HermesSignIn(
            clientFactory: _gatewayClient,
            isCurrent: () => _current(operation),
          ).tokenSignIn(
            _url!,
            token: token,
            certificate: _certificate.config,
            customHeaders: _customHeadersMap,
          ),
      'token',
      operation,
      token: token,
    );
  }

  Future<void> _browserSignIn() async {
    if (_signingIn || _showTailnet || widget.existing?.tailnetEnabled == true) {
      return;
    }
    final operation = _operation;
    setState(() {
      _signingIn = true;
      _waitingForBrowser = true;
      _signInError = null;
    });
    // On a phone the sign-in page opens inside the app: in the system
    // browser the app is suspended before the callback can reach it.
    final navigator = Navigator.of(context);
    final result =
        await HermesSignIn(
          isCurrent: () => mounted && operation == _operation,
        ).browserSignIn(
          _url!,
          certificate: _certificate.config,
          customHeaders: _customHeadersMap,
          openBrowser: (uri) =>
              launchUrl(uri, mode: LaunchMode.externalApplication),
          page: NgSignInWebPage.supported
              ? (authorize, isCallback) => NgSignInWebPage.show(
                  navigator,
                  authorize: authorize,
                  isCallback: isCallback,
                )
              : null,
        );
    if (!_current(operation)) return;
    await _handle(result, 'browser');
  }

  Future<void> _handle(
    SignInResult result,
    String method, {
    String? username,
    String? password,
    String? token,
  }) async {
    final operation = _operation;
    switch (result) {
      case SignInOk():
        try {
          await _save(
            method,
            username: username,
            password: password,
            deploymentToken: token,
          );
        } catch (e) {
          if (_current(operation)) {
            setState(
              () => _signInError = _showTailnet
                  ? context.l10n.tailnet_operation_failed
                  : ngL.ng_couldn_t_save_the_sign_in(e),
            );
          }
        }
      case SignInInvalidCredentials():
        _signInError = ngL.ng_wrong_username_or_password;
      case SignInRateLimited():
        _signInError = ngL.ng_too_many_attempts_wait_a_moment;
      case SignInFailed(:final message):
        _signInError = message;
      case SignInGatewayHasNoAuth():
        _signInError = ngL.ng_token_gateway_has_no_sign_in;
      case SignInCancelled():
        // Closed by the person: nothing went wrong.
        break;
    }
    if (_current(operation)) {
      setState(() {
        _signingIn = false;
        _waitingForBrowser = false;
      });
    }
  }

  void _showAppearance() {
    final prefs = widget.connManager.prefs;
    showNgSheet<void>(
      context,
      builder: (sheetContext) => ListenableBuilder(
        listenable: NextGenLook.instance,
        builder: (sheetContext, _) {
          final c = NgColors.of(sheetContext);
          final look = NextGenLook.instance;
          final brightness = Theme.of(sheetContext).brightness;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ngL.ng_appearance,
                    style: NgType.title.copyWith(color: c.text),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    ngL.ng_theme,
                    style: NgType.label.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text(ngL.ng_system),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text(ngL.ng_light),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text(ngL.ng_dark),
                      ),
                    ],
                    selected: {look.themeMode},
                    onSelectionChanged: (m) =>
                        NextGenPreferences.setThemeMode(prefs, m.single),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    ngL.ng_accent,
                    style: NgType.label.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final a in NgAccent.values)
                        Semantics(
                          selected: !look.matchSystem && a == look.accent,
                          child: IconButton(
                            tooltip: a.name,
                            onPressed: () =>
                                NextGenPreferences.setAccent(prefs, a),
                            icon: CircleAvatar(
                              radius: 18,
                              backgroundColor: ngAccentSwatch(a, brightness),
                              child: !look.matchSystem && a == look.accent
                                  ? Icon(
                                      Icons.check,
                                      size: 18,
                                      color: c.onAccent,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(ngL.ng_pure_black),
                    value: look.pureBlack,
                    onChanged: (v) => NextGenPreferences.setPureBlack(prefs, v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(ngL.ng_glow),
                    value: look.glow,
                    onChanged: (v) => NextGenPreferences.setGlow(prefs, v),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return PopScope(
      canPop: !_showTailnet && (!_signInStep || _pendingProfileChoice != null),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _signInStep) {
          _leaveSignIn();
        } else if (_showTailnet) {
          _cancelTailnet();
        }
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          leading: _signInStep
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _leaveSignIn,
                )
              : widget.onCancel == null
              ? null
              : IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _cancelTailnet();
                    widget.onCancel?.call();
                  },
                ),
          actions: [
            if (widget.firstRun && !_signInStep)
              IconButton(
                key: const Key('connect-appearance-button'),
                tooltip: context.l10n.appearance,
                icon: const Icon(Icons.palette_outlined),
                onPressed: _testing || _signingIn ? null : _showAppearance,
              ),
          ],
        ),
        body: NgGlow(
          child: SafeArea(
            top: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _signInStep ? _signInView(c) : _addressView(c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _addressView(NgColors c) {
    final status = _status;
    final url = _url;
    // Keep the form a readable column on wide windows; the list (and its
    // scrollbar) still spans the window.
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(24.0, (width - 640) / 2);
    return ListView(
      key: const ValueKey('address'),
      padding: EdgeInsetsDirectional.fromSTEB(side, 8, side, 32),
      children: [
        if (widget.firstRun) ...[
          const NgSetupBrandHeader(key: ValueKey('setup-brand-header')),
          const SizedBox(height: 24),
        ],
        Text(
          widget.firstRun ? ngL.ng_welcome_to_hermes : ngL.ng_add_a_gateway,
          textAlign: widget.firstRun ? TextAlign.center : null,
          style: NgType.display.copyWith(color: c.text),
        ),
        const SizedBox(height: 10),
        Text(
          _showTailnet
              ? context.l10n.tailnet_subtitle
              : widget.firstRun
              ? ngL.ng_connect_to_your_hermes_agent_dashboard
              : ngL.ng_connect_to_another_hermes_agent_dashboard,
          textAlign: widget.firstRun ? TextAlign.center : null,
          style: NgType.body.copyWith(color: c.text2),
        ),
        const SizedBox(height: 28),
        NgField(
          key: const Key('ng-connect-address-field'),
          controller: _address,
          label: ngL.ng_dashboard_address,
          hint: '192.168.1.20:9119',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) {
            if (!_showTailnet) unawaited(_test());
          },
          errorText: _addressError,
          suffix: _showTailnet
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TextButton(
                    onPressed: _testing ? null : _test,
                    child: Text(_testing ? ngL.ng_testing : ngL.ng_test),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            ngL.ng_where_your_hermes_dashboard_runs_lan,
            style: NgType.caption.copyWith(color: c.text3),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            NgPill(
              ngL.ng_find_on_my_network,
              icon: Icons.wifi_find,
              tone: NgTone.accent,
              onTap: _findOnNetwork,
            ),
            NgPill(
              ngL.ng_which_address_do_i_use,
              icon: Icons.help_outline,
              onTap: _testing
                  ? null
                  : () => showNgSheet<void>(
                      context,
                      builder: (_) => const _AddressGuide(),
                    ),
            ),
            NgPill(
              ngL.ng_behind_cloudflare_access,
              icon: Icons.shield_outlined,
              onTap: () {
                if (_showTailnet) _cancelTailnet();
                setState(() => _showAccess = !_showAccess);
              },
            ),
            if (widget.existing == null)
              NgPill(
                context.l10n.tailnet_title,
                icon: Icons.hub_outlined,
                tone: _showTailnet ? NgTone.accent : NgTone.neutral,
                onTap: () {
                  if (_showTailnet) {
                    _cancelTailnet();
                    return;
                  }
                  _operation++;
                  setState(() {
                    _showTailnet = true;
                    _showAccess = false;
                    _probe = null;
                    _testing = false;
                  });
                },
              ),
            NgPill(
              ngL.ng_need_a_client_certificate,
              icon: Icons.badge_outlined,
              tone: _certificate.config != null
                  ? NgTone.success
                  : NgTone.neutral,
              onTap: () => setState(() => _showCertificate = !_showCertificate),
            ),
            NgPill(
              ngL.ng_custom_headers,
              icon: Icons.http_outlined,
              tone: _customHeadersMap.isNotEmpty
                  ? NgTone.success
                  : NgTone.neutral,
              onTap: () =>
                  setState(() => _showCustomHeaders = !_showCustomHeaders),
            ),
          ],
        ),
        if (_showTailnet) ...[
          const SizedBox(height: 16),
          NgTailnetSetupForm(
            available: TailnetRuntime.instance.nativeSupportPresent,
            authKey: _tailnetKey,
            controlUrl: _tailnetControl,
            hostname: _tailnetHostname,
            ephemeral: _tailnetEphemeral,
            onEphemeral: (value) {
              if (_tailnet != null) _cancelTailnet(hide: false);
              setState(() => _tailnetEphemeral = value);
            },
            busy: _testing,
            error: _tailnetError,
            onConnect: _test,
            onCancel: _cancelTailnet,
          ),
        ],
        if (_showAccess) ...[const SizedBox(height: 16), _accessCard(c)],
        if (_showCustomHeaders) ...[
          const SizedBox(height: 16),
          _customHeadersCard(c),
        ],
        if (_showCertificate) ...[
          const SizedBox(height: 16),
          NgCertificateCard(
            controller: _certificate,
            isHttps: GatewayUrl.tryParse(_address.text)?.isHttps ?? true,
          ),
        ],
        if (url != null && url.isExposed) ...[
          const SizedBox(height: 16),
          NgCard(
            color: c.warningSoft,
            borderColor: c.warning.withValues(alpha: 0.4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: c.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ngL.ng_this_address_isn_t_private_and,
                    style: NgType.bodySmall.copyWith(color: c.text),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_probe != null) ...[const SizedBox(height: 16), _probeCard(c)],
        const SizedBox(height: 24),
        NgPrimaryButton(
          label: ngL.ng_continue_to_sign_in,
          busy: _testing,
          onPressed: status == null
              ? null
              : () => setState(() {
                  _signInStep = true;
                  _signInError = null;
                }),
        ),
        if (widget.existing == null) _localDeviceOption(c),
      ],
    );
  }

  Future<void> _probeLocalMacHermes() async {
    if (_showTailnet) _cancelTailnet();
    if (_probingMacLoopback) return;
    setState(() {
      _probingMacLoopback = true;
      _macLoopbackError = null;
    });
    final url = GatewayUrl.parse(
      'http://127.0.0.1:$hermesDefaultDashboardPort',
    );
    ProbeResult result;
    try {
      result =
          await (widget.probeMacLoopback ?? ((u) => GatewayProbe().probe(u)))(
            url,
          );
    } catch (_) {
      result = ProbeUnreachable(url, 'unreachable');
    }
    if (!mounted) return;
    if (result is ProbeReachable) {
      _address.text = url.toString();
      setState(() {
        _probingMacLoopback = false;
        _macLoopbackError = null;
        _addressError = null;
        _probe = result;
        _clearPendingProfileChoice();
      });
      ngToast(context, ngL.ng_desktop_local_connect_this_mac_found);
    } else {
      setState(() {
        _probingMacLoopback = false;
        _macLoopbackError = ngL.ng_desktop_local_connect_this_mac_not_found;
      });
    }
  }

  Widget _localDeviceOption(NgColors c) {
    final localCtrl = widget.localRuntime ?? LocalRuntimeController.instance;
    final offerMacLoopback =
        widget.macLoopbackConnect ?? offersMacLoopbackConnect;
    return ListenableBuilder(
      listenable: localCtrl,
      builder: (context, _) {
        if (!localCtrl.isSupported) {
          if (!offerMacLoopback) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: NgCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NgRow(
                    key: const ValueKey('ng-connect-mac-loopback'),
                    icon: Icons.computer_rounded,
                    title: ngL.ng_desktop_local_connect_this_mac,
                    subtitle: ngL.ng_desktop_local_connect_this_mac_subtitle,
                    trailing: _probingMacLoopback
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: _probingMacLoopback ? null : _probeLocalMacHermes,
                  ),
                  if (_macLoopbackError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _macLoopbackError!,
                      key: const ValueKey('ng-connect-mac-loopback-error'),
                      style: NgType.caption.copyWith(color: c.warning),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        final isDesktop = localCtrl.capabilities.desktopHost;
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: NgCard(
            child: NgRow(
              key: const ValueKey('ng-connect-run-local'),
              icon: isDesktop
                  ? Icons.computer_rounded
                  : Icons.phone_android_rounded,
              title: isDesktop
                  ? ngL.ng_desktop_local_run_on_computer
                  : ngL.ng_local_run_on_device,
              subtitle: isDesktop
                  ? ngL.ng_desktop_local_run_subtitle
                  : localCtrl.capabilities.basicChatTextOnly
                  ? ngL.ng_local_run_on_device_subtitle
                  : ngL.ng_local_full_subtitle,
              trailing: isDesktop
                  ? NgPill(
                      ngL.ng_desktop_local_badge_computer,
                      tone: NgTone.accent,
                    )
                  : localCtrl.capabilities.basicChatTextOnly
                  ? NgPill(
                      ngL.ng_local_experimental_badge,
                      tone: NgTone.warning,
                    )
                  : NgPill(ngL.ng_local_badge_on_device, tone: NgTone.accent),
              onTap: () {
                if (_showTailnet) _cancelTailnet();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NgLocalRuntimeScreen(
                      connManager: widget.connManager,
                      controller: localCtrl,
                      // The account is saved; offer the optional cloud
                      // provider step before entering the app.
                      onConnected: (saved) {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (stepContext) =>
                                NgCloudProviderOnboardingStep(
                                  connection: saved,
                                  onDone: () {
                                    Navigator.of(stepContext).pop();
                                    widget.onConnected(saved);
                                  },
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _accessCard(NgColors c) {
    final url = GatewayUrl.tryParse(_address.text);
    final saved = url == null
        ? null
        : HermesSignInVault.instance.accessTokenFor(url.host);
    return NgCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ngL.ng_if_cloudflare_access_protects_this_address,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          if (saved != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.check_circle, size: 18, color: c.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ngL.ng_a_service_token_is_saved_for,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await HermesSignInVault.instance.setAccessToken(
                      url!.host,
                      null,
                    );
                    if (mounted) setState(() {});
                  },
                  child: Text(ngL.ng_forget),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          NgField(controller: _clientId, label: ngL.ng_client_id),
          const SizedBox(height: 10),
          NgField(
            controller: _clientSecret,
            label: ngL.ng_client_secret,
            obscure: true,
          ),
          const SizedBox(height: 6),
          Text(
            (isDesktopOs
                ? ngL.ng_stored_encrypted_on_this_phone_and_desktop(
                    desktopDeviceName,
                  )
                : ngL.ng_stored_encrypted_on_this_phone_and),
            style: NgType.caption.copyWith(color: c.text3),
          ),
        ],
      ),
    );
  }

  Widget _customHeadersCard(NgColors c) {
    final parsed = parseRemoteHeadersBlock(_customHeaders.text);
    return NgCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ngL.ng_custom_headers_help,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ng-connect-custom-headers-field'),
            controller: _customHeaders,
            onChanged: (_) => setState(() {}),
            maxLines: 4,
            minLines: 2,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: ngL.custom_headers_label,
              hintText: ngL.custom_headers_hint,
              border: const OutlineInputBorder(),
            ),
          ),
          if (parsed.problems.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              describeHeaderIssue(ngL, parsed.issues.first),
              style: NgType.caption.copyWith(color: c.danger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _probeCard(NgColors c) {
    final probe = _probe!;
    if (probe case ProbeReachable(:final status)) {
      return NgCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: c.success, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    status.version == null
                        ? ngL.ng_hermes_is_reachable
                        : ngL.ng_hermes_is_reachable_2(status.version ?? ''),
                    style: NgType.heading.copyWith(color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Text(
                ngL.ng_sign_in_is_tested_next_then,
                style: NgType.caption.copyWith(color: c.text3),
              ),
            ),
            const Divider(height: 24),
            _kv(
              c,
              ngL.ng_agent_gateway,
              status.gatewayRunning ? ngL.ng_running : ngL.ng_stopped,
              status.gatewayRunning ? c.success : c.warning,
            ),
            _kv(c, ngL.ng_sign_in, switch (status.signInSummary) {
              'Password' => ngL.ng_username_password,
              'Browser' => ngL.ng_in_the_browser_sso,
              'Not required' => ngL.ng_not_required,
              'Password or browser' => ngL.ng_password_or_browser,
              'Unsupported' => ngL.ng_unsupported,
              final other => other,
            }, status.canSignIn ? c.text2 : c.danger),
            if (status.profiles.isNotEmpty)
              _kv(c, ngL.ng_profiles, status.profiles.join(', '), c.text2),
            if (!status.canSignIn) ...[
              const SizedBox(height: 10),
              Text(
                ngL.ng_release_deployment_sign_in_hint(
                  ngL.ng_this_dashboard_offers_neither_a_username,
                ),
                style: NgType.bodySmall.copyWith(color: c.warning),
              ),
            ] else if (!status.authRequired &&
                !isPrivateHost(probe.url.host)) ...[
              const SizedBox(height: 10),
              Text(
                ngL.ng_the_auth_gate_is_off_on,
                style: NgType.bodySmall.copyWith(color: c.warning),
              ),
            ],
          ],
        ),
      );
    }
    final (title, body) = switch (probe) {
      ProbeUnreachable(:final reason) => (
        ngL.ng_couldn_t_reach_the_dashboard,
        ngL.ng_check_the_address_and_port_9119(reason),
      ),
      ProbeNotHermes(:final httpStatus) => (
        ngL.ng_that_isn_t_a_hermes_dashboard,
        httpStatus == null
            ? ngL.ng_something_answered_but_not_a_hermes_2
            : ngL.ng_something_answered_http_but_not_a_2(httpStatus),
      ),
      ProbeAccessBlocked(:final tokenSent, :final httpStatus) => (
        ngL.ng_cloudflare_access_stopped_the_request,
        tokenSent
            ? ngL.ng_cloudflare_access_turned_down_the_service(httpStatus)
            : ngL.ng_add_a_cloudflare_access_service_token_2,
      ),
      ProbeClientCertRequired() => (
        ngL.ng_a_client_certificate_is_needed,
        ngL.ng_this_server_asks_for_a_client,
      ),
      ProbeReachable() => ('', ''),
    };
    return NgCard(
      color: c.dangerSoft,
      borderColor: c.danger.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: c.danger, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: NgType.heading.copyWith(color: c.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            body,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
        ],
      ),
    );
  }

  Widget _kv(NgColors c, String k, String v, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(k, style: NgType.label.copyWith(color: c.text2)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.end,
            style: NgType.label.copyWith(color: color),
          ),
        ),
      ],
    ),
  );

  Widget _profileStepView(NgColors c) {
    return ListView(
      key: const ValueKey('profile'),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Text(ngL.ng_profile, style: NgType.display.copyWith(color: c.text)),
        const SizedBox(height: 22),
        _profileChooser(c),
        if (_signInError != null) ...[
          const SizedBox(height: 12),
          Text(_signInError!, style: NgType.body.copyWith(color: c.text2)),
        ],
        const SizedBox(height: 22),
        NgPrimaryButton(
          label: ngL.ng_continue,
          busy: _signingIn,
          onPressed: _finishProfileChoice,
        ),
      ],
    );
  }

  Widget _signInView(NgColors c) {
    if (_pendingProfileChoice != null) return _profileStepView(c);
    final status = _status!;
    final url = _url!;
    final password = status.supportsPasswordLogin;
    final usingTailnet =
        _showTailnet || widget.existing?.tailnetEnabled == true;
    final browser = status.supportsNativeSignIn && !usingTailnet;
    final detail =
        usingTailnet &&
            status.authRequired &&
            status.supportsNativeSignIn &&
            !password
        ? context.l10n.tailnet_acl_guidance
        : !status.authRequired
        ? ngL.ng_this_dashboard_doesn_t_ask_for
        : password && browser
        ? ngL.ng_use_the_dashboard_username_and_password(url.display)
        : password
        ? ngL.ng_use_the_dashboard_username_and_password_2(url.display)
        : ngL.ng_sign_in_to_in_your_browser(url.display);
    return ListView(
      key: const ValueKey('signin'),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: NgPill(
            ngL.ng_gateway(url.display),
            icon: Icons.dns_outlined,
            onTap: _leaveSignIn,
          ),
        ),
        const SizedBox(height: 18),
        Text(ngL.ng_sign_in_2, style: NgType.display.copyWith(color: c.text)),
        const SizedBox(height: 10),
        Text(detail, style: NgType.body.copyWith(color: c.text2)),
        if (status.profiles.length > 1) ...[
          const SizedBox(height: 22),
          _profileChooser(c),
        ],
        const SizedBox(height: 22),
        if (!status.authRequired)
          NgPrimaryButton(
            label: ngL.ng_continue,
            busy: _signingIn,
            onPressed: () async {
              setState(() => _signingIn = true);
              final operation = _operation;
              try {
                await _save('none');
              } catch (_) {
                if (_current(operation)) {
                  setState(
                    () => _signInError = context.l10n.tailnet_operation_failed,
                  );
                }
              } finally {
                if (_current(operation)) setState(() => _signingIn = false);
              }
            },
          )
        else ...[
          if (password) ...[
            AutofillGroup(
              child: Column(
                children: [
                  NgField(
                    controller: _username,
                    label: ngL.ng_username,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  NgField(
                    controller: _password,
                    label: ngL.ng_password,
                    obscure: _obscure,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _passwordSignIn(),
                    suffix: IconButton(
                      tooltip: _obscure
                          ? ngL.ng_shell_show_password
                          : ngL.ng_shell_hide_password,
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            NgPrimaryButton(
              label: _signingIn && !_waitingForBrowser
                  ? ngL.ng_signing_in
                  : ngL.ng_sign_in_2,
              busy: _signingIn && !_waitingForBrowser,
              onPressed: _signingIn ? null : _passwordSignIn,
            ),
          ],
          if (password && browser)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(child: Divider(color: c.stroke)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      ngL.ng_release_sign_in_or,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ),
                  Expanded(child: Divider(color: c.stroke)),
                ],
              ),
            ),
          if (browser && password)
            NgSecondaryButton(
              label: _waitingForBrowser
                  ? ngL.ng_waiting_for_the_browser
                  : ngL.ng_sign_in_with_browser,
              icon: Icons.open_in_browser,
              onPressed: _signingIn ? null : _browserSignIn,
            )
          else if (browser)
            NgPrimaryButton(
              label: _waitingForBrowser
                  ? ngL.ng_waiting_for_the_browser
                  : ngL.ng_sign_in_with_browser,
              icon: Icons.open_in_browser,
              busy: _waitingForBrowser,
              onPressed: _signingIn ? null : _browserSignIn,
            ),
          if (_waitingForBrowser) ...[
            const SizedBox(height: 12),
            Text(
              ngL.ng_finish_signing_in_on_the_page,
              textAlign: TextAlign.center,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: NgPill(
              ngL.ng_use_a_deployment_token,
              icon: Icons.vpn_key_outlined,
              tone: _showTokenField ? NgTone.accent : NgTone.neutral,
              onTap: () => setState(() => _showTokenField = !_showTokenField),
            ),
          ),
          if (_showTokenField || (!password && !browser)) ...[
            const SizedBox(height: 12),
            NgField(
              key: const Key('ng-connect-deployment-token-field'),
              controller: _deploymentToken,
              label: ngL.deployment_token_label,
              hint: ngL.deployment_token_hint,
              obscure: _obscureToken,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _tokenSignIn(),
              suffix: IconButton(
                tooltip: _obscureToken
                    ? ngL.ng_shell_show_token
                    : ngL.ng_shell_hide_token,
                icon: Icon(
                  _obscureToken ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureToken = !_obscureToken),
              ),
            ),
            const SizedBox(height: 10),
            NgSecondaryButton(
              key: const Key('ng-connect-deployment-token-submit'),
              label: ngL.ng_sign_in_with_deployment_token,
              icon: Icons.vpn_key_outlined,
              onPressed: _signingIn ? null : _tokenSignIn,
            ),
          ],
        ],
        // The gateway's name (#547), after the sign-in controls so their
        // order is unchanged; prefilled, so it rarely needs a look.
        const SizedBox(height: 22),
        NgField(
          key: const Key('ng-connect-label-field'),
          controller: _label,
          label: ngL.ng_shell_gateway_label,
          hint: url.host,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _labelTouched = true,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            ngL.ng_shell_gateway_label_hint,
            style: NgType.caption.copyWith(color: c.text3),
          ),
        ),
        if (_signInError != null) ...[
          const SizedBox(height: 16),
          Text(
            _signInError!,
            textAlign: TextAlign.center,
            style: NgType.bodySmall.copyWith(color: c.danger),
          ),
        ],
        const SizedBox(height: 18),
        TextButton(
          onPressed: _leaveSignIn,
          child: Text(ngL.ng_use_a_different_gateway),
        ),
      ],
    );
  }
}

class _AddressGuide extends StatelessWidget {
  const _AddressGuide();

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    Widget item(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c.accentText),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: NgType.heading.copyWith(color: c.text)),
                const SizedBox(height: 4),
                Text(body, style: NgType.bodySmall.copyWith(color: c.text2)),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ngL.ng_which_address_do_i_use,
              style: NgType.title.copyWith(color: c.text),
            ),
            const SizedBox(height: 18),
            item(
              Icons.wifi,
              ngL.ng_same_wi_fi_or_local_network,
              ngL.ng_use_the_server_s_local_address,
            ),
            item(
              Icons.hub_outlined,
              ngL.ng_tailscale,
              (isDesktopOs
                  ? ngL.ng_turn_on_tailscale_on_this_phone_desktop(
                      desktopDeviceName,
                    )
                  : ngL.ng_turn_on_tailscale_on_this_phone),
            ),
            item(
              Icons.lock_outline,
              'HTTPS',
              ngL.ng_use_your_https_address_when_the,
            ),
            const SizedBox(height: 4),
            Text(
              ngL.ng_start_the_dashboard_on_the_server,
              style: NgType.label.copyWith(color: c.text2),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                Clipboard.setData(
                  const ClipboardData(text: 'hermes dashboard --host 0.0.0.0'),
                );
                ngToast(context, ngL.ng_copied);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.well,
                  borderRadius: BorderRadius.circular(NgRadii.md),
                ),
                child: Text(
                  'hermes dashboard --host 0.0.0.0',
                  style: NgType.code.copyWith(color: c.text),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Addresses the phone already knows from saved connections, probed for a
/// dashboard before the local sweep. A tailnet (100.x / *.ts.net) or a host
/// on another subnet cannot be swept, but a saved one can still be checked.
List<DiscoveryTarget> knownDiscoveryTargets(
  Iterable<SavedConnection> connections,
) {
  final out = <DiscoveryTarget>{};
  for (final c in connections) {
    final gateway = Uri.tryParse(c.desktopGatewayUrl ?? '');
    if (gateway != null && gateway.host.isNotEmpty) {
      out.add(DiscoveryTarget(gateway.host, gateway.port));
      out.add(DiscoveryTarget(gateway.host, 9119));
    }
    if (c.host.trim().isNotEmpty) {
      final host = c.host.trim();
      out.add(DiscoveryTarget(host, c.dashboardPortOverride ?? 9119));
      out.add(DiscoveryTarget(host, 9119));
    }
    if (out.length >= 32) break;
  }
  return out.take(32).toList();
}

class _DiscoverySheet extends StatefulWidget {
  const _DiscoverySheet({this.known = const []});

  final List<DiscoveryTarget> known;

  @override
  State<_DiscoverySheet> createState() => _DiscoverySheetState();
}

class _DiscoverySheetState extends State<_DiscoverySheet> {
  LanDiscoveryService? _service;
  final _port = TextEditingController();
  List<DiscoveredHermesServer>? _found;
  String? _error;
  String? _portError;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final raw = _port.text.trim();
    final custom = raw.isEmpty ? null : int.tryParse(raw);
    if (raw.isNotEmpty && (custom == null || custom < 1 || custom > 65535)) {
      setState(() => _portError = ngL.ng_enter_a_port_from_1_to);
      return;
    }
    _service?.cancel();
    final service = LanDiscoveryService.dashboards(
      extraPorts: [?custom],
      extraTargets: <DiscoveryTarget>{
        ...widget.known,
        if (custom != null)
          for (final t in widget.known) DiscoveryTarget(t.host, custom),
      }.take(32).toList(),
    );
    _service = service;
    setState(() {
      _found = null;
      _error = null;
      _portError = null;
    });
    try {
      final found = await service.discover();
      if (mounted && _service == service) setState(() => _found = found);
    } catch (e) {
      if (mounted && _service == service) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _service?.cancel();
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final found = _found;
    final port = _port.text.trim();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ngL.ng_find_on_my_network,
                style: NgType.title.copyWith(color: c.text),
              ),
              const SizedBox(height: 6),
              Text(
                port.isEmpty
                    ? ngL.ng_looks_for_hermes_dashboards_on_port
                    : ngL.ng_looks_for_hermes_dashboards_on_ports(port),
                style: NgType.bodySmall.copyWith(color: c.text3),
              ),
              const SizedBox(height: 14),
              NgField(
                controller: _port,
                label: ngL.ng_other_port_optional,
                hint: '9119',
                keyboardType: TextInputType.number,
                errorText: _portError,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _run(),
              ),
              const SizedBox(height: 18),
              if (_error != null)
                Text(_error!, style: NgType.bodySmall.copyWith(color: c.danger))
              else if (found == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (found.isEmpty)
                Text(
                  ngL.ng_no_dashboards_answered_start_one_with,
                  style: NgType.bodySmall.copyWith(color: c.text2),
                )
              else
                for (final s in found)
                  NgRow(
                    icon: Icons.dns_outlined,
                    title: s.label,
                    subtitle: s.displayName,
                    onTap: () => Navigator.pop(context, s),
                  ),
              const SizedBox(height: 12),
              Text(
                ngL.ng_using_tailscale_or_a_vpn_those,
                style: NgType.bodySmall.copyWith(color: c.text3),
              ),
              if (found != null || _error != null) ...[
                const SizedBox(height: 12),
                NgSecondaryButton(label: ngL.ng_search_again, onPressed: _run),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
