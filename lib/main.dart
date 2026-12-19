import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/bubbles/agent_bubbles_protocol.dart' show agentBubblesMarker;
import 'core/bubbles/agent_bubbles_window.dart';
import 'core/desktop/desktop_integration.dart';
import 'core/desktop/desktop_os.dart';
import 'core/desktop/quick_entry.dart' show quickEntryMarker;
import 'core/desktop/quick_entry_window.dart';
import 'core/free_models/free_models_monitor_service.dart' as free_models_bg;
import 'core/services/android_user_ca_store.dart';
import 'core/services/tailnet_runtime.dart';
import 'core/l10n/l10n.dart';
import 'core/l10n/service_strings.dart';
import 'core/presentation/pet_window.dart';
import 'core/presentation/presentation_scope.dart';
import 'core/screens/fleet_screen.dart';
import 'core/services/android_launch_intent_service.dart';
import 'core/services/android_share_intent_service.dart';
import 'core/services/auto_messaging_service.dart';
import 'core/services/auto_speak_replies.dart';
import 'core/services/background_work_prefs.dart';
import 'core/services/barge_in_preference.dart';
import 'core/services/client_certificate_service.dart';
import 'core/services/completion_cue_player.dart';
import 'core/services/connection_keepalive_service.dart';
import 'core/services/connection_manager.dart';
import 'core/services/connection_mutation_barrier.dart';
import 'core/services/desktop_gateway_client.dart';
import 'core/services/gateway_fleet.dart';
import 'core/services/gateway_turn_application_controller.dart';
import 'core/services/hands_free_preference.dart';
import 'core/services/hands_free_route_observer.dart';
import 'core/services/hermes_deeplink.dart';
import 'core/services/hermes_sign_in.dart';
import 'core/services/keep_awake.dart';
import 'core/services/locale_preference.dart';
import 'core/services/verbose_mode_preference.dart';
import 'core/services/connector_push.dart';
import 'core/services/mobile_push_service.dart';
import 'core/screens/bots_screen.dart' show openBotRoom;
import 'core/services/remote_workspace.dart';
import 'core/services/notification_approval_authority.dart';
import 'core/services/notification_prefs.dart';
import 'core/services/notification_tap_routing.dart';
import 'core/services/prompt_cache_ui_preference.dart';
import 'core/services/push_binding_key.dart';
import 'core/services/retired_preferences.dart';
import 'core/services/server_profile_switcher.dart';
import 'core/services/shortcuts_store.dart';
import 'core/services/text_size_preference.dart';
import 'core/services/theme_preference.dart';
import 'core/services/turn_notification_service.dart';
import 'core/theme/hermes_theme.dart';
import 'core/utils/adaptive_layout.dart';
import 'core/whats_new/whats_new_gate.dart';
import 'core/widgets/desktop_shortcuts.dart';
import 'core/widgets/hermes_system_ui.dart';
import 'core/widgets/keyboard_room.dart';
import 'core/workspace/popout_bootstrap.dart';
import 'core/workspace/popout_protocol.dart';
import 'nextgen/data/nextgen_gateway.dart';
import 'nextgen/icon_scale.dart';
import 'nextgen/nextgen_home.dart';
import 'nextgen/nextgen_l10n.dart';
import 'nextgen/nextgen_preferences.dart';
import 'nextgen/theme/nextgen_theme.dart';
import 'nextgen/theme/system_accent.dart';

/// Headless mobile background entrypoint for Android JobScheduler and iOS
/// BGAppRefreshTask.
@pragma('vm:entry-point')
Future<void> freeModelsBackgroundMain() =>
    free_models_bg.freeModelsBackgroundMain();

void main([List<String> args = const []]) {
  WidgetsFlutterBinding.ensureInitialized();
  CompletionCuePlayer.instance.useDeviceAudio();
  // Child windows read saved connections too: load the push binding key
  // first so their bindings match the main window's.
  void child(void Function() run) =>
      unawaited(PushBindingKey.ensure().whenComplete(run));
  if (args.contains(workspacePopoutMarker)) {
    child(() => runWorkspacePopoutChild(args));
    return;
  }
  if (args.contains(petWindowMarker)) {
    child(() => unawaited(runPetCompanionChild()));
    return;
  }
  if (args.contains(quickEntryMarker)) {
    child(() => runQuickEntryChild(args));
    return;
  }
  if (args.contains(agentBubblesMarker)) {
    child(() => runAgentBubblesChild(args));
    return;
  }
  // Remove any private key left behind by a cancelled connection import.
  unawaited(ClientCertificateService().cleanupStaging());
  runApp(const StartupApp());
}

/// Draws a Flutter frame before reading preferences or Android Keystore.
/// The connection store must still finish migration and credential hydration
/// before Home can access any saved connection.
class StartupApp extends StatefulWidget {
  const StartupApp({
    super.key,
    this.createConnectionManager,
    this.testNextGenGatewayFactory,
  });

  /// The production path uses [ConnectionManager.create]; tests can hold a
  /// real credential read pending without depending on the platform Keystore.
  final Future<ConnectionManager> Function(SharedPreferences)?
  createConnectionManager;

