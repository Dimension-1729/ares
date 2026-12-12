// Host browser: a live picture of the browser Hermes drives on its own
// computer (the `ares_browser_view` Hermes plugin over the profile's Camofox),
// with optional control. Watch-only until the user switches Control on: the
// browser has no takeover lease, so input here can interleave with Hermes'.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/screens/host_operations_screen.dart';
import '../../core/services/connection_manager.dart';
import '../../core/services/ws_client.dart' show JsonRpcError;
import '../data/nextgen_gateway.dart';
import '../data/server_plugins.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'host_browser_image_viewer.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

/// Setup guide for a Hermes server without the plugin.
const hostBrowserGuideUrl =
    'https://github.com/rusty4444/ares/blob/$aresHostBrowserPluginRef/docs/host-browser-view.md';

/// Where the server downloads the plugin from: this repository, the plugin's
/// folder, at the one commit this build of Ares was tested with. A moving
/// branch is never installed.
const hostBrowserPluginSource =
    'rusty4444/ares#hermes_plugins/ares_browser_view';
const hostBrowserPluginRef = aresHostBrowserPluginRef;

/// Asks the connected Hermes to install the plugin. Tests supply a fake.
abstract class HostBrowserSetup {
  /// Completes when the server has placed and enabled the plugin; throws
  /// with the server's own reason otherwise.
  Future<void> install();
}

class _GatewayHostBrowserSetup implements HostBrowserSetup {
  _GatewayHostBrowserSetup(this._gateway);
  final NextGenGateway _gateway;

  @override
  Future<void> install() async {
    final result = await _gateway.call('plugins.manage', const {
      'action': 'install',
      'identifier': hostBrowserPluginSource,
      'ref': hostBrowserPluginRef,
      'enable': true,
    }, timeout: const Duration(minutes: 3));
    if (result['ok'] == false) {
      throw StateError('${result['error'] ?? result['message'] ?? ''}');
    }
  }
}

/// Where the page reads the host browser from. Tests supply a fake.
abstract class HostBrowserSource {
  Future<HostBrowserStatus> status();
  Future<List<HostBrowserTab>> tabs();
  Future<HostBrowserFrame?> frame(
    HostBrowserTab tab, {
    String? etag,
    required int width,
  });
  Future<void> input(HostBrowserTab tab, HostBrowserInput input);
}

class _DashboardHostBrowser implements HostBrowserSource {
  _DashboardHostBrowser(this._dashboard, this._check);
  final DashboardClient _dashboard;
  final void Function() _check;

  @override
  Future<HostBrowserStatus> status() =>
      _dashboard.hostBrowserStatus(check: _check);
  @override
  Future<List<HostBrowserTab>> tabs() =>
      _dashboard.hostBrowserTabs(check: _check);
  @override
  Future<HostBrowserFrame?> frame(
    HostBrowserTab tab, {
    String? etag,
    required int width,
  }) =>
      _dashboard.hostBrowserFrame(tab, etag: etag, width: width, check: _check);
  @override
  Future<void> input(HostBrowserTab tab, HostBrowserInput input) =>
      _dashboard.hostBrowserInput(tab, input, check: _check);
}

class _Stale implements Exception {
  const _Stale();
}

/// Slides the host browser view up over the chat. [dashboard] names the
/// gateway to read when the sheet has no [NgScope] above it.
Future<void> showNgHostBrowserSheet(
  BuildContext context, {
  DashboardClient? dashboard,
  @visibleForTesting HostBrowserSource? source,
}) => showNgSheet<void>(
  context,
  builder: (context) => SizedBox(
    key: const ValueKey('host-browser-sheet'),
    height: MediaQuery.sizeOf(context).height * 0.7,
    child: NgHostBrowserPage(
      embedded: true,
      dashboard: dashboard,
      source: source,
    ),
  ),
);

class NgHostBrowserPage extends StatefulWidget {
  const NgHostBrowserPage({
    super.key,
    this.source,
    this.openGuide,
    this.embedded = false,
    this.dashboard,
    this.setup,
    this.openHost,
  });

  @visibleForTesting
  final HostBrowserSetup? setup;

  /// Opens the Host page, where the gateway is restarted. Tests supply one.
  @visibleForTesting
  final VoidCallback? openHost;

  /// Without the page chrome, for the slide-up sheet in a chat.
  final bool embedded;

