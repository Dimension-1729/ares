import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/services/connection_mutation_barrier.dart';
import '../../core/screens/host_operations_screen.dart';
import '../../core/screens/managed_server_installer_screen.dart';
import '../data/chat_controller.dart';
import '../data/shared_chat_bridge.dart';
import '../data/shared_chat_bridge_strings.dart';
import '../nextgen_l10n.dart';

/// The normal composer entry, including a route-focus fence for child controls.
class NgSharedBotSetupButton extends StatefulWidget {
  const NgSharedBotSetupButton({super.key, required this.chat});
  final NgChatController chat;
  @override
  State<NgSharedBotSetupButton> createState() => _NgSharedBotSetupButtonState();
}

class _NgSharedBotSetupButtonState extends State<NgSharedBotSetupButton>
    with WidgetsBindingObserver {
  Object _viewToken = Object();
  @override
  void initState() {
    super.initState();
    widget.chat.claimSharedBotView(_viewToken);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted) _visibility();
  }

  void _visibility() => widget.chat.setSharedBotsVisible(
    (WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visibility();
  }

  @override
  void didUpdateWidget(covariant NgSharedBotSetupButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chat, widget.chat)) {
      oldWidget.chat.releaseSharedBotView(_viewToken);
      _viewToken = Object();
      widget.chat.claimSharedBotView(_viewToken);
      _visibility();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.chat.releaseSharedBotView(_viewToken);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('shared-bot-setup'),
    tooltip: ngL.ng_shared_title,
    icon: Icon(
      widget.chat.botTurnMode == NgBotTurnMode.serverShared
          ? Icons.cloud_sync_outlined
          : Icons.hub_outlined,
    ),
    onPressed: widget.chat.draftOwnerCurrent
        ? () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => NgSharedBotSetup(chat: widget.chat),
              ),
            );
            if (mounted) {
              _visibility();
              await widget.chat.reloadSharedBots();
            }
          }
        : null,
  );
}

/// Uses native describe while disabled, then authenticated settings/read-back.
/// It deliberately links to the existing closed host-maintenance UI instead of
/// treating this unpublished core prerequisite as an installable plugin.
class NgSharedBotSetup extends StatefulWidget {
  const NgSharedBotSetup({super.key, required this.chat});
  final NgChatController chat;
  @override
  State<NgSharedBotSetup> createState() => _NgSharedBotSetupState();
}