  @visibleForTesting
  final NextGenGateway Function(SavedConnection)? testNextGenGatewayFactory;

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  final _shareIntents = AndroidShareIntentService();
  final _launchIntents = AndroidLaunchIntentService();
  SharedPreferences? _prefs;
  ConnectionManager? _connManager;
  Object? _startupError;

  Future<ConnectionManager> _createConnectionManager(SharedPreferences prefs) =>
      widget.createConnectionManager?.call(prefs) ??
      ConnectionManager.create(prefs);

  @override
  void initState() {
    super.initState();
    // A pending secure-store read must not keep the native splash on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    late SharedPreferences prefs;
    ConnectionManager? connManager;
    Object? startupError;
    // Preferences/Keystore and the two Android intent channels are
    // independent. Start all three after the first frame, but do not mount
    // Home until both the credential load and initial intents have finished.
    await Future.wait<void>([
      () async {
        prefs = await SharedPreferences.getInstance();
        await NextGenPreferences.migrateFromClassic(
          prefs,
        ).catchError((Object _) {});
        NextGenPreferences.load(prefs);
        NgSystemAccent.instance.start();
        VerboseModePreferenceStore.read(prefs);
        loadEnterKeyPreference(prefs);

        if (defaultTargetPlatform == TargetPlatform.windows) {
          await NotificationPrefsStore.load();
        }
        unawaited(clearRetiredPreferences(prefs));
        try {
          // Before any saved connection is used: push, approval and recovery
          // bindings are keyed by it.
          await PushBindingKey.ensure();
          await HermesSignInVault.instance.load().catchError((Object _) {});
          final manager = await _createConnectionManager(prefs);
          connManager = manager;
          final connections = manager.getConnections();
          final selectedId =
              GatewayFleet.primaryId(manager, connections) ??
              NextGenPreferences.currentConnectionId(prefs) ??
              connections.firstOrNull?.id;
          try {
            await TailnetRuntime.instance.initialize(
              connections,
              selectedConnectionId: selectedId,
            );
          } catch (_) {
            // Home reports the real activation failure. A control-plane or
            // native failure must never reset otherwise healthy saved accounts.
          }
        } catch (error) {
          // A corrupt connection entry or a Keystore fault must lead to the
          // existing reset/retry screen, never to Home with unhydrated secrets.
          startupError = error;
        }
      }(),
      _shareIntents.initialize(),
      _launchIntents.initialize(),
      AndroidUserCaStore.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _connManager = connManager;
      _startupError = startupError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (prefs != null) {
      final connManager = _connManager;
      if (connManager != null) {
        return HermesApp(
          connManager: connManager,
          shareIntents: _shareIntents,
          launchIntents: _launchIntents,
          testNextGenGatewayFactory: widget.testNextGenGatewayFactory,
        );
      }
      return _StartupRecoveryApp(
        prefs: prefs,
        error: _startupError,
        createConnectionManager: _createConnectionManager,
        onRecovered: (manager) {
          if (mounted) setState(() => _connManager = manager);
        },
      );
    }
    final look = NextGenLook.instance;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: nextGenTheme(Brightness.light, look),
      darkTheme: nextGenTheme(Brightness.dark, look),
      home: const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

/// Minimal recovery surface shown when the connection store could not be
/// loaded at launch. Offers to wipe the damaged saved-connections metadata
/// (and only that key) and retry, rather than dying silently.
class _StartupRecoveryApp extends StatelessWidget {
  static final GlobalKey _rootKey = GlobalKey();

  const _StartupRecoveryApp({
    required this.prefs,
    required this.error,
    required this.createConnectionManager,
    required this.onRecovered,
  });

  final SharedPreferences prefs;
  final Object? error;
  final Future<ConnectionManager> Function(SharedPreferences)
  createConnectionManager;
  final ValueChanged<ConnectionManager> onRecovered;

  @override
  Widget build(BuildContext context) {
    final look = NextGenLook.instance;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: preferredSupportedLocales(),
      locale: LocalePreference.read(prefs),
      localeListResolutionCallback: resolvePreferredLocale,
      themeMode: look.themeMode,
      theme: nextGenTheme(Brightness.light, look),
      darkTheme: nextGenTheme(Brightness.dark, look),
      builder: (context, child) => HermesSystemUi(child: child!),
      home: Builder(
        key: _rootKey,
        builder: (context) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.storage_rounded, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.hermes_could_not_load_your_saved_connections,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.l10n
                        .the_local_connection_store_looks_damaged_you_can_reset_the(
                          error.runtimeType,
                        ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await ConnectionManager(prefs).resetConnections();
                        final retry = await createConnectionManager(prefs);
                        onRecovered(retry);
                      } catch (retryError) {
                        final rootContext = _rootKey.currentContext;
                        if (rootContext != null) {
                          // ignore: use_build_context_synchronously
                          ScaffoldMessenger.of(rootContext).showSnackBar(
                            SnackBar(
                              content: Builder(
                                builder: (snackContext) => Text(
                                  snackContext.l10n
                                      .reset_failed_the_secure_storage_may_need_reinstall(
                                        retryError,
                                      ),
                                ),
                              ),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.restart_alt),
                    label: Text(context.l10n.reset_saved_connections),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HermesApp extends StatefulWidget {
  final ConnectionManager connManager;
  final AndroidShareIntentService? shareIntents;
  final AndroidLaunchIntentService? launchIntents;
  // Optional boundaries keep root tests on the real owner and dispatchers.
  final GatewayTurnApplicationController? turnApplicationController;
  final TurnNotificationService? notifications;
  final MobilePushService? mobilePush;
  final Future<void> Function()? loadBackgroundPolicy;
  final ApiClient Function(SavedConnection)? notificationClientFactory;

  @visibleForTesting
  final Future<Session?> Function(SavedConnection, String)?
  testNotificationSessionLookup;
  @visibleForTesting
  final NextGenGateway Function(SavedConnection)? testNextGenGatewayFactory;

  const HermesApp({
    required this.connManager,
    this.shareIntents,
    this.launchIntents,
    this.turnApplicationController,
    this.notifications,
    this.mobilePush,
    this.loadBackgroundPolicy,
    this.notificationClientFactory,
    this.testNotificationSessionLookup,
    this.testNextGenGatewayFactory,
    super.key,
  });

  @override
  State<HermesApp> createState() => HermesAppState();

  static ThemeMode getThemeMode(SharedPreferences prefs) {
    final ng = prefs.getString(NextGenPreferences.themeModeKey);
    if (ng != null) {
      return switch (ng) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    }
    return ThemePreferenceStore(prefs).readMode();
  }

  static Future<void> setThemeMode(
    SharedPreferences prefs,
    ThemeMode mode,
  ) async {
    await ThemePreferenceStore(prefs).saveMode(mode);
    await NextGenPreferences.setThemeMode(prefs, mode);
  }

  static HermesPalette getThemePalette(SharedPreferences prefs) {
    return ThemePreferenceStore(prefs).readPalette();
  }

  static TextSizePreference getTextSizePreference(SharedPreferences prefs) {
    return TextSizePreferenceStore(prefs).read();
  }
}

class HermesAppState extends State<HermesApp> with WidgetsBindingObserver {
  late final _fleet = GatewayFleet(widget.connManager)..restore().ignore();
  late final GatewayTurnApplicationController _turnApplicationController;
  late final AutoMessagingService _autoMessaging;
  late final TurnNotificationService _notifications;
  late final MobilePushService _mobilePush;
  late final void Function(NotificationResponse) _notificationHandler;
  bool? _confirmedBackgroundPolicy;
  bool get _backgroundPolicyReady => _confirmedBackgroundPolicy != null;
  bool _rootFrameReady = false;
  bool _pushRouting = false;
  bool _pushDirty = false;
  String? _pushHintsSignature;
  int _notificationGeneration = 0;
  void Function()? _pendingNormalResponse;
  final _pendingApprovalResponses =
      <
        ({
          NotificationRoute route,
          SavedConnection connection,
          NotificationApprovalAuthority authority,
        })
      >[];

  /// Android foreground keep-alive: while the app is backgrounded with an
  /// unresolved chat turn, a foreground service holds the process so
  /// heartbeat timers keep firing and the WebSocket survives minimization.
  /// Bounded to active turns — an idle connection never earns a persistent
  /// notification.
  final ConnectionKeepAliveService _keepAlive = ConnectionKeepAliveService();

  /// Opt-in "keep the computer awake" policy (Dart-side, device-local).
  KeepAwakeController? _keepAwake;
  ShortcutsStore? _shortcutsStore;
  DesktopIntegration? _desktop;
  VoidCallback? _keepAwakePreferenceListener;

  Object? _keepAliveTurnActivityToken;
  bool _background = false;
  bool _closingTurnOwner = false;
  String? _ongoingSignature;
  final Set<String> _ongoingChats = {};
  Future<void> _ongoingWrites = Future<void>.value();

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _turnApplicationController =
        widget.turnApplicationController ?? GatewayTurnApplicationController();
    _notifications = widget.notifications ?? TurnNotificationService.shared;
    _mobilePush = widget.mobilePush ?? MobilePushService.shared;
    _notificationHandler = _handleNotificationResponse;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _background = lifecycle != null && lifecycle != AppLifecycleState.resumed;
    _keepAlive.onPolicyChanged(false);
    _turnApplicationController.setLifecycle(
      background: _background,
      backgroundWorkEnabled: false,
    );
    _keepAlive.onAppLifecycleState(
      lifecycle ?? AppLifecycleState.resumed,
      hasActiveTurn: _hasActiveTurn,
    );
    _keepAliveTurnActivityToken = _turnApplicationController
        .addTurnActivityListener(_onTurnActivityChanged);
    nextGenTurnActive.addListener(_onTurnActivityChanged);
    backgroundWorkEnabled.addListener(_onBackgroundWorkPolicyChanged);
    BackgroundWorkPrefsStore.pendingChoice.addListener(
      _onBackgroundWorkPolicyChanged,
    );
    BackgroundWorkPrefsStore.confirmedChanges.addListener(
      _onBackgroundWorkPolicyConfirmed,
    );
    notificationPrefs.addListener(_syncOngoingChats);
    _mobilePush.addListener(_onMobilePushChanged);
    unawaited(HermesDeepLinkService.shared.initialize());
    _keepAwake = KeepAwakeController(
      adapter: const MethodChannelKeepAwakeAdapter(),
      store: KeepAwakePolicyStore(widget.connManager.prefs),
      background:
          lifecycle == AppLifecycleState.paused ||
          lifecycle == AppLifecycleState.detached,
    )..setWorking(_hasActiveTurn);
    _shortcutsStore = ShortcutsStore(widget.connManager.prefs);
    if (isDesktopOs) {
      _desktop = DesktopIntegration(
        preferences: widget.connManager.prefs,
        connections: widget.connManager.getConnections,
        openOwner: _openQuickEntryOwner,
      )..start();
    }
    _keepAwakePreferenceListener = () {
      _keepAwake?.refreshFromStore();
    };
    keepAwakePolicyChanges.addListener(_keepAwakePreferenceListener!);
    _turnApplicationController.conversationTarget = (c, id) =>
        TurnNotificationService.conversationTarget(widget.connManager, c, id);
    _autoMessaging = AutoMessagingService(
      manager: widget.connManager,
      turns: _turnApplicationController,
      onOpen: (c, id) => _openNotificationSession(c, id),
    );
    _autoMessaging.initialize();
    notificationResponseHandler = _notificationHandler;
    ConnectionMutationBarrier.addListener(_pruneApprovalActions);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final initialGeneration = _notificationGeneration;
      _rootFrameReady = true;
      unawaited(_loadBackgroundPolicy());
      unawaited(NotificationPrefsStore.load());
      unawaited(HandsFreePreferenceStore.load());
      unawaited(AutoSpeakRepliesStore.load());
      unawaited(BargeInPreferenceStore.load());
      unawaited(PromptCacheUiPreferenceStore.load());
      _restoreNormalSessions();
      unawaited(
        _mobilePush.initialize(widget.connManager).catchError((Object _) {}),
      );
      _onMobilePushChanged();
      _resumeNormalNotificationResponses();
      unawaited(_initializeForegroundNotifications());
      // After the handler is set: a connector tap that cold-started Ares.
      unawaited(ConnectorPush.instance.initialize().catchError((Object _) {}));
      final initial = await _notifications.takeInitialNotificationResponse();
      if (initial != null &&
          mounted &&
          initialGeneration == _notificationGeneration) {
        _notificationHandler(initial);
      }
    });
  }

  Future<void> _loadBackgroundPolicy() async {
    try {
      await (widget.loadBackgroundPolicy?.call() ??
          BackgroundWorkPrefsStore.load());
      if (!mounted || _closingTurnOwner) return;
      _confirmedBackgroundPolicy = BackgroundWorkPrefsStore.confirmedEnabled;
      _onBackgroundWorkPolicyChanged();
    } catch (_) {
      // Unknown policy stays disabled until an explicit read or save succeeds.
    }
  }

  bool get _hasActiveTurn =>
      _turnApplicationController.hasActiveTurn || nextGenTurnActive.value;

  bool get _protectBackgroundWork =>
      _confirmedBackgroundPolicy == true &&
      !BackgroundWorkPrefsStore.pendingChoice.value &&
      backgroundWorkEnabled.value;

  Future<void> _initializeForegroundNotifications() async {
    await _notifications.ensureInitialized(refreshPermission: false);
    if (!mounted || _closingTurnOwner || _background) return;
    await _notifications.ensureInitialized(
      requestPermission: true,
      refreshPermission: false,
    );
    if (!mounted || _closingTurnOwner || _background) return;
    await _notifications.refreshAuthorization();
    if (!mounted || _closingTurnOwner) return;
    _ongoingSignature = null;
    _syncOngoingChats();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _background = false;
      unawaited(AndroidUserCaStore.load());
      _restoreNormalSessions();
      if (_rootFrameReady) {
        if (!_backgroundPolicyReady) unawaited(_loadBackgroundPolicy());
        unawaited(_initializeForegroundNotifications());
        _onMobilePushChanged();
        _resumeNormalNotificationResponses();
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _background = true;
    }
    _turnApplicationController.setLifecycle(
      background: _background,
      backgroundWorkEnabled: _protectBackgroundWork,
    );
    _syncOngoingChats();
    _keepAlive.onAppLifecycleState(state, hasActiveTurn: _hasActiveTurn);
    if (state == AppLifecycleState.resumed) {
      _keepAwake?.setBackground(false);
      // A server-push notification tap resumes the activity: route it.
      unawaited(ConnectorPush.instance.initialize().catchError((Object _) {}));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _keepAwake?.setBackground(true);
    }
  }

  /// A notice about a notification tap that could not open its chat. Kept
  /// until a foreground frame with a messenger can show it, so a cold start
  /// or a tap handled while still paused does not lose the explanation.
  String Function(AppLocalizations l10n)? _pendingNotificationNotice;

  void _showNotificationNotice(String Function(AppLocalizations l10n) text) {
    _pendingNotificationNotice = text;
    _flushNotificationNotice();
  }

  void _flushNotificationNotice() {
    final text = _pendingNotificationNotice;
    if (text == null || !mounted || _closingTurnOwner) return;
    if (_background || !_rootFrameReady) return;
    final context = _navigatorKey.currentContext;
    final messenger = context == null
        ? null
        : ScaffoldMessenger.maybeOf(context);
    if (context == null || messenger == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(_pendingNotificationNotice, text)) {
          _flushNotificationNotice();
        }
      });
      return;
    }
    _pendingNotificationNotice = null;
    messenger.showSnackBar(SnackBar(content: Text(text(context.l10n))));
  }

  void _pruneApprovalActions() {
    _pendingApprovalResponses.removeWhere(
      (entry) => !entry.authority.isCurrent,
    );
    prunePendingNotificationApprovals();
  }

  void _resumeNormalNotificationResponses() {
    _flushNotificationNotice();
    final pending = _pendingNormalResponse;
    _pendingNormalResponse = null;
    final approvals = List.of(_pendingApprovalResponses);
    _pendingApprovalResponses.clear();
    pending?.call();
    for (final entry in approvals) {
      _dispatchApprovalToNextGen(
        entry.route,
        entry.connection,
        entry.authority,
      );
    }
  }

  void _restoreNormalSessions() {
    _pruneApprovalActions();
    final connections = widget.connManager.getConnections();
    for (final connection in connections) {
      if (DesktopGatewayClient.endpointDigestFor(connection) == null) continue;
      try {
        final session = _turnApplicationController.normalSessionFor(connection);
        unawaited(session.ready.catchError((Object _) {}));
      } on StateError {
        // A Tailscale-enabled connection may still be awaiting its recoverable
        // activation screen. Its transport must stay fail-closed without
        // aborting startup, notifications, or every other saved connection.
      }
    }
    _turnApplicationController.retainConnections(
      connections.map((connection) => connection.id).toSet(),
    );
  }

  void _onTurnActivityChanged() {
    if (_closingTurnOwner) return;
    _keepAlive.onTurnActivityChanged(_hasActiveTurn);
    _syncOngoingChats();
    _keepAwake?.setWorking(_hasActiveTurn);
  }

  void _onBackgroundWorkPolicyConfirmed() {
    if (!mounted || _closingTurnOwner) return;
    _confirmedBackgroundPolicy = BackgroundWorkPrefsStore.confirmedEnabled;
    _onBackgroundWorkPolicyChanged();
  }

  void _onBackgroundWorkPolicyChanged() {
    if (_closingTurnOwner) return;
    final enabled = _protectBackgroundWork;
    _keepAlive.onPolicyChanged(enabled);
    _turnApplicationController.setLifecycle(
      background: _background,
      backgroundWorkEnabled: enabled,
    );
    _syncOngoingChats();
  }

  void _syncOngoingChats() {
    if (_closingTurnOwner) return;
    final activities = _turnApplicationController.activeChatActivities.toList()
      ..sort(
        (a, b) => '${a.connectionId}:${a.localSessionId}'.compareTo(
          '${b.connectionId}:${b.localSessionId}',
        ),
      );
    final signature = jsonEncode([
      _background,
      _protectBackgroundWork,
      notificationPrefs.value.toJson(),
      for (final activity in activities)
        [
          activity.connectionId,
          activity.localSessionId,
          activity.storedSessionId,
          activity.title,
          activity.turnId,
          activity.status,
        ],
    ]);
    if (signature == _ongoingSignature) return;
    _ongoingSignature = signature;
    _ongoingWrites = _ongoingWrites
        .then((_) async {
          if (_closingTurnOwner) return;
          final service = _notifications;
          final current = _turnApplicationController.activeChatActivities
              .toList();
          final desired = <String>{};
          var failed = false;
          for (final activity in current.where(
            (_) =>
                _background &&
                _protectBackgroundWork &&
                notificationPrefs.value.enabled,
          )) {
            if (_closingTurnOwner) break;
            final key = jsonEncode([
              activity.connectionId,
              activity.localSessionId,
            ]);
            desired.add(key);
            _ongoingChats.add(key);
            try {
              await service.showOngoingChat(
                origin: _connectionById(activity.connectionId),
                connectionId: activity.connectionId,
                localSessionId: activity.localSessionId,
                storedSessionId: activity.storedSessionId,
                title: activity.title,
                turnId: activity.turnId,
                status: activity.status,
              );
            } catch (_) {
              failed = true;
            }
          }
          for (final stale in _ongoingChats.difference(desired)) {
            if (!await _cancelTrackedOngoingChat(stale)) failed = true;
          }
          if (failed && _ongoingSignature == signature) {
            _ongoingSignature = null;
          }
        })
        .catchError((Object _) {
          if (_ongoingSignature == signature) _ongoingSignature = null;
        });
  }

  Future<bool> _cancelTrackedOngoingChat(String key) async {
    try {
      final identity = jsonDecode(key) as List;
      await _notifications.cancelOngoingChat(
        connectionId: identity[0] as String,
        localSessionId: identity[1] as String,
      );
      _ongoingChats.remove(key);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _onMobilePushChanged() {
    if (!_rootFrameReady || !mounted || _closingTurnOwner) return;
    final signature = jsonEncode([
      _mobilePush.connectionId,
      _mobilePush.events,
    ]);
    if (_pushHintsSignature != signature) {
      _pushHintsSignature = signature;
      final connection = _connectionById(_mobilePush.connectionId);
      if (connection != null && _mobilePush.active) {
        final normal = _turnApplicationController.normalSessionFor(connection);
        unawaited(
          normal.ready
              .then<void>((_) {
                if (!mounted ||
                    _closingTurnOwner ||
                    _pushHintsSignature != signature ||
                    !_mobilePush.active ||
                    !_connectionIsCurrent(connection)) {
                  return;
                }
                for (final event in _mobilePush.events) {
                  final id = event['session_id'];
                  if (id is String) normal.findChat(id)?.requestRecovery();
                }
              })
              .catchError((Object _) {}),
        );
      }
    }
    if (_background) return;
    if (_pushRouting && _mobilePush.hasPendingTap) ++_notificationGeneration;
    _pushDirty = true;
    if (_pushRouting) return;
    unawaited(_drainPushRoutes());
  }

  Future<void> _drainPushRoutes() async {
    _pushRouting = true;
    try {
      while (_pushDirty && mounted && !_closingTurnOwner && !_background) {
        _pushDirty = false;
        final generation = _notificationGeneration;
        final route = await _mobilePush.takePendingNotificationRoute();
        if (!mounted || _closingTurnOwner) return;
        if (generation != _notificationGeneration) continue;
        if (route == null) continue;
        if (route.roomId != null) {
          await _openNotificationGroup(route, generation);
          continue;
        }
        await _openNotificationSession(
          route.connection,
          route.sessionId,
          pushRoute: route,
        );
      }
    } catch (_) {
      // Optional native push failure must not break normal notification taps.
    } finally {
      _pushRouting = false;
      if (_pushDirty && mounted && !_closingTurnOwner && !_background) {
        _onMobilePushChanged();
      }
    }
  }

  Future<void> _openNotificationGroup(
    MobilePushRoute route,
    int generation,
  ) async {
    final connection = route.connection;
    bool current() =>
        mounted &&
        !_closingTurnOwner &&
        !_background &&
        generation == _notificationGeneration &&
        _connectionIsCurrent(connection) &&
        !ConnectionMutationBarrier.isPending(connection.id);
    if (!current() || !await _mobilePush.isRouteCurrent(route) || !current()) {
      return;
    }
    final gateway = NextGenGateway(connection);
    final pane = gateway.workspace.pane();
    var handedOff = false;
    try {
      final target = await pane.bind(gateway.workspace.route());
      if (!current() ||
          !await _mobilePush.isRouteCurrent(route) ||
          !current()) {
        return;
      }
      final state = await target.roomState(route.roomId!);
      if (!current() ||
          state.room.roomId != route.roomId ||
          !await _mobilePush.isRouteCurrent(route) ||
          !current()) {
        return;
      }
      final context = _navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      final opened = openBotRoom(
        context: context,
        owner: gateway.workspace,
        route: gateway.workspace.route(),
        connection: connection,
        room: state.room,
      );
      handedOff = true;
      unawaited(opened.whenComplete(gateway.dispose));
    } catch (_) {
      // An unsupported, inaccessible or revoked room never falls back to a
      // private member's chat or a room-shaped session identifier.
    } finally {
      pane.close();
      if (!handedOff) gateway.dispose();
    }
  }

  bool _connectionIsCurrent(SavedConnection connection) {
    final current = _connectionById(connection.id);
    if (current == null) return false;
    if (MobilePushService.binding(current) ==
        MobilePushService.binding(connection)) {
      return true;
    }
    if (!supportsServerProfileSwitching(current) ||
        !supportsServerProfileSwitching(connection)) {
      return false;
    }
    final originProfile = normalizeServerProfile(connection.gatewayProfile);
    final projected = current.copyWith(
      gatewayProfile: originProfile,
      clearGatewayProfile: originProfile == null,
    );
    return MobilePushService.binding(projected) ==
        MobilePushService.binding(connection);
  }

  SavedConnection? _resolveNotificationOrigin(
    SavedConnection saved,
    NotificationRoute route,
  ) {
    final SavedConnection candidate;
    if (route.hasOriginProfile) {
      final targetProfile = normalizeServerProfile(route.originProfile);
      final savedProfile = normalizeServerProfile(saved.gatewayProfile);
      if (targetProfile == savedProfile) {
        candidate = saved;
      } else if (supportsServerProfileSwitching(saved)) {
        candidate = saved.copyWith(
          gatewayProfile: targetProfile,
          clearGatewayProfile: targetProfile == null,
        );
      } else {
        return null;
      }
    } else {
      candidate = saved;
    }
    if (route.hasProvenance &&
        !NotificationApprovalAuthority.matchesOrigin(
          candidate,
          route.approvalAccount,
          route.approvalMutation,
        )) {
      return null;
    }
    return candidate;
  }

  void _dispatchApprovalToNextGen(
    NotificationRoute route,
    SavedConnection connection,
    NotificationApprovalAuthority authority,
  ) {
    if (!mounted || _closingTurnOwner || !authority.isCurrent) return;
    if (routeNotificationAnswerToNextGen(
      connectionId: connection.id,
      profile: connection.gatewayProfile,
      hasProfile: true,
      sessionId: route.sessionId,
      requestId: route.requestId,
      choice: route.approvalChoice,
      authority: authority,
    )) {
      routeNotificationToNextGen(
        connection.id,
        route.sessionId,
        profile: connection.gatewayProfile,
        hasProfile: true,
        accountBinding: route.approvalAccount,
        originMutation: route.approvalMutation,
      );
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    if (!mounted || _closingTurnOwner) return;
    if (response is WindowsToastResponse &&
        !response.target.isFreeModelsRoute) {
      final target = response.target;
      final connection = target.resolve(_connectionById(target.connectionId));
      if (connection == null) return;
      void open() {
        final resolved = target.resolve(_connectionById(connection.id));
        if (resolved == null) return;
        unawaited(
          _openNotificationSession(
            resolved,
            target.sessionId,
            windowsTarget: target,
          ).catchError((Object _) {}),
        );
      }

      if (_background || !_rootFrameReady) {
        _pendingNormalResponse = open;
      } else {
        open();
      }
      return;
    }
    _pruneApprovalActions();
    final route = NotificationRoute.fromResponse(response);
    final prefs = widget.connManager.prefs;
    final resolution = NotificationTapResolution.resolve(
      connectionId: route.connectionId,
      connections: widget.connManager.getConnections(),
      lastConnectionId:
          NextGenPreferences.currentConnectionId(prefs) ??
          prefs.getString(NextGenPreferences.classicLastConnectionKey),
    );
    if (resolution.outcome == NotificationTapOutcome.connectionMissing) {
      _showNotificationNotice((l10n) => l10n.notification_connection_missing);
      return;
    }
    final saved = resolution.connection;
    if (saved == null) return;
    final connection = _resolveNotificationOrigin(saved, route);
    if (connection == null) return;
    final manager = widget.connManager;

    if (route.approvalChoice != null) {
      final authority = NotificationApprovalAuthority.capture(
        connection: connection,
        accountBinding: route.approvalAccount,
        originMutation: route.approvalMutation,
        owner: Object(),
        ownerIsCurrent: () =>
            mounted &&
            !_closingTurnOwner &&
            identical(widget.connManager, manager) &&
            _connectionIsCurrent(connection),
        refresh: () async {
          await manager.prefs.reload();
          await manager.refreshConnectionCredentials(connection.id);
          return _connectionIsCurrent(connection);
        },
      );
      if (authority == null) {
        // Reject untrusted/legacy approval actions without proof.
        return;
      }
      if (_background || !_rootFrameReady) {
        final duplicate = _pendingApprovalResponses.any(
          (entry) =>
              entry.route.sessionId == route.sessionId &&
              entry.route.requestId == route.requestId &&
              entry.authority.sameCapture(authority),
        );
        if (!duplicate) {
          _pendingApprovalResponses.add((
            route: route,
            connection: connection,
            authority: authority,
          ));
        }
      } else {
        _dispatchApprovalToNextGen(route, connection, authority);
      }
      return;
    }

    void openTap() {
      if (!mounted ||
          _closingTurnOwner ||
          ConnectionMutationBarrier.isPending(connection.id) ||
          !_connectionIsCurrent(connection)) {
        return;
      }
      if (route.isFreeModelsRoute) {
        routeFreeModelsNotificationToNextGen(
          connectionId: connection.id,
          profile: connection.gatewayProfile,
          hasProfile: route.hasOriginProfile || route.hasProvenance,
          accountBinding: route.approvalAccount,
          originMutation: route.approvalMutation,
          provider: route.freeModelsProvider,
          modelId: route.freeModelsModelId,
          filter: route.freeModelsFilter,
        );
        return;
      }
      if (!routeNotificationToNextGen(
            connection.id,
            route.sessionId,
            profile: connection.gatewayProfile,
            hasProfile: route.hasOriginProfile || route.hasProvenance,
            accountBinding: route.approvalAccount,
            originMutation: route.approvalMutation,
          ) &&
          (route.sessionId == null || route.sessionId!.isEmpty)) {
        nextGenConnectionRequest.value = connection.id;
      }
    }

    if (_background || !_rootFrameReady) {
      _pendingNormalResponse = openTap;
    } else {
      openTap();
    }
  }

  SavedConnection? _connectionById(String? id) {
    if (id == null || id.isEmpty) return null;
    return widget.connManager
        .getConnections()
        .where((connection) => connection.id == id)
        .firstOrNull;
  }

  /// A quick-entry hand-back waits in the deep-link service for [connection]:
  /// switch NextGen to that connection so its main page consumes the owned link.
  void _openQuickEntryOwner(SavedConnection connection) {
    if (!mounted || _closingTurnOwner) return;
    nextGenConnectionRequest.value = connection.id;
  }

  /// Opens the chat a notification or push route was about inside NextGen.
  Future<void> _openNotificationSession(
    SavedConnection connection,
    String? sessionId, {
    MobilePushRoute? pushRoute,
    WindowsToastTarget? windowsTarget,
  }) async {
    if (!mounted ||
        _closingTurnOwner ||
        ConnectionMutationBarrier.isPending(connection.id) ||
        !_connectionIsCurrent(connection)) {
      return;
    }
    if (routeNotificationToNextGen(
      connection.id,
      sessionId,
      profile: connection.gatewayProfile,
      hasProfile: true,
      target: windowsTarget,
    )) {
      return;
    }
    if (pushRoute == null && windowsTarget == null) {
      nextGenConnectionRequest.value = connection.id;
    }
  }

  Future<void> setTextSizePreference(TextSizePreference preference) async {
    await TextSizePreferenceStore(widget.connManager.prefs).save(preference);
    if (mounted) setState(() {});
  }

  Future<void> setThemePalette(HermesPalette palette) async {
    try {
      await ThemePreferenceStore(widget.connManager.prefs).savePalette(palette);
      await NextGenPreferences.setAccent(
        widget.connManager.prefs,
        NextGenPreferences.mapClassicPalette(palette),
      );
    } finally {
      refreshAppearancePreferences();
    }
  }

  Future<void> setLocale(Locale? locale) async {
    await LocalePreference.save(widget.connManager.prefs, locale);
    refreshAppearancePreferences();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    try {
      await ThemePreferenceStore(widget.connManager.prefs).saveMode(mode);
      await NextGenPreferences.setThemeMode(widget.connManager.prefs, mode);
    } finally {
      refreshAppearancePreferences();
    }
  }

  /// Re-read preferences after a backup import without replacing the Navigator.
  void refreshAppearancePreferences() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NextGenLook.instance,
      builder: (context, _) => _buildApp(context),
    );
  }

  Widget _buildApp(BuildContext context) {
    final look = NextGenLook.instance;
    return MaterialApp(
      navigatorKey: _navigatorKey,
      navigatorObservers: [handsFreeRouteObserver],
      onGenerateTitle: (context) => context.l10n.hermes_agent,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: preferredSupportedLocales(),
      locale: LocalePreference.read(widget.connManager.prefs),
      localeListResolutionCallback: resolvePreferredLocale,
      themeMode: look.themeMode,
      theme: nextGenTheme(Brightness.light, look),
      darkTheme: nextGenTheme(Brightness.dark, look),
      builder: (context, child) {
        final systemMediaQuery = MediaQuery.of(context);
        final preference = HermesApp.getTextSizePreference(
          widget.connManager.prefs,
        );
        return PresentationRoot(
          preferences: widget.connManager.prefs,
          child: HermesSystemUi(
            child: MediaQuery(
              data: systemMediaQuery.copyWith(
                textScaler: preference.applyTo(systemMediaQuery.textScaler),
              ),
              child: KeyboardInsetGuard(
                child: FleetScope(
                  fleet: _fleet,
                  child: ExpandedWindowSideInsets(
                    child: DesktopShortcuts(
                      store: _shortcutsStore,
                      child: ServiceStringsScope(
                        child: NgLocalizationScope(
                          child: NgIconScaleScope(child: child!),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: WhatsNewGate(
        prefs: widget.connManager.prefs,
        child: NextGenHome(
          connManager: widget.connManager,
          testGatewayFactory: widget.testNextGenGatewayFactory,
          shareIntents: widget.shareIntents,
          launchIntents: widget.launchIntents,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final token = _keepAliveTurnActivityToken;
    _closingTurnOwner = true;
    _fleet.dispose();
    _autoMessaging.dispose();
    _pendingNormalResponse = null;
    _pendingApprovalResponses.clear();
    ConnectionMutationBarrier.removeListener(_pruneApprovalActions);
    prunePendingNotificationApprovals();
    ++_notificationGeneration;
    _mobilePush.removeListener(_onMobilePushChanged);
    notificationPrefs.removeListener(_syncOngoingChats);
    if (identical(notificationResponseHandler, _notificationHandler)) {
      notificationResponseHandler = null;
    }
    nextGenTurnActive.removeListener(_onTurnActivityChanged);
    backgroundWorkEnabled.removeListener(_onBackgroundWorkPolicyChanged);
    BackgroundWorkPrefsStore.pendingChoice.removeListener(
      _onBackgroundWorkPolicyChanged,
    );
    BackgroundWorkPrefsStore.confirmedChanges.removeListener(
      _onBackgroundWorkPolicyConfirmed,
    );
    if (token != null) {
      _turnApplicationController.removeTurnActivityListener(token);
      _keepAliveTurnActivityToken = null;
    }
    final keepAwakeListener = _keepAwakePreferenceListener;
    if (keepAwakeListener != null) {
      keepAwakePolicyChanges.removeListener(keepAwakeListener);
    }
    _keepAwake?.dispose();
    _keepAwake = null;
    unawaited(_desktop?.dispose());
    _desktop = null;
    unawaited(_keepAlive.stop());
    unawaited(_turnApplicationController.close());
    unawaited(
      _ongoingWrites
          .then<void>((_) async {
            for (final key in _ongoingChats.toList()) {
              await _cancelTrackedOngoingChat(key);
            }
          })
          .catchError((Object _) {}),
    );
    super.dispose();
  }
}

/// Brand header used across screens.
class HermesHeader extends StatelessWidget {
  final String? subtitle;
  const HermesHeader({super.key, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final tokens = HermesTokens.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.accent, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'ARES',
            style: TextStyle(
              fontFamily: 'Cinzel',
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: tokens.accent,
              letterSpacing: 6,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 13,
                color: tokens.muted,
                letterSpacing: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
