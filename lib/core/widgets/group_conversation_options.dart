import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/l10n.dart';
import '../services/connection_manager.dart';
import '../services/mobile_push_service.dart';
import '../services/remote_workspace.dart';
import '../../nextgen/ui/nextgen_scope.dart';

/// Only the typed core pass marker is idle. Prose containing “idle” is a message.
bool isGroupIdleEvent(RoomLogEvent event) =>
    event.kind == 'turn.settled' &&
    event.actorKind == 'gateway' &&
    event.payload['passed'] == true &&
    event.payload.containsKey('message_event_id') &&
    event.payload['message_event_id'] == null;

/// Transcript filtering is device-local and independent of delivery consent.
class GroupConversationOptions extends StatefulWidget {
  static const hideIdlePreferenceKey = 'group_transcript_hide_idle_v1';
  const GroupConversationOptions({
    super.key,
    required this.connection,
    required this.roomId,
    required this.onHideIdle,
    this.service,
  });
  final MobilePushService? service;
  final SavedConnection connection;
  final String roomId;
  final ValueChanged<bool> onHideIdle;
  @override
  State<GroupConversationOptions> createState() =>
      _GroupConversationOptionsState();
}

class _GroupConversationOptionsState extends State<GroupConversationOptions> {
  late final push = widget.service ?? MobilePushService.shared;
  bool hide = false;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    push.addListener(_changed);
    unawaited(_load());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => hide =
          prefs.getBool(GroupConversationOptions.hideIdlePreferenceKey) ??
          false,
    );
    widget.onHideIdle(hide);
  }

  Future<void> _configure(List<String> rooms, bool idle) async {
    final manager = NgScope.maybeOf(context)?.connManager;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      // A pushed room route can sit above NgScope. The application root has
      // already initialized the shared service with its connection manager.
      if (manager != null) await push.initialize(manager);
      if (!mounted) return;
      await push.configureGroups(widget.connection, rooms, idle: idle);
    } catch (_) {
      if (mounted) {
        setState(() => error = context.sharedL10n.rel_svc_push_setup_failed);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    push.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final same = push.connectionId == widget.connection.id;
    final rooms = same ? push.groupRooms : <String>[];
    final selected = rooms.contains(widget.roomId);
    final blocked = busy || push.enabling || !push.enabled || !same;
    return Column(
      children: [
        SwitchListTile(
          key: const Key('group-hide-idle'),
          title: Text(l.group_hide_idle),
          value: hide,
          onChanged: (value) async {
            setState(() => hide = value);
            widget.onHideIdle(value);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool(
              GroupConversationOptions.hideIdlePreferenceKey,
              value,
            );
          },
        ),
        if (push.supported) ...[
          SwitchListTile(
            key: const Key('group-push-opt-in'),
            title: Text(l.group_push_messages),
            subtitle: Text(l.group_push_disclosure),
            value: selected,
            onChanged: blocked
                ? null
                : (value) {
                    final next = [
                      ...rooms.where((room) => room != widget.roomId),
                      if (value) widget.roomId,
                    ];
                    unawaited(
                      _configure(next, next.isNotEmpty && push.groupIdle),
                    );
                  },
          ),
          SwitchListTile(
            key: const Key('group-push-idle'),
            title: Text(l.group_push_idle),
            value: selected && push.groupIdle,
            onChanged: blocked || !selected
                ? null
                : (value) => unawaited(_configure(rooms, value)),
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
        ],
      ],
    );
  }
}