class _NgSharedBotSetupState extends State<NgSharedBotSetup> {
  NgBridgeDescription? _description;
  String? _failure;
  String? _source;
  bool _busy = false;
  bool _consented = false;
  final _targets = <String>{};
  int _generation = 0;
  bool get _owns =>
      mounted &&
      widget.chat.draftOwnerCurrent &&
      (_source == null || _source == widget.chat.storedId);
  @override
  void initState() {
    super.initState();
    _source = widget.chat.storedId;
    _reload();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!_owns || _busy) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await action();
    } on NgBridgeException catch (e) {
      if (_owns && generation == _generation) {
        _failure = ngBridgeErrorMessage(e);
      }
    } catch (_) {
      if (_owns && generation == _generation) _failure = ngL.ng_shared_unknown;
    } finally {
      if (_owns && generation == _generation) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _reload() => _run(() async {
    final actual = await widget.chat.describeSharedBots();
    if (!_owns) return;
    _source ??= widget.chat.storedId;
    _description = actual;
    _targets
      ..clear()
      ..addAll(actual.settings.targets);
  });
  Future<void> _configure(bool enabled) => _run(() async {
    await widget.chat.configureSharedBots(
      enabled ? _targets.toList() : const [],
      enabled: enabled,
    );
    if (enabled) {
      await widget.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
    }
    final actual = await widget.chat.describeSharedBots();
    if (!_owns) return;
    _description = actual;
    _targets
      ..clear()
      ..addAll(actual.settings.targets);
    _consented =
        enabled; // reflect this applied consent; target edits require a new confirmation
  });
  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = ngL;
    final actual = _description;
    final active = _owns && !_busy;
    return Scaffold(
      appBar: AppBar(title: Text(l.ng_shared_title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              l.ng_shared_scope,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            RadioGroup<NgBotTurnMode>(
              groupValue: widget.chat.botTurnMode,
              onChanged: (value) {
                if (active && value != null) {
                  _run(() async {
                    await widget.chat.chooseBotTurnMode(value);
                    if (value == NgBotTurnMode.serverShared) {
                      final actual = await widget.chat.describeSharedBots();
                      if (_owns) _description = actual;
                    }
                  });
                }
              },
              child: Column(
                children: [
                  RadioListTile(
                    value: NgBotTurnMode.legacyLocal,
                    title: Text(l.ng_shared_legacy),
                  ),
                  RadioListTile(
                    value: NgBotTurnMode.serverShared,
                    title: Text(l.ng_shared_sync),
                  ),
                ],
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_failure != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _failure!,
                  key: const ValueKey('shared-bot-setup-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (actual != null) ...[
              const SizedBox(height: 16),
              Text(
                actual.enabled ? l.ng_shared_enabled : l.ng_shared_disabled,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(l.ng_shared_targets),
              for (final target in actual.targets)
                CheckboxListTile(
                  title: Text(target),
                  value: _targets.contains(target),
                  onChanged: active && (actual.supportsShared)
                      ? (selected) => setState(() {
                          _consented = false;
                          if (selected == true &&
                              _targets.length <
                                  (actual.limits['targets'] ?? 8)) {
                            _targets.add(target);
                          } else if (selected != true) {
                            _targets.remove(target);
                          }
                        })
                      : null,
                ),
              CheckboxListTile(
                key: const ValueKey('shared-bot-consent'),
                title: Text(l.ng_shared_consent),
                value: _consented,
                onChanged: active
                    ? (value) => setState(() {
                        _consented = value == true;
                      })
                    : null,
              ),
              FilledButton(
                key: const ValueKey('shared-bot-enable'),
                onPressed:
                    active &&
                        actual.supportsShared &&
                        _consented &&
                        _targets.isNotEmpty
                    ? () => _configure(true)
                    : null,
                child: Text(
                  actual.enabled &&
                          widget.chat.botTurnMode == NgBotTurnMode.serverShared
                      ? l.ng_save
                      : l.ng_shared_enable,
                ),
              ),
              if (actual.enabled)
                TextButton(
                  onPressed: active ? () => _configure(false) : null,
                  child: Text(l.ng_shared_disable),
                ),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: active ? _reload : null,
              icon: const Icon(Icons.refresh),
              label: Text(l.ng_shared_recheck),
            ),
            const Divider(height: 32),
            Text(l.ng_shared_prerequisite),
            Text(l.managed_server_existing_core),
            OutlinedButton.icon(
              key: const ValueKey('shared-bot-managed-install'),
              icon: const Icon(Icons.add_home_work_outlined),
              label: Text(l.managed_server_title),
              onPressed: active
                  ? () async {
                      final chat = widget.chat;
                      final source = chat.storedId;
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => ManagedServerInstallerScreen(
                            scope: chat.gateway.connection.id,
                            isCurrent: () =>
                                mounted &&
                                identical(widget.chat, chat) &&
                                chat.draftOwnerCurrent &&
                                chat.storedId == source,
                          ),
                        ),
                      );
                    }
                  : null,
            ),
            TextButton.icon(
              icon: const Icon(Icons.system_update_alt),
              label: Text(l.ng_shared_maintenance),
              onPressed: active
                  ? () async {
                      final chat = widget.chat;
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => HostOperationsScreen(
                            owner: chat.gateway.workspace,
                            route: chat.gateway.workspace.route(),
                            connection: chat.gateway.connection,
                          ),
                        ),
                      );
                      if (_owns) await _reload();
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showNgSharedAttachment(
  BuildContext context,
  NgChatController source,
  NgInlineBotItem turn,
  NgBridgeAttachment manifest,
) async {
  // Start from the visible owner's action; the client verifies every source-scoped
  // chunk, total length and SHA-256, not a model path, filename, or arbitrary URL.
  Future<Uint8List> pending;
  try {
    pending = source.readSharedBotAttachment(turn, manifest);
  } catch (_) {
    return;
  } // an already-retired pointer cannot open an old owner's file
  pending.ignore(); // register error handling before the dialog's first frame
  final sourceId = source.storedId;
  final account = ConnectionMutationBarrier.capture(
    source.gateway.connection.id,
  );
  final viewToken = source.sharedBotViewIdentity;
  final viewChanges = source.sharedBotViewChanges;
  bool owns() =>
      source.draftOwnerCurrent &&
      !source.isDisposed &&
      source.storedId == sourceId &&
      ConnectionMutationBarrier.isCurrent(
        source.gateway.connection.id,
        account,
      ) &&
      viewToken != null &&
      identical(viewToken, source.sharedBotViewIdentity) &&
      turn.sharedAuthorized &&
      source.transcriptItems.contains(turn);
  final available = ValueNotifier(owns());
  var listening = true;
  void recheck() {
    final next = owns();
    Future.microtask(() {
      if (listening) available.value = next;
    });
  }

  source.addListener(recheck);
  viewChanges.addListener(recheck);
  ConnectionMutationBarrier.addListener(recheck);
  try {
    await showDialog<void>(
      context: context,
      builder: (context) => ValueListenableBuilder<bool>(
        valueListenable: available,
        builder: (context, allowed, _) => AlertDialog(
          title: Text(
            allowed ? manifest.name : ngL.ng_shared_title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          content: SizedBox(
            width: 560,
            height: 400,
            child: !allowed
                ? Text(ngL.ng_shared_unknown)
                : FutureBuilder<Uint8List>(
                    future: pending,
                    builder: (context, snapshot) {
                      if (!owns()) return Text(ngL.ng_shared_unknown);
                      if (snapshot.hasError) {
                        return Text(ngL.ng_shared_preview_error);
                      }
                      final bytes = snapshot.data;
                      if (bytes == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (manifest.mime.startsWith('image/')) {
                        return Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              Text(ngL.ng_shared_preview_error),
                        );
                      }
                      try {
                        return SingleChildScrollView(
                          child: SelectableText(utf8.decode(bytes)),
                        );
                      } catch (_) {
                        return Text(ngL.ng_shared_preview_error);
                      }
                    },
                  ),
          ),
        ),
      ),
    );
  } finally {
    listening = false;
    source.removeListener(recheck);
    viewChanges.removeListener(recheck);
    ConnectionMutationBarrier.removeListener(recheck);
    available.dispose();
  }
}