  /// The gateway to read; the surrounding [NgScope]'s when null.
  final DashboardClient? dashboard;

  @visibleForTesting
  final HostBrowserSource? source;

  @visibleForTesting
  final Future<void> Function(Uri url)? openGuide;

  /// Picture refresh while the page keeps changing, and the slowest refresh
  /// while it stays the same.
  static const fastPoll = Duration(milliseconds: 600);
  static const slowPoll = Duration(milliseconds: 2000);
  static const tabsPoll = Duration(seconds: 4);
  static const statusRetry = Duration(seconds: 5);
  static const afterClose = Duration(milliseconds: 300);

  @override
  State<NgHostBrowserPage> createState() => _NgHostBrowserPageState();
}

class _NgHostBrowserPageState extends State<NgHostBrowserPage>
    with WidgetsBindingObserver {
  HostBrowserSource? _source;
  Object? _owner;
  int _inputEpoch = 0;
  int _generation = 0;

  HostBrowserStatus? _status;
  List<HostBrowserTab> _tabs = const [];
  String? _selected;
  HostBrowserFrame? _frame;
  String? _frameTab;
  String? _frameOwner;
  Object? _error;

  Timer? _timer;
  bool _busy = false;
  bool _again = false;
  bool _resumed = true;
  bool _onScreen = true;

  /// Whether the tab list has been read, and how long ago (counted from the
  /// waits between reads, so it needs no clock).
  bool _tabsRead = false;
  Duration _tabsAge = Duration.zero;
  Duration _interval = NgHostBrowserPage.fastPoll;
  int _frameWidth = 1280;

  /// The server installing the plugin, what it said when it refused, and
  /// whether it installed it during this visit.
  HostBrowserSetup? _setup;
  bool _installing = false;
  bool _installed = false;
  String? _installError;

  bool _control = false;
  Future<void> _inputs = Future.value();
  final _text = TextEditingController();
  final _address = TextEditingController();
  final _addressFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindOwner();
    // Poll only while this route is the one on screen and its tickers run:
    // a covered or offstage page must not keep asking for pictures.
    final onScreen =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _onScreen = onScreen;
    if (!onScreen) {
      _timer?.cancel();
      _timer = null;
    }
    _kick();
  }

  @override
  void didUpdateWidget(NgHostBrowserPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bindOwner();
    _kick();
  }

  void _bindOwner() {
    final owner =
        widget.source ?? widget.dashboard ?? NgScope.of(context).gateway;
    if (identical(owner, _owner)) return;
    _owner = owner;
    _generation++;
    _inputEpoch++;
    _timer?.cancel();
    _timer = null;
    _busy = false;
    _again = false;
    _status = null;
    _tabs = const [];
    _selected = null;
    _frame = null;
    _frameTab = null;
    _frameOwner = null;
    _error = null;
    _tabsRead = false;
    _tabsAge = Duration.zero;
    _interval = NgHostBrowserPage.fastPoll;
    _control = false;
    _inputs = Future.value();
    _text.clear();
    _address.clear();
    _installed = false;
    _installing = false;
    _installError = null;
    final generation = _generation;
    _source =
        widget.source ??
        _DashboardHostBrowser(
          widget.dashboard ?? NgScope.of(context).gateway.dashboard,
          () {
            if (!mounted || generation != _generation) throw const _Stale();
          },
        );
    _setup =
        widget.setup ??
        switch (NgScope.maybeOf(context)) {
          final scope? => _GatewayHostBrowserSetup(scope.gateway),
          null => null,
        };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    _resumed = resumed;
    if (resumed) {
      _kick();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _text.dispose();
    _address.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  bool get _active => mounted && _resumed && _onScreen;

  /// Whether polling should run at all: an absent plugin or a hard error
  /// waits for the user's Try again.
  bool get _polling =>
      _active && _error == null && (_status == null || _status!.installed);

  void _kick([Duration delay = Duration.zero]) {
    if (!_polling) return;
    if (_busy) {
      _again = true;
      return;
    }
    _schedule(delay);
  }

  /// Runs the next read after [delay]; at once (after the current work) when
  /// it is zero, so a first load or a follow-up read waits on no clock.
  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = null;
    if (delay == Duration.zero) {
      scheduleMicrotask(() {
        if (mounted) unawaited(_tick());
      });
    } else {
      _timer = Timer(delay, _tick);
    }
  }

  HostBrowserTab? get _tab {
    for (final tab in _tabs) {
      if (tab.id == _selected) return tab;
    }
    return _tabs.isEmpty ? null : _tabs.first;
  }

  Future<void> _tick() async {
    if (!_polling || _busy) return;
    final source = _source;
    if (source == null) return;
    final generation = _generation;
    bool current() => mounted && generation == _generation;
    _busy = true;
    _again = false;
    var next = _interval;
    HostBrowserTab? requestedTab;
    bool frameCurrent() =>
        requestedTab == null ||
        (_tab?.id == requestedTab.id && _tab?.owner == requestedTab.owner);
    try {
      var status = _status;
      if (status == null || !status.ready) {
        status = await source.status();
        if (!current()) return;
        setState(() => _status = status);
        if (!status.installed) return;
        if (!status.ready) {
          next = NgHostBrowserPage.statusRetry;
          return;
        }
      }
      if (!_tabsRead || _tabsAge >= NgHostBrowserPage.tabsPoll) {
        final tabs = await source.tabs();
        if (!current()) return;
        _tabsRead = true;
        _tabsAge = Duration.zero;
        setState(() {
          _tabs = tabs;
          final tab = _tab;
          _selected = tab?.id;
          if (tab == null) {
            _frame = null;
            _frameTab = null;
          } else if (!_addressFocus.hasFocus && _address.text != tab.url) {
            _address.text = tab.url;
          }
        });
      }
      final tab = _tab;
      if (tab == null) {
        next = NgHostBrowserPage.tabsPoll;
        return;
      }
      requestedTab = tab;
      final same = _frameTab == tab.id && _frameOwner == tab.owner;
      final frame = await source.frame(
        tab,
        etag: same ? _frame?.etag : null,
        width: _frameWidth,
      );
      if (!current() || _tab?.id != tab.id || _tab?.owner != tab.owner) return;
      if (frame == null) {
        // Unchanged: ease off, up to the slow rate.
        final slower = _interval * 1.5;
        _interval = slower > NgHostBrowserPage.slowPoll
            ? NgHostBrowserPage.slowPoll
            : slower;
      } else {
        _interval = NgHostBrowserPage.fastPoll;
        setState(() {
          _frame = frame;
          _frameTab = tab.id;
          _frameOwner = tab.owner;
        });
      }
      next = _interval;
    } on _Stale {
      return;
    } on HostBrowserException catch (e) {
      if (!current() || !frameCurrent()) return;
      if (e.tabGone) {
        // Closed under us: read the list again at once.
        setState(() {
          _tabs = [
            for (final t in _tabs)
              if (t.id != _selected) t,
          ];
          _selected = null;
          _frame = null;
          _frameTab = null;
        });
        _tabsRead = false;
        // Soon, not at once: a server that keeps listing a tab it cannot
        // show must not be asked in a tight loop.
        next = NgHostBrowserPage.afterClose;
      } else if (e.browserDown) {
        setState(() => _status = null);
        next = NgHostBrowserPage.statusRetry;
      } else {
        setState(() => _error = e);
      }
    } catch (e) {
      if (current() && frameCurrent()) setState(() => _error = e);
    } finally {
      if (current()) _busy = false;
      if (current() && _polling) {
        final wait = _again ? Duration.zero : next;
        _tabsAge += wait;
        _schedule(wait);
      }
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _status = null;
      _tabsRead = false;
    });
    _kick();
  }

  void _select(String id) {
    if (id == _selected) return;
    _inputEpoch++;
    setState(() {
      _selected = id;
      _frame = null;
      _frameTab = null;
      final tab = _tab;
      if (tab != null) _address.text = tab.url;
    });
    _interval = NgHostBrowserPage.fastPoll;
    _kick();
  }

  /// Inputs go out one at a time, in order; the picture is read again after
  /// each so the user sees the result.
  void _send(HostBrowserInput input) {
    final tab = _tab;
    final source = _source;
    if (tab == null ||
        source == null ||
        !_control ||
        !_active ||
        !(_status?.input ?? false)) {
      return;
    }
    final generation = _generation;
    final epoch = _inputEpoch;
    final frameWidth = _frame?.width;
    final frameHeight = _frame?.height;
    final geometrySensitive =
        input is HostBrowserClick || input is HostBrowserScroll;
    bool current() =>
        mounted &&
        _active &&
        _control &&
        (_status?.input ?? false) &&
        generation == _generation &&
        epoch == _inputEpoch &&
        (!geometrySensitive ||
            (_frame?.width == frameWidth && _frame?.height == frameHeight)) &&
        identical(source, _source) &&
        _tab?.id == tab.id &&
        _tab?.owner == tab.owner;
    _inputs = _inputs.then((_) async {
      if (!current()) return;
      try {
        await source.input(tab, input);
      } on _Stale {
        return;
      } on HostBrowserException catch (e) {
        if (!mounted || !current()) return;
        ngToast(
          context,
          e.tabGone
              ? ngL.ng_host_browser_tab_closed
              : input is HostBrowserNavigate && e.statusCode == 400
              ? ngL.ng_host_browser_address_refused
              : ngL.ng_host_browser_input_refused,
        );
        if (e.tabGone) _tabsRead = false;
      } catch (_) {
        if (!mounted || !current()) return;
        ngToast(context, ngL.ng_host_browser_input_refused);
      }
      if (!current()) return;
      _interval = NgHostBrowserPage.fastPoll;
      if (input is HostBrowserNavigate || input is HostBrowserHistoryMove) {
        _tabsRead = false;
      }
      _kick();
    });
  }

  void _sendText() {
    final text = _text.text;
    if (text.isEmpty) return;
    final max = _status?.maxText ?? 0;
    _send(
      HostBrowserType(
        max > 0 && text.length > max ? text.substring(0, max) : text,
      ),
    );
    _text.clear();
  }

  void _go() {
    final url = _address.text.trim();
    if (url.isEmpty) return;
    _addressFocus.unfocus();
    _send(HostBrowserNavigate(url));
  }

  void _scrollBy(double pagePixels) {
    final dy = pagePixels.round();
    if (dy != 0) _send(HostBrowserScroll(dy));
  }

  /// Installs the plugin on the connected server after the user agrees, then
  /// looks again. Nothing is installed without that tap.
  Future<void> _install() async {
    final setup = _setup;
    if (setup == null || _installing) return;
    final agreed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: Text(ngL.ng_host_browser_install_confirm_title),
        content: SingleChildScrollView(
          child: Text(ngL.ng_host_browser_install_confirm_body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ngL.ng_cancel),
          ),
          FilledButton(
            key: const ValueKey('host-browser-install-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(ngL.ng_host_browser_install),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    final generation = _generation;
    setState(() {
      _installing = true;
      _installError = null;
    });
    String? failure;
    try {
      await setup.install();
    } on JsonRpcError catch (e) {
      failure = e.message.trim();
    } catch (e) {
      failure = '$e'
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Exception: ', '')
          .trim();
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _installing = false;
      _installed = failure == null;
      _installError = failure == null
          ? null
          : failure.isEmpty
          ? ngL.ng_host_browser_install_failed
          : '${ngL.ng_host_browser_install_failed}\n$failure';
    });
    if (failure == null) _retry();
  }

  void _openHost() {
    final open = widget.openHost;
    if (open != null) return open();
    final scope = NgScope.maybeOf(context);
    if (scope == null) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HostOperationsScreen(
            owner: scope.gateway.workspace,
            route: scope.gateway.workspace.route(),
            connection: scope.gateway.connection,
          ),
        ),
      ),
    );
  }

  Future<void> _openGuide() async {
    final url = Uri.parse(hostBrowserGuideUrl);
    final open = widget.openGuide;
    if (open != null) return open(url);
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            child: Text(
              ngL.ng_host_browser_title,
              style: NgType.title.copyWith(color: c.text),
            ),
          ),
          Expanded(child: _body(c)),
        ],
      );
    }
    return NgPage(
      title: ngL.ng_host_browser_title,
      body: SafeArea(top: false, child: _body(c)),
    );
  }

  Widget _body(NgColors c) {
    final status = _status;
    final retry = FilledButton.tonal(
      onPressed: _retry,
      child: Text(ngL.ng_try_again),
    );
    if (_error != null) {
      return NgEmpty(
        key: const ValueKey('host-browser-error'),
        icon: Icons.public_off_outlined,
        title: ngL.ng_host_browser_error_title,
        body: '$_error'
            .replaceFirst('Exception: ', '')
            .replaceFirst('DashboardHttpException', 'HTTP'),
        action: retry,
      );
    }
    if (status == null) {
      return const Center(
        key: ValueKey('host-browser-loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (!status.installed && _installed) {
      // Placed and enabled, but this Hermes mounts plugin pages only when it
      // starts: the restart is the user's call, from the Host page.
      return NgEmpty(
        key: const ValueKey('host-browser-restart-needed'),
        icon: Icons.restart_alt,
        title: ngL.ng_host_browser_restart_title,
        body: ngL.ng_host_browser_restart_body,
        action: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton(
              key: const ValueKey('host-browser-open-host'),
              onPressed: _openHost,
              child: Text(ngL.ng_host_browser_open_host),
            ),
            TextButton(onPressed: _retry, child: Text(ngL.ng_try_again)),
          ],
        ),
      );
    }
    if (!status.installed) {
      return NgEmpty(
        key: const ValueKey('host-browser-not-installed'),
        icon: Icons.extension_off_outlined,
        title: ngL.ng_host_browser_not_installed_title,
        body: _installError ?? ngL.ng_host_browser_not_installed_body,
        action: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_setup != null)
              FilledButton(
                key: const ValueKey('host-browser-install'),
                onPressed: _installing ? null : _install,
                child: Text(
                  _installing
                      ? ngL.ng_host_browser_installing
                      : ngL.ng_host_browser_install,
                ),
              ),
            FilledButton.tonal(
              onPressed: _openGuide,
              child: Text(ngL.ng_host_browser_open_guide),
            ),
            TextButton(onPressed: _retry, child: Text(ngL.ng_try_again)),
          ],
        ),
      );
    }
    if (!status.configured) {
      return NgEmpty(
        key: const ValueKey('host-browser-not-configured'),
        icon: Icons.public_off_outlined,
        title: ngL.ng_host_browser_not_configured_title,
        body: ngL.ng_host_browser_not_configured_body,
        action: retry,
      );
    }
    if (!status.reachable) {
      return NgEmpty(
        key: const ValueKey('host-browser-unreachable'),
        icon: Icons.cloud_off_outlined,
        title: ngL.ng_host_browser_unreachable_title,
        body: ngL.ng_host_browser_unreachable_body,
        action: retry,
      );
    }
    final tab = _tab;
    if (tab == null) {
      if (!_tabsRead) {
        return const Center(
          key: ValueKey('host-browser-loading'),
          child: CircularProgressIndicator(),
        );
      }
      return NgEmpty(
        key: const ValueKey('host-browser-no-tabs'),
        icon: Icons.tab_unselected_outlined,
        title: ngL.ng_host_browser_no_tabs_title,
        body: ngL.ng_host_browser_no_tabs_body,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final ratio = MediaQuery.devicePixelRatioOf(context);
        // Ask for about as many pixels as the picture is drawn with, in
        // steps, so a small resize does not refetch at a new size.
        final wanted = ((box.maxWidth * ratio) / 160).ceil() * 160;
        _frameWidth = wanted.clamp(320, 1600);
        // A small, always-built control surface: keyboard/accessibility focus
        // must be able to reach controls below the image and dedicated trackpad.
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(c, tab, status),
              const SizedBox(height: 10),
              // With the controls open the picture is shorter, so they are
              // in reach without scrolling on a phone.
              _picture(
                c,
                tab,
                math.max(160, box.maxHeight * (_control ? 0.45 : 0.62)),
              ),
              if (_control && status.input) ...[
                const SizedBox(height: 10),
                _controls(c, status),
              ],
            ],
          ),
        );
      },
    );
  }

  String _titleOf(HostBrowserTab tab) =>
      tab.title.trim().isEmpty ? ngL.ng_host_browser_untitled : tab.title;

  Widget _header(NgColors c, HostBrowserTab tab, HostBrowserStatus status) {
    return NgCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleOf(tab),
                      key: const ValueKey('host-browser-tab-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(color: c.text),
                    ),
                    Text(
                      tab.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                ),
              ),
              if (_tabs.length > 1)
                PopupMenuButton<String>(
                  key: const ValueKey('host-browser-tabs'),
                  tooltip: ngL.ng_host_browser_pages,
                  icon: Icon(Icons.tab_outlined, color: c.text2),
                  onSelected: _select,
                  itemBuilder: (_) => [
                    for (final t in _tabs)
                      CheckedPopupMenuItem(
                        value: t.id,
                        checked: t.id == tab.id,
                        child: Text(
                          _titleOf(t),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (status.input) ...[
            const SizedBox(height: 4),
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ngL.ng_host_browser_control,
                          style: NgType.label.copyWith(color: c.text),
                        ),
                        Text(
                          _control
                              ? ngL.ng_host_browser_control_on
                              : ngL.ng_host_browser_control_off,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const ValueKey('host-browser-control'),
                    value: _control,
                    onChanged: (on) {
                      _inputEpoch++;
                      setState(() => _control = on);
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _picture(NgColors c, HostBrowserTab tab, double maxHeight) {
    final frame = _frameTab == tab.id && _frameOwner == tab.owner
        ? _frame
        : null;
    if (frame == null) {
      return SizedBox(
        height: 200,
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
          ),
        ),
      );
    }
    final generation = _generation;
    bool current() =>
        mounted &&
        _active &&
        generation == _generation &&
        _tab?.id == tab.id &&
        _tab?.owner == tab.owner &&
        _frameTab == tab.id &&
        _frameOwner == tab.owner &&
        _frame?.width == frame.width &&
        _frame?.height == frame.height;
    return HostBrowserImageViewer(
      key: ValueKey((generation, tab.owner, tab.id, frame.width, frame.height)),
      frame: frame,
      maxHeight: maxHeight,
      label: ngL.ng_host_browser_picture_of(_titleOf(tab)),
      control: _control && (_status?.input ?? false),
      onClick: (fraction) {
        if (current()) _send(HostBrowserClick(fraction.dx, fraction.dy));
      },
      onScroll: (pixels) {
        if (current()) _scrollBy(pixels);
      },
    );
  }

  Widget _controls(NgColors c, HostBrowserStatus status) {
    Widget iconButton(
      String key,
      IconData icon,
      String tooltip,
      VoidCallback onPressed,
    ) => IconButton(
      key: ValueKey('host-browser-$key'),
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      color: c.text2,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      onPressed: onPressed,
    );
    InputDecoration field(String hint) => InputDecoration(
      isDense: true,
      filled: true,
      fillColor: c.input,
      hintText: hint,
      hintStyle: NgType.body.copyWith(color: c.textMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NgRadii.md),
        borderSide: BorderSide.none,
      ),
    );
    const keys = <(String, IconData)>[
      ('Enter', Icons.keyboard_return),
      ('Tab', Icons.keyboard_tab),
      ('Escape', Icons.cancel_presentation_outlined),
      ('Backspace', Icons.backspace_outlined),
      ('ArrowUp', Icons.keyboard_arrow_up),
      ('ArrowDown', Icons.keyboard_arrow_down),
      ('ArrowLeft', Icons.keyboard_arrow_left),
      ('ArrowRight', Icons.keyboard_arrow_right),
    ];
    return NgCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('host-browser-address'),
                  controller: _address,
                  focusNode: _addressFocus,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _go(),
                  style: NgType.body.copyWith(color: c.text),
                  decoration: field(ngL.ng_host_browser_address_hint),
                ),
              ),
              iconButton(
                'go',
                Icons.arrow_forward,
                ngL.ng_host_browser_go,
                _go,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('host-browser-text'),
                  controller: _text,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendText(),
                  style: NgType.body.copyWith(color: c.text),
                  decoration: field(ngL.ng_host_browser_type_hint),
                ),
              ),
              iconButton(
                'send-text',
                Icons.keyboard_outlined,
                ngL.ng_host_browser_send_text,
                _sendText,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              iconButton(
                'back',
                Icons.arrow_back,
                ngL.ng_host_browser_back,
                () => _send(
                  const HostBrowserHistoryMove(HostBrowserHistory.back),
                ),
              ),
              iconButton(
                'forward',
                Icons.arrow_forward_ios,
                ngL.ng_host_browser_forward,
                () => _send(
                  const HostBrowserHistoryMove(HostBrowserHistory.forward),
                ),
              ),
              iconButton(
                'reload',
                Icons.refresh,
                ngL.ng_host_browser_reload,
                () => _send(
                  const HostBrowserHistoryMove(HostBrowserHistory.refresh),
                ),
              ),
              for (final (name, icon) in keys)
                if (status.keys.contains(name))
                  iconButton(
                    'key-$name',
                    icon,
                    ngL.ng_host_browser_press_key(name),
                    () => _send(HostBrowserPress(name)),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
