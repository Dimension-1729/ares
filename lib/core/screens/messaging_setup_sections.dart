import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';
import 'whatsapp_qr_section.dart';

/// Injectable external browser launcher (mirrors [CapabilityPages]).
typedef MessagingExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultLaunchExternalUrl(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Inline platform connection test trigger + result card for one installed
/// [ProfileChannel] (`POST /api/messaging/platforms/{platform_id}/test`).
class MessagingChannelTestControls extends StatelessWidget {
  const MessagingChannelTestControls({
    super.key,
    required this.channelId,
    required this.busy,
    required this.testing,
    required this.supported,
    required this.disabledByRelay,
    required this.result,
    required this.error,
    required this.onTest,
  });

  final String channelId;
  final bool busy;
  final bool testing;
  final bool supported;
  final bool disabledByRelay;
  final MessagingPlatformTestResult? result;
  final String? error;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final showRelayBadge = disabledByRelay;
    final showTestButton = supported;
    if (!showRelayBadge && !showTestButton && result == null && error == null) {
      return const SizedBox.shrink();
    }
    final isWarningPosture =
        result != null && result!.ok && result!.authPosture == 'deny_all';
    final resultColor = result == null
        ? c.danger
        : !result!.ok
        ? c.danger
        : isWarningPosture
        ? c.warning
        : c.success;
    final resultBg = result == null
        ? c.dangerSoft
        : !result!.ok
        ? c.dangerSoft
        : isWarningPosture
        ? c.warningSoft
        : c.successSoft;

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (showRelayBadge)
                Container(
                  key: Key('channel-relay-badge-$channelId'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                    border: Border.all(color: c.stroke),
                  ),
                  child: Text(
                    l.ng_h1mg_channel_relay_managed_badge,
                    style: NgType.caption.copyWith(color: c.accentText),
                  ),
                ),
              if (showTestButton)
                OutlinedButton(
                  key: Key('channel-test-$channelId'),
                  onPressed: busy || testing ? null : onTest,
                  child: Text(
                    testing
                        ? l.ng_h1mg_channel_testing
                        : l.ng_h1mg_channel_test_action,
                  ),
                ),
            ],
          ),
          if (result != null || error != null) ...[
            const SizedBox(height: 6),
            Container(
              key: Key('channel-test-result-$channelId'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: resultBg,
                borderRadius: BorderRadius.circular(NgRadii.sm),
                border: Border.all(color: resultColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                error ?? result!.message,
                style: NgType.bodySmall.copyWith(color: c.text),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lists curated catalog messaging platforms (`available[]` from
/// `GET /api/messaging/platforms`) and installs one only after explicit user
/// confirmation (`POST /api/messaging/catalog/{name}/install`).
class MessagingCatalogSection extends StatefulWidget {
  const MessagingCatalogSection({
    super.key,
    required this.admin,
    required this.scopeLabel,
    required this.available,
    required this.enabled,
    required this.onInstalled,
  });

  final RemoteProfileAdmin admin;
  final String scopeLabel;
  final List<MessagingCatalogPlatform> available;
  final bool enabled;
  final Future<void> Function(
    MessagingCatalogPlatform platform,
    MessagingCatalogInstallResult result,
  )
  onInstalled;

  @override
  State<MessagingCatalogSection> createState() =>
      _MessagingCatalogSectionState();
}

class _MessagingCatalogSectionState extends State<MessagingCatalogSection> {
  String? _installingName;
  final Map<String, ({String error, String command})> _failures = {};
  final Map<String, List<String>> _warnings = {};
  bool _unsupported = false;

  Future<void> _confirmAndInstall(MessagingCatalogPlatform platform) async {
    if (_installingName != null || !widget.enabled || platform.isBlocked) {
      return;
    }
    final l = context.sharedL10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: Key('catalog-install-dialog-${platform.name}'),
        title: Text(l.ng_h1mg_catalog_install_confirm_title(platform.title)),
        content: Text(
          l.ng_h1mg_catalog_install_confirm_body(
            platform.title,
            widget.scopeLabel,
          ),
        ),
        actions: [
          TextButton(
            key: Key('catalog-install-cancel-${platform.name}'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.rel_admin_cancel),
          ),
          FilledButton(
            key: Key('catalog-install-confirm-${platform.name}'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.ng_h1mg_catalog_install_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _installingName = platform.name;
      _failures.remove(platform.name);
      _warnings.remove(platform.name);
    });
    try {
      final result = await widget.admin.installCatalogPlatform(platform.name);
      if (!mounted) return;
      if (!result.ok) {
        setState(() {
          _installingName = null;
          _failures[platform.name] = (
            error: result.error.isNotEmpty
                ? result.error
                : l.ng_h1mg_catalog_install_failed(platform.title),
            command: result.installCommand.isNotEmpty
                ? result.installCommand
                : platform.installCommand,
          );
        });
        return;
      }
      if (result.warnings.isNotEmpty) {
        _warnings[platform.name] = result.warnings;
      }
      setState(() => _installingName = null);
      await widget.onInstalled(platform, result);
    } on WorkspaceException catch (e) {
      if (!mounted) return;
      if (e.reason == WorkspaceFailure.unsupported) {
        setState(() {
          _installingName = null;
          _unsupported = true;
        });
        return;
      }
      setState(() {
        _installingName = null;
        _failures[platform.name] = (
          error: l.ng_h1mg_catalog_install_failed(platform.title),
          command: platform.installCommand,
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _installingName = null;
        _failures[platform.name] = (
          error: l.ng_h1mg_catalog_install_failed(platform.title),
          command: platform.installCommand,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unsupported || widget.available.isEmpty) {
      return const SizedBox.shrink();
    }
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    return Container(
      key: const Key('messaging-catalog-section'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.md),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.ng_h1mg_catalog_section_title,
            style: NgType.label.copyWith(color: c.text),
          ),
          const SizedBox(height: 8),
          for (final row in widget.available) _buildRow(context, row),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, MessagingCatalogPlatform row) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final isInstalling = _installingName == row.name;
    final failure = _failures[row.name];
    final warnings = _warnings[row.name];
    final badgeText = row.badge == 'official'
        ? l.ng_h1mg_catalog_badge_official
        : l.ng_h1mg_catalog_badge_verified;

    return Container(
      key: Key('catalog-platform-${row.name}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(row.title, style: NgType.label.copyWith(color: c.text)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                ),
                child: Text(
                  badgeText,
                  style: NgType.caption.copyWith(color: c.accentText),
                ),
              ),
            ],
          ),
          if (row.summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(row.summary, style: NgType.bodySmall.copyWith(color: c.text2)),
          ],
          if (row.disclosure.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${l.ng_h1mg_catalog_disclosure_label}: ${row.disclosure}',
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          if (row.isBlocked) ...[
            const SizedBox(height: 6),
            Container(
              key: Key('catalog-blocked-${row.name}'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.warningSoft,
                borderRadius: BorderRadius.circular(NgRadii.sm),
                border: Border.all(color: c.warning.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (row.blockedReason.isNotEmpty)
                    Text(
                      row.blockedReason,
                      style: NgType.caption.copyWith(color: c.text),
                    ),
                  if (row.installCommand.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      l.ng_h1mg_catalog_blocked_command(row.installCommand),
                      style: NgType.caption.copyWith(
                        fontFamily: NgType.mono,
                        color: c.text2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonal(
                  key: Key('catalog-install-${row.name}'),
                  onPressed: widget.enabled && _installingName == null
                      ? () => unawaited(_confirmAndInstall(row))
                      : null,
                  child: Text(
                    isInstalling
                        ? l.ng_h1mg_catalog_installing
                        : l.ng_h1mg_catalog_install_action,
                  ),
                ),
              ],
            ),
          ],
          if (failure != null) ...[
            const SizedBox(height: 6),
            Container(
              key: Key('catalog-error-${row.name}'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.dangerSoft,
                borderRadius: BorderRadius.circular(NgRadii.sm),
                border: Border.all(color: c.danger.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    failure.error,
                    style: NgType.caption.copyWith(color: c.danger),
                  ),
                  if (failure.command.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      l.ng_h1mg_catalog_blocked_command(failure.command),
                      style: NgType.caption.copyWith(
                        fontFamily: NgType.mono,
                        color: c.text2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (warnings != null && warnings.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final warning in warnings)
              Text(warning, style: NgType.caption.copyWith(color: c.warning)),
          ],
        ],
      ),
    );
  }
}

/// Shared-bot Messaging Relay account-linking panel embedded in
/// [ProfileAdminPanel] (`GET/POST/DELETE /api/messaging/relay/*`).
///
/// Never mints a link code or starts polling on mount/visit. Polling cancels
/// immediately when covered, backgrounded, cancelled, or disposed, and one-time
/// link codes are never logged.
class MessagingRelaySection extends StatefulWidget {
  const MessagingRelaySection({
    super.key,
    required this.admin,
    this.enabled = true,
    this.pollInterval = const Duration(seconds: 3),
    this.launchExternalUrl,
  });

  final RemoteProfileAdmin admin;
  final bool enabled;
  final Duration pollInterval;
  final MessagingExternalUrlLauncher? launchExternalUrl;

  @override
  State<MessagingRelaySection> createState() => _MessagingRelaySectionState();
}

class _MessagingRelaySectionState extends State<MessagingRelaySection>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  static const int _maxPollErrors = 5;

  @override
  bool get wantKeepAlive => _expanded || _activeLink != null;

  bool _expanded = false;
  bool _unsupported = false;
  bool _loading = false;
  bool _busy = false;
  bool _appActive = true;
  bool _routeVisible = true;

  RelayLinksStatus? _status;
  RelayLinkCode? _activeLink;
  QrImage? _qrImage;
  Set<String> _linkedBefore = const {};
  Timer? _pollTimer;
  int _pollEpoch = 0;
  int _pollFailures = 0;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (_routeVisible != visible) {
      _routeVisible = visible;
      if (!visible) {
        _stopPolling();
      } else if (_appActive && _activeLink != null) {
        _schedulePoll();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_appActive == active) return;
    _appActive = active;
    if (!active) {
      _stopPolling();
    } else if (_routeVisible && _activeLink != null) {
      _schedulePoll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    _activeLink = null;
    _qrImage = null;
    super.dispose();
  }

  void _stopPolling() {
    _pollEpoch++;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _schedulePoll() {
    _stopPolling();
    if (!mounted || !_appActive || !_routeVisible || _activeLink == null) {
      return;
    }
    final epoch = _pollEpoch;
    _pollTimer = Timer(widget.pollInterval, () {
      if (!mounted || epoch != _pollEpoch) return;
      unawaited(_pollOnce(epoch));
    });
  }

  Future<RelayLinksStatus?> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fresh = await widget.admin.relayLinks();
      if (!mounted) return null;
      setState(() {
        _status = fresh;
        _loading = false;
        _error = null;
      });
      return fresh;
    } on WorkspaceException catch (e) {
      if (!mounted) return null;
      final l = context.sharedL10n;
      if (e.reason == WorkspaceFailure.unsupported) {
        _stopPolling();
        setState(() {
          _unsupported = true;
          _loading = false;
          _activeLink = null;
          _qrImage = null;
        });
        return null;
      }
      if (e is MessagingRelayException &&
          e.detail == MessagingRelayFailure.notReady) {
        setState(() {
          _loading = false;
          _error = l.ng_h1mg_relay_not_ready;
        });
        return null;
      }
      setState(() {
        _loading = false;
        _error = l.ng_h1mg_relay_request_failed;
      });
      return null;
    } catch (_) {
      if (!mounted) return null;
      setState(() {
        _loading = false;
        _error = context.sharedL10n.ng_h1mg_relay_request_failed;
      });
      return null;
    }
  }

  Future<void> _toggleExpanded() async {
    final next = !_expanded;
    setState(() => _expanded = next);
    updateKeepAlive();
    if (!next) {
      _stopPolling();
      setState(() {
        _activeLink = null;
        _qrImage = null;
      });
      return;
    }
    if (_status == null && !_loading) {
      await _loadStatus();
    }
  }

  Future<void> _startLink(RelayPlatformStatus platform) async {
    if (_busy || !widget.enabled) return;
    final l = context.sharedL10n;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final before = await _loadStatus();
      if (!mounted || before == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (before.isPortalManaged) {
        setState(() => _busy = false);
        return;
      }
      final existingRow = before.platforms.where(
        (row) => row.platform == platform.platform,
      );
      final beforeIds = {
        for (final row in existingRow)
          for (final account in row.accounts) account.platformUserId,
      };
      final link = await widget.admin.requestRelayLink(platform.platform);
      if (!mounted) return;
      final targetUri = link.botUrl ?? platform.botUrl;
      QrImage? qr;
      if (targetUri != null) {
        qr = QrImage(
          QrCode.fromData(
            data: targetUri.toString(),
            errorCorrectLevel: QrErrorCorrectLevel.M,
          ),
        );
      }
      setState(() {
        _linkedBefore = beforeIds;
        _activeLink = link;
        _qrImage = qr;
        _pollFailures = 0;
        _busy = false;
      });
      updateKeepAlive();
      _schedulePoll();
    } on WorkspaceException catch (e) {
      if (!mounted) return;
      if (e.reason == WorkspaceFailure.unsupported) {
        _stopPolling();
        setState(() {
          _unsupported = true;
          _busy = false;
        });
        return;
      }
      setState(() {
        _busy = false;
        _error =
            e is MessagingRelayException &&
                e.detail == MessagingRelayFailure.notReady
            ? l.ng_h1mg_relay_not_ready
            : l.ng_h1mg_relay_request_failed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l.ng_h1mg_relay_request_failed;
      });
    }
  }

  Future<void> _pollOnce(int epoch) async {
    final link = _activeLink;
    if (link == null || !mounted || epoch != _pollEpoch) return;
    final l = context.sharedL10n;
    try {
      final state = await widget.admin.relayLinkState(link);
      if (!mounted || epoch != _pollEpoch) return;
      _pollFailures = 0;
      if (state.isPending) {
        if (link.isExpired) {
          _stopPolling();
          setState(() {
            _activeLink = null;
            _qrImage = null;
            _error = l.ng_h1mg_relay_link_expired;
          });
          return;
        }
        _schedulePoll();
        return;
      }
      if (state.isRefused) {
        _stopPolling();
        setState(() {
          _activeLink = null;
          _qrImage = null;
          _error = state.reason ?? l.ng_h1mg_relay_link_refused;
        });
        return;
      }
      // `inactive` means used, expired, or unknown: reload accounts to verify.
      _stopPolling();
      final after = await _loadStatus();
      if (!mounted) return;
      final afterRow = after?.platforms.where(
        (row) => row.platform == link.platform,
      );
      final linkedNew =
          afterRow != null &&
          afterRow.any(
            (row) => row.accounts.any(
              (acc) => !_linkedBefore.contains(acc.platformUserId),
            ),
          );
      setState(() {
        _activeLink = null;
        _qrImage = null;
        if (linkedNew) {
          _notice = l.ng_h1mg_relay_linked_success(link.platform);
          _error = null;
        } else if (link.isExpired) {
          _error = l.ng_h1mg_relay_link_expired;
        } else {
          _notice = l.ng_h1mg_relay_link_no_new_account(link.platform);
        }
      });
      updateKeepAlive();
    } catch (_) {
      if (!mounted || epoch != _pollEpoch) return;
      _pollFailures++;
      if (_pollFailures >= _maxPollErrors || link.isExpired) {
        _stopPolling();
        setState(() {
          _activeLink = null;
          _qrImage = null;
          _error = link.isExpired
              ? l.ng_h1mg_relay_link_expired
              : l.ng_h1mg_relay_request_failed;
        });
        updateKeepAlive();
        return;
      }
      _schedulePoll();
    }
  }

  void _cancelActiveLink() {
    _stopPolling();
    setState(() {
      _activeLink = null;
      _qrImage = null;
      _pollFailures = 0;
    });
    updateKeepAlive();
  }

  Future<void> _copyCommand(RelayLinkCode link) async {
    await Clipboard.setData(ClipboardData(text: link.command));
    if (!mounted) return;
    setState(() => _notice = context.sharedL10n.ng_h1mg_relay_copied);
  }

  Future<void> _openExternal(Uri uri) async {
    final launcher = widget.launchExternalUrl ?? _defaultLaunchExternalUrl;
    final opened = await launcher(uri);
    if (!mounted) return;
    if (!opened) {
      setState(() => _error = context.sharedL10n.ng_h1mg_relay_open_url_failed);
    }
  }

  Future<void> _confirmAndUnlink(
    String platform,
    RelayLinkedAccount account,
  ) async {
    if (_busy || !widget.enabled) return;
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('relay-unlink-dialog'),
        title: Text(l.ng_h1mg_relay_unlink_confirm_title),
        content: Text(
          l.ng_h1mg_relay_unlink_confirm_body(account.label, platform),
        ),
        actions: [
          TextButton(
            key: const Key('relay-unlink-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.rel_admin_cancel),
          ),
          FilledButton(
            key: const Key('relay-unlink-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: c.danger,
              foregroundColor: c.onAccent,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.ng_h1mg_relay_unlink_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.admin.unlinkRelayAccount(platform, account.platformUserId);
      if (!mounted) return;
      await _loadStatus();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _notice = l.ng_h1mg_relay_unlinked_success;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l.ng_h1mg_relay_request_failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_unsupported) return const SizedBox.shrink();
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final status = _status;
    final activeLink = _activeLink;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: const Key('relay-section-toggle'),
          title: Text(
            l.ng_h1mg_relay_section_title,
            style: NgType.label.copyWith(color: c.text),
          ),
          subtitle: Text(
            l.ng_h1mg_relay_section_subtitle,
            style: NgType.caption.copyWith(color: c.text2),
          ),
          trailing: Icon(
            _expanded ? Icons.expand_less : Icons.expand_more,
            color: c.text2,
          ),
          onTap: widget.enabled ? () => unawaited(_toggleExpanded()) : null,
        ),
        if (_expanded)
          Container(
            key: const Key('relay-section-body'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(NgRadii.md),
              border: Border.all(color: c.stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading || _busy) const LinearProgressIndicator(),
                if (_error != null) ...[
                  Container(
                    key: const Key('relay-error-banner'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.dangerSoft,
                      borderRadius: BorderRadius.circular(NgRadii.sm),
                      border: Border.all(
                        color: c.danger.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: NgType.bodySmall.copyWith(color: c.danger),
                    ),
                  ),
                ],
                if (_notice != null) ...[
                  Container(
                    key: const Key('relay-notice-banner'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.successSoft,
                      borderRadius: BorderRadius.circular(NgRadii.sm),
                      border: Border.all(
                        color: c.success.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _notice!,
                      style: NgType.bodySmall.copyWith(color: c.text),
                    ),
                  ),
                ],
                if (status == null && !_loading)
                  Wrap(
                    children: [
                      OutlinedButton(
                        key: const Key('relay-retry-load'),
                        onPressed: _busy
                            ? null
                            : () => unawaited(_loadStatus()),
                        child: Text(l.refresh),
                      ),
                    ],
                  ),
                if (status != null) ...[
                  if (status.isPortalManaged) ...[
                    Container(
                      key: const Key('relay-portal-banner'),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(NgRadii.sm),
                        border: Border.all(color: c.stroke),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l.ng_h1mg_relay_portal_managed,
                            style: NgType.bodySmall.copyWith(color: c.text),
                          ),
                          if (status.portalUrl != null) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              children: [
                                FilledButton.icon(
                                  key: const Key('relay-open-portal'),
                                  onPressed: () => unawaited(
                                    _openExternal(status.portalUrl!),
                                  ),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: Text(l.ng_h1mg_relay_open_portal),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (status.platforms.isEmpty)
                    Text(
                      l.ng_h1mg_relay_not_configured,
                      key: const Key('relay-empty-state'),
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  for (final platform in status.platforms)
                    _buildPlatformCard(
                      context,
                      platform,
                      portalManaged: status.isPortalManaged,
                    ),
                ],
                if (activeLink != null)
                  _buildActiveLinkCard(context, activeLink),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPlatformCard(
    BuildContext context,
    RelayPlatformStatus platform, {
    required bool portalManaged,
  }) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final linkForPlatform = _activeLink?.platform == platform.platform;

    return Container(
      key: Key('relay-platform-${platform.platform}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                platform.platform,
                style: NgType.label.copyWith(color: c.text),
              ),
              if (!portalManaged && !linkForPlatform)
                FilledButton.tonal(
                  key: Key('relay-link-${platform.platform}'),
                  onPressed: _busy || !widget.enabled
                      ? null
                      : () => unawaited(_startLink(platform)),
                  child: Text(
                    platform.accounts.isEmpty
                        ? l.ng_h1mg_relay_link_action(platform.platform)
                        : l.ng_h1mg_relay_link_another(platform.platform),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l.ng_h1mg_relay_linked_accounts,
            style: NgType.caption.copyWith(color: c.text3),
          ),
          if (platform.accounts.isEmpty)
            Text(
              l.ng_h1mg_relay_no_linked_accounts,
              style: NgType.caption.copyWith(color: c.text2),
            )
          else
            for (final acc in platform.accounts)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      acc.label,
                      key: Key(
                        'relay-account-${platform.platform}-${acc.platformUserId}',
                      ),
                      style: NgType.bodySmall.copyWith(color: c.text),
                    ),
                    if (!portalManaged)
                      TextButton(
                        key: Key(
                          'relay-unlink-${platform.platform}-${acc.platformUserId}',
                        ),
                        onPressed: _busy || !widget.enabled
                            ? null
                            : () => unawaited(
                                _confirmAndUnlink(platform.platform, acc),
                              ),
                        child: Text(
                          l.ng_h1mg_relay_unlink_action,
                          style: NgType.caption.copyWith(color: c.danger),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildActiveLinkCard(BuildContext context, RelayLinkCode link) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final openUri = link.botUrl;

    return Container(
      key: const Key('relay-active-link-card'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.ng_h1mg_relay_send_command_hint,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(NgRadii.sm),
              border: Border.all(color: c.stroke),
            ),
            child: SelectableText(
              link.command,
              key: const Key('relay-link-command'),
              style: NgType.bodySmall.copyWith(
                fontFamily: NgType.mono,
                color: c.text,
              ),
            ),
          ),
          if (_qrImage != null) ...[
            const SizedBox(height: 10),
            NgQrCodeView(
              key: const Key('relay-link-qr'),
              image: _qrImage!,
              semanticLabel: l.ng_h1mg_relay_qr_semantics(link.platform),
              maxSide: 180,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            l.ng_h1mg_relay_waiting,
            key: const Key('relay-link-waiting'),
            style: NgType.caption.copyWith(color: c.text2),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('relay-copy-command'),
                onPressed: () => unawaited(_copyCommand(link)),
                icon: const Icon(Icons.copy, size: 16),
                label: Text(l.ng_h1mg_relay_copy_command),
              ),
              if (openUri != null)
                FilledButton.icon(
                  key: const Key('relay-open-bot'),
                  onPressed: () => unawaited(_openExternal(openUri)),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(l.ng_h1mg_relay_open_bot),
                ),
              TextButton(
                key: const Key('relay-cancel-link'),
                onPressed: _cancelActiveLink,
                child: Text(l.ng_h1mg_relay_cancel_link),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
