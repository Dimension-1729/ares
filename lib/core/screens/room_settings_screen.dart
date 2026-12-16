// Group room creation sheet, room settings screen, and shared room editor
// controls (image picker, context fields, seatable member picker).
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../bots/bot_face_builder.dart';
import '../bots/pantheon.dart';
import '../bots/room_image_store.dart';
import '../bots/room_medallion.dart';
import '../l10n/l10n.dart';
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/cross_machine_rooms.dart';
import '../services/live_change_refresher.dart';
import '../services/remote_workspace.dart';
import 'bot_profile_forms.dart';
import 'cross_machine_room_widgets.dart';

/// Draft values submitted by [CreateRoomSheet].
@immutable
class CreateRoomDraft {
  const CreateRoomDraft({
    required this.name,
    required this.roomId,
    required this.members,
    this.peerBots = const [],
    this.customImageDataUrl,
    this.purpose = '',
    this.notes = '',
    this.routing = 'everyone',
    this.leadMemberId = '',
  });

  final String name;
  final String roomId;
  final List<RoomMember> members;
  final List<DiscoveredPeerBot> peerBots;
  final String? customImageDataUrl;
  final String purpose;
  final String notes;
  final String routing;
  final String leadMemberId;

  /// True when the user entered any non-default room context to write after
  /// `groups.create` succeeds.
  bool get hasContext =>
      purpose.trim().isNotEmpty ||
      notes.trim().isNotEmpty ||
      routing != 'everyone';
}

/// Outcome returned when [RoomSettingsScreen] closes.
@immutable
class RoomSettingsResult {
  const RoomSettingsResult({
    required this.room,
    this.context,
    this.disbanded = false,
  });

  final RoomSummary room;
  final RoomContext? context;
  final bool disbanded;
}

/// Unique selection key for [RoomMemberPicker] so a local profile and a peer
/// member sharing the same profile name never collide.
String roomMemberSelectionKey(RoomMember member) =>
    member.isPeer ? 'peer:${member.memberId}' : member.profile;

/// One selectable agent in [RoomMemberPicker].
@immutable
class RoomMemberOption {
  const RoomMemberOption({
    required this.profile,
    required this.title,
    this.handle = '',
    this.displayName = '',
    this.existingMember,
    this.locked = false,
  });

  final String profile;
  final String title;
  final String handle;
  final String displayName;
  final RoomMember? existingMember;

  /// Peer members from another gateway cannot be removed via
  /// `groups.members.update`, so they remain locked in the picker.
  final bool locked;

  String get selectionKey => locked && existingMember != null
      ? 'peer:${existingMember!.memberId}'
      : profile;

  RoomMember toMember() {
    final kept = existingMember;
    if (kept != null) return kept;
    return RoomMember(
      memberId: profile,
      profile: profile,
      handle: handle,
      displayName: displayName,
    );
  }
}

/// Builds the ordered list of seatable agents for creating or editing a room,
/// matching `groups.capabilities.seatable_profiles` when present and keeping
/// existing seated members (including peer seats) visible.
List<RoomMemberOption> buildRoomMemberOptions({
  required List<BotRosterProfile> roster,
  List<String>? seatableProfiles,
  List<RoomMember> existingMembers = const [],
}) {
  final rosterByName = <String, BotRosterProfile>{
    for (final bot in roster) bot.name: bot,
  };
  final existingLocalByProfile = <String, RoomMember>{
    for (final member in existingMembers)
      if (!member.isPeer) member.profile: member,
  };
  final seen = <String>{};
  final options = <RoomMemberOption>[];

  void addProfile(String profile, {RoomMember? existing}) {
    final isPeer = existing?.isPeer == true;
    final key = isPeer ? 'peer:${existing!.memberId}' : profile;
    if (!seen.add(key)) return;
    final bot = isPeer ? null : rosterByName[profile];
    final title = bot != null
        ? bot.title
        : (existing != null ? existing.title : profile);
    options.add(
      RoomMemberOption(
        profile: profile,
        title: title,
        handle: bot?.handle ?? existing?.handle ?? '',
        displayName: bot != null && bot.displayName.isNotEmpty
            ? bot.displayName
            : (existing?.displayName ?? ''),
        existingMember: existing,
        locked: isPeer,
      ),
    );
  }

  // Keep existing seated members in their current order first so kept seats
  // preserve identity (and offline/peer seats remain visible).
  for (final member in existingMembers) {
    addProfile(member.profile, existing: member);
  }

  if (seatableProfiles != null) {
    for (final profile in seatableProfiles) {
      addProfile(profile, existing: existingLocalByProfile[profile]);
    }
  } else {
    for (final bot in roster) {
      addProfile(bot.name, existing: existingLocalByProfile[bot.name]);
    }
  }

  return List<RoomMemberOption>.unmodifiable(options);
}

/// Shared seatable-member chip picker used by both [CreateRoomSheet] and
/// [RoomSettingsScreen]. Honours the server's [maxMembers] cap (6) and locks
/// peer seats that cannot be changed locally.
class RoomMemberPicker extends StatelessWidget {
  const RoomMemberPicker({
    super.key,
    required this.options,
    required this.selectedProfiles,
    required this.enabled,
    required this.onToggle,
    this.maxMembers = roomMaxMembers,
  });

  final List<RoomMemberOption> options;
  final Set<String> selectedProfiles;
  final bool enabled;
  final void Function(String profile, bool selected) onToggle;
  final int maxMembers;

  @override
  Widget build(BuildContext context) {
    final atMax = selectedProfiles.length >= maxMembers;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          Builder(
            builder: (_) {
              final keyId = option.selectionKey;
              final isSelected = selectedProfiles.contains(keyId);
              final canTap =
                  enabled && !option.locked && (isSelected || !atMax);
              return FilterChip(
                key: option.locked
                    ? Key(
                        'room-member-chip-peer-${option.existingMember?.memberId ?? option.profile}',
                      )
                    : Key('room-member-chip-${option.profile}'),
                label: Text(option.title),
                selected: isSelected,
                onSelected: canTap ? (v) => onToggle(keyId, v) : null,
              );
            },
          ),
      ],
    );
  }
}

/// Shared room medallion preview + "Choose image" / "Use member faces"
/// controls + plain device-only notice.
class RoomImageControls extends StatelessWidget {
  const RoomImageControls({
    super.key,
    required this.members,
    required this.roster,
    this.avatarOf,
    this.localPantheon = const {},
    this.customImage,
    required this.enabled,
    required this.onChoose,
    required this.onReset,
    this.error,
    this.medallionSize = 96,
    this.semanticLabel,
  });

  final List<RoomMember> members;
  final List<BotRosterProfile> roster;
  final Uint8List? Function(BotRosterProfile bot)? avatarOf;
  final Map<String, PantheonLook> localPantheon;
  final Uint8List? customImage;
  final bool enabled;
  final VoidCallback onChoose;
  final VoidCallback onReset;
  final String? error;
  final double medallionSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: RoomMedallion(
            key: const Key('room-image-preview'),
            members: members,
            roster: roster,
            avatarOf: avatarOf,
            localPantheon: localPantheon,
            customImage: customImage,
            size: medallionSize,
            semanticLabel: semanticLabel,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('room-image-choose'),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(l10n.ng_room_image_choose),
              onPressed: enabled ? onChoose : null,
            ),
            if (customImage != null)
              TextButton(
                key: const Key('room-image-reset'),
                onPressed: enabled ? onReset : null,
                child: Text(l10n.ng_room_image_use_faces),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.ng_room_image_device_only,
          key: const Key('room-image-device-note'),
          textAlign: TextAlign.center,
          style: NgType.caption.copyWith(color: c.text2),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(
            error!,
            key: const Key('room-image-error'),
            textAlign: TextAlign.center,
            style: NgType.caption.copyWith(color: c.danger),
          ),
        ],
      ],
    );
  }
}

/// Shared Purpose / Shared notes / Who replies (Everyone / Lead / Auto) + Lead
/// member picker fields used by both [CreateRoomSheet] and
/// [RoomSettingsScreen].
class RoomContextFields extends StatelessWidget {
  const RoomContextFields({
    super.key,
    required this.purposeController,
    required this.notesController,
    required this.routing,
    required this.leadMemberId,
    required this.members,
    required this.enabled,
    required this.onRoutingChanged,
    required this.onLeadChanged,
    this.roster = const [],
  });

  final TextEditingController purposeController;
  final TextEditingController notesController;
  final String routing;
  final String leadMemberId;
  final List<RoomMember> members;
  final bool enabled;
  final ValueChanged<String> onRoutingChanged;
  final ValueChanged<String> onLeadChanged;
  final List<BotRosterProfile> roster;

  String _memberLabel(RoomMember member) {
    for (final bot in roster) {
      if (bot.name == member.profile) return bot.title;
    }
    return member.title;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final validLead = members.any((m) => m.memberId == leadMemberId)
        ? leadMemberId
        : null;
    final memberSig = members.map((m) => m.memberId).join(',');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('room-context-purpose'),
          controller: purposeController,
          enabled: enabled,
          maxLength: 500,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: l10n.ng_room_purpose_label,
            hintText: l10n.ng_room_purpose_hint,
            border: const OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('room-context-notes'),
          controller: notesController,
          enabled: enabled,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: l10n.ng_room_notes_label,
            hintText: l10n.ng_room_notes_hint,
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.ng_room_who_replies,
          style: NgType.label.copyWith(color: c.text2),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('room-routing-everyone'),
              label: Text(l10n.ng_room_routing_everyone),
              selected: routing == 'everyone',
              onSelected: enabled ? (_) => onRoutingChanged('everyone') : null,
            ),
            ChoiceChip(
              key: const Key('room-routing-lead'),
              label: Text(l10n.ng_room_routing_lead),
              selected: routing == 'lead',
              onSelected: enabled ? (_) => onRoutingChanged('lead') : null,
            ),
            ChoiceChip(
              key: const Key('room-routing-auto'),
              label: Text(l10n.ng_room_routing_auto),
              selected: routing == 'auto',
              onSelected: enabled ? (_) => onRoutingChanged('auto') : null,
            ),
          ],
        ),
        if (routing == 'lead') ...[
          const SizedBox(height: 12),
          KeyedSubtree(
            key: const Key('room-routing-lead-picker'),
            child: DropdownButtonFormField<String>(
              key: ValueKey('lead-$validLead-$memberSig'),
              isExpanded: true,
              initialValue: validLead,
              decoration: InputDecoration(
                labelText: l10n.ng_room_lead_label,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final m in members)
                  DropdownMenuItem<String>(
                    key: Key('room-lead-option-${m.memberId}'),
                    value: m.memberId,
                    child: Text(
                      _memberLabel(m),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: enabled
                  ? (value) {
                      if (value != null) onLeadChanged(value);
                    }
                  : null,
            ),
          ),
          if (validLead == null) ...[
            const SizedBox(height: 6),
            Text(
              l10n.ng_room_lead_required,
              style: NgType.caption.copyWith(color: c.text2),
            ),
          ],
        ],
      ],
    );
  }
}

/// Modal bottom sheet for creating a new group room, with live medallion
/// preview, optional custom image, seatable member picker, and collapsed
/// optional Room context fields.
class CreateRoomSheet extends StatefulWidget {
  const CreateRoomSheet({
    super.key,
    required this.roster,
    required this.onCreate,
    this.capabilities,
    this.avatarOf,
    this.localPantheon = const {},
    this.pickAvatarImage,
    this.homeConnection,
    this.peerConnectionsLoader,
    this.openPeerSession,
  });

  final List<BotRosterProfile> roster;
  final RoomCapabilities? capabilities;
  final Uint8List? Function(BotRosterProfile bot)? avatarOf;
  final Map<String, PantheonLook> localPantheon;
  final Future<String?> Function()? pickAvatarImage;
  final SavedConnection? homeConnection;
  final PeerConnectionsLoader? peerConnectionsLoader;
  final PeerGatewaySessionOpener? openPeerSession;

  /// Submits the draft; returns null on success (sheet closes) or an error
  /// message to display inline while preserving typed input.
  final Future<String?> Function(CreateRoomDraft draft) onCreate;

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final _nameInput = TextEditingController();
  final _purposeInput = TextEditingController();
  final _notesInput = TextEditingController();
  final Set<String> _selected = {};
  final Map<String, DiscoveredPeerBot> _selectedPeers = {};
  List<SavedConnection> _peerConnections = const [];
  String? _selectedPeerConnectionId;
  int _peerPickerEpoch = 0;
  int _peerRefreshGen = 0;
  bool _disposed = false;
  List<DiscoveredPeerBot> _discoveredPeerBots = const [];
  bool _discoveringPeers = false;
  String? _peerDiscoveryError;
  Object? _homeAccount;
  bool _contextExpanded = false;
  String _routing = 'everyone';
  String _leadMemberId = '';
  String? _customImageDataUrl;
  Uint8List? _customImageBytes;
  String? _imageError;
  String? _submitError;
  bool _busy = false;
  bool _pickingImage = false;

  @override
  void initState() {
    super.initState();
    _nameInput.addListener(_onInputChanged);
    final home = widget.homeConnection;
    if (home != null) {
      _homeAccount = ConnectionMutationBarrier.capture(home.id);
    }
    ConnectionMutationBarrier.addListener(_onConnectionsChanged);
    if (widget.capabilities?.seatsPeers == true &&
        widget.peerConnectionsLoader != null) {
      unawaited(_loadPeerConnections());
    }
  }

  void _onConnectionsChanged() {
    if (!mounted || _disposed) return;
    final staleIds = <String>{
      for (final c in _peerConnections)
        if (!c.isSnapshotCurrent) c.id,
      for (final b in _discoveredPeerBots)
        if (!b.connection.isSnapshotCurrent) b.connection.id,
      for (final b in _selectedPeers.values)
        if (!b.connection.isSnapshotCurrent) b.connection.id,
    };
    if (staleIds.isEmpty) return;
    _invalidateStalePeers(staleIds);
    unawaited(_refreshPeerConnections(preserveSelection: false));
  }

  void _invalidateStalePeers(Set<String> staleIds) {
    setState(() {
      _selectedPeers.removeWhere(
        (_, b) =>
            staleIds.contains(b.connection.id) ||
            !b.connection.isSnapshotCurrent,
      );
      if (_discoveredPeerBots.any(
        (b) =>
            staleIds.contains(b.connection.id) ||
            !b.connection.isSnapshotCurrent,
      )) {
        _discoveredPeerBots = const [];
      }
      if (_selectedPeerConnectionId != null &&
          staleIds.contains(_selectedPeerConnectionId)) {
        _selectedPeerConnectionId = null;
        _peerPickerEpoch++;
      }
      _peerDiscoveryError = context.sharedL10n.ng_h1xm_peer_changed_refresh;
    });
  }

  Future<void> _loadPeerConnections() =>
      _refreshPeerConnections(preserveSelection: true);

  Future<void> _refreshPeerConnections({
    required bool preserveSelection,
  }) async {
    final loader = widget.peerConnectionsLoader;
    if (loader == null || !mounted || _disposed) return;
    final gen = ++_peerRefreshGen;
    try {
      final loaded = await loader();
      if (!mounted || _disposed || gen != _peerRefreshGen) return;
      setState(() {
        _peerConnections = loaded;
        if (preserveSelection) {
          _selectedPeerConnectionId = loaded.isNotEmpty
              ? loaded.first.id
              : null;
        } else if (_selectedPeerConnectionId != null &&
            !loaded.any(
              (c) => c.id == _selectedPeerConnectionId && c.isSnapshotCurrent,
            )) {
          _selectedPeerConnectionId = null;
        }
        _peerPickerEpoch++;
      });
    } catch (_) {
      // Peer connections are optional for creating a room.
    }
  }

  Future<void> _discoverPeerBots() async {
    final home = widget.homeConnection;
    final peer = _peerConnections
        .where((c) => c.id == _selectedPeerConnectionId)
        .firstOrNull;
    if (home == null || peer == null || _discoveringPeers || _busy) return;
    final l = context.sharedL10n;
    if (!peer.isSnapshotCurrent) {
      _invalidateStalePeers({peer.id});
      await _refreshPeerConnections(preserveSelection: false);
      return;
    }
    setState(() {
      _discoveringPeers = true;
      _peerDiscoveryError = null;
      _discoveredPeerBots = const [];
    });
    try {
      final coordinator = CrossMachineRoomCoordinator(
        homeConnection: home,
        openPeerSession: widget.openPeerSession,
      );
      final result = await coordinator.discoverPeerConnection(
        peer,
        homeStillCurrent: () =>
            mounted &&
            !_disposed &&
            ConnectionMutationBarrier.isCurrent(home.id, _homeAccount),
      );
      if (!mounted || _disposed) return;
      setState(() {
        _discoveredPeerBots = result.bots;
        _discoveringPeers = false;
        if (result.bots.isEmpty) {
          _peerDiscoveryError = l.ng_h1xm_peer_no_bots(peer.label);
        }
      });
    } on WorkspaceException catch (e) {
      if (!mounted || _disposed) return;
      if (e.reason == WorkspaceFailure.stale && !peer.isSnapshotCurrent) {
        setState(() => _discoveringPeers = false);
        _invalidateStalePeers({peer.id});
        await _refreshPeerConnections(preserveSelection: false);
        return;
      }
      setState(() {
        _discoveringPeers = false;
        _peerDiscoveryError = l.ng_h1xm_peer_discover_failed(peer.label, '$e');
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _discoveringPeers = false;
        _peerDiscoveryError = l.ng_h1xm_peer_discover_failed(peer.label, '$e');
      });
    }
  }

  void _togglePeerBot(DiscoveredPeerBot bot, bool selected) {
    setState(() {
      if (selected) {
        if (_selected.length + _selectedPeers.length < roomMaxMembers) {
          _selectedPeers[bot.selectionKey] = bot;
        }
      } else {
        _selectedPeers.remove(bot.selectionKey);
      }
    });
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _disposed = true;
    ConnectionMutationBarrier.removeListener(_onConnectionsChanged);
    _nameInput.removeListener(_onInputChanged);
    _nameInput.dispose();
    _purposeInput.dispose();
    _notesInput.dispose();
    super.dispose();
  }

  List<RoomMemberOption> get _options => buildRoomMemberOptions(
    roster: widget.roster,
    seatableProfiles: widget.capabilities?.seatableProfiles,
  );

  List<RoomMember> _selectedMembers(List<RoomMemberOption> options) => [
    for (final option in options)
      if (_selected.contains(option.profile)) option.toMember(),
  ];

  bool get _supportsContext =>
      widget.capabilities == null ||
      widget.capabilities!.supports('groups.context');

  Future<void> _chooseImage() async {
    if (_busy || _pickingImage) return;
    final l10n = context.sharedL10n;
    setState(() {
      _pickingImage = true;
      _imageError = null;
    });
    try {
      final dataUrl = await pickRoomImage(
        pickAvatarImage: widget.pickAvatarImage,
      );
      if (!mounted) return;
      if (dataUrl == null) {
        setState(() => _pickingImage = false);
        return;
      }
      final bytes = DisplayThumbnail.decode(dataUrl);
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _pickingImage = false;
          _imageError = l10n.ng_room_image_unreadable;
        });
        return;
      }
      setState(() {
        _pickingImage = false;
        _customImageDataUrl = dataUrl;
        _customImageBytes = bytes;
        _imageError = null;
      });
    } on BotAvatarTooLarge {
      if (!mounted) return;
      setState(() {
        _pickingImage = false;
        _imageError = l10n.ng_room_image_too_large;
      });
    } on RoomImageTooLarge {
      if (!mounted) return;
      setState(() {
        _pickingImage = false;
        _imageError = l10n.ng_room_image_too_large;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pickingImage = false;
        _imageError = l10n.ng_room_image_unreadable;
      });
    }
  }

  void _resetImage() {
    setState(() {
      _customImageDataUrl = null;
      _customImageBytes = null;
      _imageError = null;
    });
  }

  void _toggleMember(String profile, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(profile);
      } else {
        _selected.remove(profile);
        if (_leadMemberId == profile) _leadMemberId = '';
      }
      if (_routing == 'lead' &&
          !_selected.contains(_leadMemberId) &&
          _selected.isNotEmpty) {
        _leadMemberId = _selectedMembers(_options).first.memberId;
      }
    });
  }

  void _onRoutingChanged(String next, List<RoomMember> members) {
    setState(() {
      _routing = next;
      if (next == 'lead') {
        if (!members.any((m) => m.memberId == _leadMemberId)) {
          _leadMemberId = members.isNotEmpty ? members.first.memberId : '';
        }
      } else {
        _leadMemberId = '';
      }
    });
  }

  List<RoomMember> _allContextMembers(
    List<RoomMember> localMembers,
    List<DiscoveredPeerBot> peerBots,
  ) {
    if (peerBots.isEmpty) return localMembers;
    final built = buildCrossMachineRoster(
      localMembers: localMembers,
      peerBots: peerBots,
    );
    if (built.isOk) return built.members;
    return [
      ...localMembers,
      for (final p in peerBots)
        RoomMember(
          memberId: p.profile.handle,
          profile: p.profile.name,
          handle: p.profile.handle,
          displayName: '${p.profile.title} · ${p.connection.label}',
        ),
    ];
  }

  Future<void> _submit(List<RoomMember> members) async {
    if (_busy) return;
    final trimmedName = _nameInput.text.trim();
    final peerBots = _selectedPeers.values.toList(growable: false);
    final totalSelected = members.length + peerBots.length;
    final hasEnough = peerBots.isEmpty
        ? members.isNotEmpty
        : totalSelected >= roomMinMembers;
    if (trimmedName.isEmpty || !hasEnough || totalSelected > roomMaxMembers) {
      return;
    }
    final allMembers = _allContextMembers(members, peerBots);
    if (_routing == 'lead' &&
        !allMembers.any((m) => m.memberId == _leadMemberId)) {
      return;
    }
    if (peerBots.isNotEmpty) {
      final l = context.sharedL10n;
      Future<bool> rejectIfAnyPeerStale() async {
        final staleIds = <String>{
          for (final p in peerBots)
            if (!p.connection.isSnapshotCurrent) p.connection.id,
        };
        if (staleIds.isEmpty) return false;
        _invalidateStalePeers(staleIds);
        setState(() => _submitError = l.ng_h1xm_peer_changed_refresh);
        await _refreshPeerConnections(preserveSelection: false);
        return true;
      }

      if (await rejectIfAnyPeerStale()) return;
      if (!mounted) return;
      final homeLabel = widget.homeConnection?.label ?? '';
      final confirmed = await showPeerGrantConfirmationDialog(
        context,
        homeLabel: homeLabel,
        targets: [
          for (final p in peerBots)
            '@${p.profile.handle} (${p.connection.label} · ${p.targetState.endpointUrl})',
        ],
      );
      if (!confirmed || !mounted || _disposed) return;
      if (await rejectIfAnyPeerStale()) return;
    }
    setState(() {
      _busy = true;
      _submitError = null;
    });
    final slug = trimmedName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final roomId = slug.isNotEmpty
        ? 'room-$slug'
        : 'room-${const Uuid().v4().substring(0, 8)}';
    final error = await widget.onCreate(
      CreateRoomDraft(
        name: trimmedName,
        roomId: roomId,
        members: members,
        peerBots: peerBots,
        customImageDataUrl: _customImageDataUrl,
        purpose: _purposeInput.text,
        notes: _notesInput.text,
        routing: _routing,
        leadMemberId: _routing == 'lead' ? _leadMemberId : '',
      ),
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _submitError = error;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final options = _options;
    final members = _selectedMembers(options);
    final peerBots = _selectedPeers.values.toList(growable: false);
    final allMembers = _allContextMembers(members, peerBots);
    final totalSelected = members.length + peerBots.length;
    final hasEnoughMembers = peerBots.isEmpty
        ? members.isNotEmpty
        : totalSelected >= roomMinMembers;
    final leadMissing =
        _routing == 'lead' &&
        !allMembers.any((m) => m.memberId == _leadMemberId);
    final canCreate =
        !_busy &&
        !_pickingImage &&
        _nameInput.text.trim().isNotEmpty &&
        hasEnoughMembers &&
        totalSelected <= roomMaxMembers &&
        !leadMissing;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom +
              MediaQuery.of(context).padding.bottom +
              20,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.ng_bots_create_room,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.close,
                      icon: const Icon(Icons.close),
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                RoomImageControls(
                  members: allMembers,
                  roster: widget.roster,
                  avatarOf: widget.avatarOf,
                  localPantheon: widget.localPantheon,
                  customImage: _customImageBytes,
                  enabled: !_busy && !_pickingImage,
                  onChoose: () => unawaited(_chooseImage()),
                  onReset: _resetImage,
                  error: _imageError,
                  medallionSize: 88,
                  semanticLabel: _nameInput.text.trim().isNotEmpty
                      ? _nameInput.text.trim()
                      : l10n.ng_bots_create_room,
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('room-create-name'),
                  controller: _nameInput,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: l10n.ng_bots_room_name,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                RoomMemberPicker(
                  options: options,
                  selectedProfiles: _selected,
                  enabled: !_busy,
                  maxMembers: (roomMaxMembers - _selectedPeers.length).clamp(
                    0,
                    roomMaxMembers,
                  ),
                  onToggle: _toggleMember,
                ),
                if (widget.capabilities?.seatsPeers == true &&
                    _peerConnections.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CreateRoomPeerPickerSection(
                    peerConnections: _peerConnections,
                    selectedPeerConnectionId: _selectedPeerConnectionId,
                    peerPickerEpoch: _peerPickerEpoch,
                    onPeerConnectionChanged: (id) => setState(() {
                      _selectedPeerConnectionId = id;
                      _discoveredPeerBots = const [];
                      _peerDiscoveryError = null;
                    }),
                    onDiscover: () => unawaited(_discoverPeerBots()),
                    discovering: _discoveringPeers,
                    discoveryError: _peerDiscoveryError,
                    discoveredBots: _discoveredPeerBots,
                    selectedPeerKeys: _selectedPeers.keys.toSet(),
                    totalSelectedCount: totalSelected,
                    enabled: !_busy,
                    onTogglePeerBot: _togglePeerBot,
                  ),
                ],
                const SizedBox(height: 12),
                if (members.isEmpty && _selectedPeers.isEmpty)
                  Text(
                    l10n.ng_bots_select_member,
                    style: NgType.caption.copyWith(color: c.text2),
                  ),
                if (_supportsContext) ...[
                  const SizedBox(height: 8),
                  Material(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                    child: InkWell(
                      key: const Key('room-create-context-toggle'),
                      borderRadius: BorderRadius.circular(NgRadii.sm),
                      onTap: _busy
                          ? null
                          : () => setState(
                              () => _contextExpanded = !_contextExpanded,
                            ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l10n.ng_room_context_section,
                                    style: NgType.label.copyWith(color: c.text),
                                  ),
                                  Text(
                                    l10n.ng_room_context_optional,
                                    style: NgType.caption.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _contextExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: c.text2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_contextExpanded) ...[
                    const SizedBox(height: 12),
                    RoomContextFields(
                      purposeController: _purposeInput,
                      notesController: _notesInput,
                      routing: _routing,
                      leadMemberId: _leadMemberId,
                      members: allMembers,
                      roster: widget.roster,
                      enabled: !_busy,
                      onRoutingChanged: (r) => _onRoutingChanged(r, allMembers),
                      onLeadChanged: (id) => setState(() => _leadMemberId = id),
                    ),
                  ],
                ],
                if (_submitError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _submitError!,
                    key: const Key('room-create-error'),
                    style: NgType.bodySmall.copyWith(color: c.danger),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('room-create-submit'),
                  onPressed: canCreate
                      ? () => unawaited(_submit(members))
                      : null,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.ng_bots_create_room),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full settings screen for one group room: on-device room image, plus
/// capability-gated rename (`groups.rename`), context (`groups.context`),
/// members (`groups.members.update`), and permanent disband (`groups.disband`).
class RoomSettingsScreen extends StatefulWidget {
  const RoomSettingsScreen({
    super.key,
    required this.owner,
    required this.route,
    required this.connection,
    required this.room,
    this.initialCapabilities,
    this.initialContext,
    this.roster = const [],
    this.avatars = const {},
    this.localPantheon = const {},
    this.pickAvatarImage,
  });

  final RemoteWorkspaceOwner owner;
  final WorkspaceRoute route;
  final SavedConnection connection;
  final RoomSummary room;
  final RoomCapabilities? initialCapabilities;
  final RoomContext? initialContext;
  final List<BotRosterProfile> roster;
  final Map<String, String> avatars;
  final Map<String, PantheonLook> localPantheon;
  final Future<String?> Function()? pickAvatarImage;

  @override
  State<RoomSettingsScreen> createState() => _RoomSettingsScreenState();
}

class _RoomSettingsScreenState extends State<RoomSettingsScreen>
    with WidgetsBindingObserver {
  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  Object? _account;
  void Function()? _unwatchGroups;
  final _groupsBroadcasts = BroadcastIdDeduper();
  LiveChangeRefresher? _roomRefresher;
  bool _appActive = true;

  late RoomSummary _room;
  RoomCapabilities? _caps;
  RoomContext _savedContext = const RoomContext();
  List<BotRosterProfile> _roster = const [];
  Map<String, String> _avatars = const {};
  Map<String, PantheonLook> _localPantheon = const {};
  Uint8List? _customImage;

  final _nameInput = TextEditingController();
  final _purposeInput = TextEditingController();
  final _notesInput = TextEditingController();
  String _routing = 'everyone';
  String _leadMemberId = '';
  Set<String> _selectedProfiles = {};

  bool _loading = true;
  bool _mutating = false;
  bool _disbanded = false;
  String? _loadError;
  String? _imageError;
  String? _nameError;
  String? _contextError;
  String? _membersError;
  String? _disbandError;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _caps = widget.initialCapabilities;
    _savedContext = widget.initialContext ?? const RoomContext();
    _roster = widget.roster;
    _avatars = widget.avatars;
    _localPantheon = widget.localPantheon;
    _syncEditorsFromState(resetInputs: true);
    _nameInput.addListener(_onInputChanged);
    _purposeInput.addListener(_onInputChanged);
    _notesInput.addListener(_onInputChanged);
    _account = ConnectionMutationBarrier.capture(widget.route.connectionId);
    ConnectionMutationBarrier.addListener(_onAccountChanged);
    RoomImageStore.revision.addListener(_onRoomImagesChanged);
    WidgetsBinding.instance.addObserver(this);
    _roomRefresher = LiveChangeRefresher(
      refresh: _refreshFromLiveChange,
      isVisible: () =>
          !_mutating &&
          !_loading &&
          isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: _appActive,
          ),
    );
    unawaited(_loadDeviceState());
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) _roomRefresher?.cancelPending();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unwatchGroups?.call();
    _unwatchGroups = null;
    _roomRefresher?.dispose();
    RoomImageStore.revision.removeListener(_onRoomImagesChanged);
    ConnectionMutationBarrier.removeListener(_onAccountChanged);
    _nameInput
      ..removeListener(_onInputChanged)
      ..dispose();
    _purposeInput
      ..removeListener(_onInputChanged)
      ..dispose();
    _notesInput
      ..removeListener(_onInputChanged)
      ..dispose();
    _pane?.close();
    super.dispose();
  }

  void _onRoomImagesChanged() {
    unawaited(_loadDeviceState());
  }

  void _onAccountChanged() {
    if (ConnectionMutationBarrier.isCurrent(
      widget.route.connectionId,
      _account,
    )) {
      return;
    }
    _pane?.invalidate();
    _target = null;
    if (mounted) {
      setState(() {
        _loading = false;
        _mutating = false;
        _loadError = context.sharedL10n.ng_bots_account_changed_refresh;
      });
    }
  }

  bool _owns(WorkspaceTarget target) =>
      mounted &&
      identical(target, _target) &&
      target.isCurrent &&
      ConnectionMutationBarrier.isCurrent(widget.route.connectionId, _account);

  Future<WorkspaceTarget> _bound() async {
    final existing = _target;
    if (existing != null && existing.isCurrent) return existing;
    _unwatchGroups?.call();
    _unwatchGroups = null;
    _pane?.close();
    final pane = _pane = widget.owner.pane();
    final bound = await pane.bind(widget.route);
    if (!mounted || !identical(pane, _pane)) return bound;
    _target = bound;
    _unwatchGroups = bound.liveEventWatcher?.call(const {'groups.changed'}, (
      event,
    ) {
      if (!_groupsBroadcasts.accept(event.data['broadcast_id'])) return;
      if (!matchesGroupsChanged(event.data, roomId: _room.roomId)) return;
      _roomRefresher?.notify();
    });
    return bound;
  }

  Future<void> _refreshFromLiveChange() async {
    final target = _target;
    if (target == null || !_owns(target) || _mutating) return;
    try {
      final fresh = await target.roomState(_room.roomId);
      if (!_owns(target) || _mutating) return;
      final nameDirty = _nameInput.text.trim() != _room.name;
      final contextDirty =
          _purposeInput.text.trim() != _savedContext.purpose.trim() ||
          _notesInput.text.trim() != _savedContext.notes.trim() ||
          _routing != _savedContext.routing ||
          (_routing == 'lead' && _leadMemberId != _savedContext.leadMemberId);
      final membersDirty = _membersChanged;
      setState(() {
        _room = fresh.room;
        _savedContext = fresh.context ?? const RoomContext();
        if (!nameDirty) _nameInput.text = _room.name;
        if (!contextDirty) {
          _purposeInput.text = _savedContext.purpose;
          _notesInput.text = _savedContext.notes;
          _routing = _savedContext.routing;
          _leadMemberId = _savedContext.leadMemberId;
        }
        if (!membersDirty) {
          _selectedProfiles = {
            for (final m in _room.members) roomMemberSelectionKey(m),
          };
        }
      });
    } catch (_) {
      // Quiet live refresh: user-initiated reloads surface errors.
    }
  }

  Future<void> _loadDeviceState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final img = RoomImageStore.readBytes(
        prefs,
        widget.connection.id,
        _room.roomId,
      );
      final looks = _localPantheon.isNotEmpty
          ? _localPantheon
          : readLocalPantheonLooks(prefs, widget.connection.id);
      if (!mounted) return;
      setState(() {
        _customImage = img;
        _localPantheon = looks;
      });
    } on Exception {
      // Device prefs unavailable: stay on default member faces.
    }
  }

  void _syncEditorsFromState({required bool resetInputs}) {
    if (resetInputs) {
      _nameInput.text = _room.name;
      _purposeInput.text = _savedContext.purpose;
      _notesInput.text = _savedContext.notes;
      _routing = _savedContext.routing;
      _leadMemberId = _savedContext.leadMemberId;
      _selectedProfiles = {
        for (final m in _room.members) roomMemberSelectionKey(m),
      };
    }
  }

  Future<void> _load({bool keepErrors = false}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
      if (!keepErrors) {
        _nameError = null;
        _contextError = null;
        _membersError = null;
        _disbandError = null;
      }
    });
    try {
      final target = await _bound();
      if (!_owns(target)) return;
      final caps = await target.roomCapabilities(roomId: _room.roomId);
      if (!_owns(target)) return;
      final state = await target.roomState(_room.roomId);
      if (!_owns(target)) return;
      var roster = _roster;
      if (roster.isEmpty) {
        try {
          final fetched = await target.botRoster(includeSessions: false);
          if (_owns(target)) roster = fetched.profiles;
        } catch (_) {
          // Roster is optional here; unknown members fall back to default god.
        }
      }
      if (!_owns(target)) return;
      setState(() {
        _caps = caps;
        _room = state.room;
        _savedContext = state.context ?? const RoomContext();
        _roster = roster;
        _syncEditorsFromState(resetInputs: true);
        _loading = false;
        _loadError = null;
      });
      unawaited(_loadAvatars(target, roster));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = context.sharedL10n.ng_bots_room_load_failed('$e');
      });
    }
  }

  Future<void> _loadAvatars(
    WorkspaceTarget target,
    List<BotRosterProfile> roster,
  ) async {
    for (final bot in roster) {
      if (!bot.hasAvatar || _avatars.containsKey(bot.name)) continue;
      if (!_owns(target)) return;
      try {
        final image = await target.botProfileAvatarUrl(bot.name);
        if (!_owns(target)) return;
        if (image != null) {
          setState(() => _avatars = {..._avatars, bot.name: image});
        }
      } on WorkspaceException catch (e) {
        if (!_owns(target) || e.reason == WorkspaceFailure.unsupported) return;
      }
    }
  }

  Uint8List? _avatarOf(BotRosterProfile bot) =>
      bot.hasAvatar ? DisplayThumbnail.decode(_avatars[bot.name]) : null;

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _chooseImage() async {
    if (_mutating) return;
    final l10n = context.sharedL10n;
    setState(() {
      _mutating = true;
      _imageError = null;
    });
    try {
      final dataUrl = await pickRoomImage(
        pickAvatarImage: widget.pickAvatarImage,
      );
      if (!mounted) return;
      if (dataUrl == null) {
        setState(() => _mutating = false);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final savedBytes = await RoomImageStore.save(
        prefs,
        widget.connection.id,
        _room.roomId,
        dataUrl,
      );
      if (!mounted) return;
      setState(() {
        _customImage = savedBytes;
        _mutating = false;
        _imageError = null;
      });
    } on BotAvatarTooLarge {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _imageError = l10n.ng_room_image_too_large;
      });
    } on RoomImageTooLarge {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _imageError = l10n.ng_room_image_too_large;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _imageError = l10n.ng_room_image_unreadable;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _imageError = l10n.ng_room_image_save_failed;
      });
    }
  }

  Future<void> _resetImage() async {
    if (_mutating) return;
    setState(() {
      _mutating = true;
      _imageError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await RoomImageStore.remove(prefs, widget.connection.id, _room.roomId);
      if (!mounted) return;
      setState(() {
        _customImage = null;
        _mutating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _imageError = context.sharedL10n.ng_room_image_save_failed;
      });
    }
  }

  Future<void> _saveName() async {
    if (_mutating) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final nextName = _nameInput.text.trim();
    if (nextName.isEmpty || nextName == _room.name) return;
    final l10n = context.sharedL10n;
    setState(() {
      _mutating = true;
      _nameError = null;
    });
    try {
      final updated = await target.roomRename(
        _room.roomId,
        const Uuid().v4(),
        nextName,
      );
      if (!_owns(target)) return;
      setState(() {
        _room = updated;
        _nameInput.text = updated.name;
        _mutating = false;
      });
      _toast(l10n.ng_room_name_saved);
    } on RoomRefusal catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _nameError = e.message;
      });
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _nameError = l10n.ng_bots_room_refused(e.reason.name);
      });
    } catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _nameError = l10n.ng_bots_room_failed('$e');
      });
    }
  }

  Future<void> _saveContext() async {
    if (_mutating) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    if (_routing == 'lead' &&
        !_room.members.any((m) => m.memberId == _leadMemberId)) {
      return;
    }
    final l10n = context.sharedL10n;
    setState(() {
      _mutating = true;
      _contextError = null;
    });
    try {
      final updated = await target.roomContext(
        _room.roomId,
        eventId: const Uuid().v4(),
        purpose: _purposeInput.text.trim(),
        notes: _notesInput.text.trim(),
        routing: _routing,
        leadMemberId: _routing == 'lead' ? _leadMemberId : '',
      );
      if (!_owns(target)) return;
      setState(() {
        _savedContext = updated;
        _purposeInput.text = updated.purpose;
        _notesInput.text = updated.notes;
        _routing = updated.routing;
        _leadMemberId = updated.leadMemberId;
        _mutating = false;
      });
      _toast(l10n.ng_room_context_saved);
    } on RoomRefusal catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _contextError = e.message;
      });
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _contextError = l10n.ng_bots_room_refused(e.reason.name);
      });
    } catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _contextError = l10n.ng_bots_room_failed('$e');
      });
    }
  }

  List<RoomMemberOption> get _memberOptions => buildRoomMemberOptions(
    roster: _roster,
    seatableProfiles: _caps?.seatableProfiles,
    existingMembers: _room.members,
  );

  List<RoomMember> _selectedMembers(List<RoomMemberOption> options) => [
    for (final option in options)
      if (_selectedProfiles.contains(option.selectionKey)) option.toMember(),
  ];

  bool get _membersChanged {
    final current = {for (final m in _room.members) roomMemberSelectionKey(m)};
    if (current.length != _selectedProfiles.length) return true;
    return !current.containsAll(_selectedProfiles);
  }

  Future<void> _saveMembers() async {
    if (_mutating) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final options = _memberOptions;
    final members = _selectedMembers(options);
    if (members.isEmpty || !_membersChanged) return;
    final l10n = context.sharedL10n;
    setState(() {
      _mutating = true;
      _membersError = null;
    });
    try {
      final updated = await target.roomMembersUpdate(
        _room.roomId,
        eventId: const Uuid().v4(),
        expectedRevision: _room.revision,
        members: members,
      );
      if (!_owns(target)) return;
      setState(() {
        _room = updated;
        _selectedProfiles = {
          for (final m in updated.members) roomMemberSelectionKey(m),
        };
        if (_routing == 'lead' &&
            !updated.members.any((m) => m.memberId == _leadMemberId)) {
          _leadMemberId = updated.members.isNotEmpty
              ? updated.members.first.memberId
              : '';
        }
        _mutating = false;
      });
      _toast(l10n.ng_room_members_saved);
    } on RoomRefusal catch (e) {
      if (!_owns(target)) return;
      if (e.isRevisionConflict) {
        setState(() {
          _mutating = false;
          _membersError = l10n.ng_room_changed_reloaded;
        });
        await _reloadAfterConflict(target);
        return;
      }
      setState(() {
        _mutating = false;
        _membersError = e.message;
      });
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _membersError = l10n.ng_bots_room_refused(e.reason.name);
      });
    } catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _membersError = l10n.ng_bots_room_failed('$e');
      });
    }
  }

  Future<void> _reloadAfterConflict(WorkspaceTarget target) async {
    try {
      final fresh = await target.roomState(_room.roomId);
      if (!_owns(target)) return;
      setState(() {
        _room = fresh.room;
        _savedContext = fresh.context ?? const RoomContext();
        _syncEditorsFromState(resetInputs: true);
      });
    } catch (_) {
      // Keep the reload notice even if the refresh call fails.
    }
  }

  Future<void> _confirmAndDisband() async {
    if (_mutating) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('room-disband-dialog'),
        title: Text(l10n.ng_room_disband_confirm_title(_room.name)),
        content: Text(l10n.ng_room_disband_confirm_body),
        actions: [
          TextButton(
            key: const Key('room-disband-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('room-disband-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: c.danger,
              foregroundColor: c.onAccent,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.ng_room_disband),
          ),
        ],
      ),
    );
    if (confirmed != true || !_owns(target)) return;
    setState(() {
      _mutating = true;
      _disbandError = null;
    });
    try {
      await target.roomDisband(_room.roomId, cancelId: const Uuid().v4());
      if (!_owns(target)) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        await RoomImageStore.remove(prefs, widget.connection.id, _room.roomId);
      } catch (_) {
        // Disband already committed on the gateway.
      }
      if (!mounted) return;
      _disbanded = true;
      Navigator.of(context).pop(
        RoomSettingsResult(
          room: _room,
          context: _savedContext,
          disbanded: true,
        ),
      );
    } on RoomRefusal catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _disbandError = e.message;
      });
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _disbandError = l10n.ng_bots_room_refused(e.reason.name);
      });
    } catch (e) {
      if (!_owns(target)) return;
      setState(() {
        _mutating = false;
        _disbandError = l10n.ng_bots_room_failed('$e');
      });
    }
  }

  RoomSettingsResult get _currentResult => RoomSettingsResult(
    room: _room,
    context: _savedContext,
    disbanded: _disbanded,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final caps = _caps;
    final canRename = caps?.supports('groups.rename') == true;
    final canContext = caps?.supports('groups.context') == true;
    final canMembers = caps?.supports('groups.members.update') == true;
    final canDisband = caps?.supports('groups.disband') == true;
    final anyServerSetting =
        canRename || canContext || canMembers || canDisband;

    final memberOptions = _memberOptions;
    final hasPeerMember = memberOptions.any((o) => o.locked);
    final nameDirty =
        _nameInput.text.trim().isNotEmpty &&
        _nameInput.text.trim() != _room.name;
    final contextValid =
        _routing != 'lead' ||
        _room.members.any((m) => m.memberId == _leadMemberId);
    final contextDirty =
        _purposeInput.text.trim() != _savedContext.purpose.trim() ||
        _notesInput.text.trim() != _savedContext.notes.trim() ||
        _routing != _savedContext.routing ||
        (_routing == 'lead' && _leadMemberId != _savedContext.leadMemberId);

    return PopScope<RoomSettingsResult>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_currentResult);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const BackButtonIcon(),
            onPressed: () => Navigator.of(context).pop(_currentResult),
          ),
          title: Text(l10n.ng_room_settings),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => unawaited(_load()),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _sectionCard(
                    c: c,
                    key: const Key('room-settings-image-section'),
                    title: l10n.ng_room_image_section,
                    child: RoomImageControls(
                      members: _room.members,
                      roster: _roster,
                      avatarOf: _avatarOf,
                      localPantheon: _localPantheon,
                      customImage: _customImage,
                      enabled: !_mutating,
                      onChoose: () => unawaited(_chooseImage()),
                      onReset: () => unawaited(_resetImage()),
                      error: _imageError,
                      medallionSize: 96,
                      semanticLabel: _room.name,
                    ),
                  ),
                  if (!anyServerSetting) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.ng_room_no_server_settings,
                      key: const Key('room-settings-no-server-caps'),
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  ],
                  if (canRename) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      c: c,
                      key: const Key('room-settings-name-section'),
                      title: l10n.ng_room_name_section,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('room-settings-name'),
                            controller: _nameInput,
                            enabled: !_mutating,
                            decoration: InputDecoration(
                              labelText: l10n.ng_bots_room_name,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          if (_nameError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _nameError!,
                              key: const Key('room-settings-name-error'),
                              style: NgType.bodySmall.copyWith(color: c.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FilledButton(
                              key: const Key('room-settings-name-save'),
                              onPressed: !_mutating && nameDirty
                                  ? () => unawaited(_saveName())
                                  : null,
                              child: Text(l10n.ng_room_name_save),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (canContext) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      c: c,
                      key: const Key('room-settings-context-section'),
                      title: l10n.ng_room_context_section,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RoomContextFields(
                            purposeController: _purposeInput,
                            notesController: _notesInput,
                            routing: _routing,
                            leadMemberId: _leadMemberId,
                            members: _room.members,
                            roster: _roster,
                            enabled: !_mutating,
                            onRoutingChanged: (next) {
                              setState(() {
                                _routing = next;
                                if (next == 'lead') {
                                  if (!_room.members.any(
                                    (m) => m.memberId == _leadMemberId,
                                  )) {
                                    _leadMemberId = _room.members.isNotEmpty
                                        ? _room.members.first.memberId
                                        : '';
                                  }
                                } else {
                                  _leadMemberId = '';
                                }
                              });
                            },
                            onLeadChanged: (id) =>
                                setState(() => _leadMemberId = id),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.ng_room_context_next_message,
                            key: const Key('room-settings-context-note'),
                            style: NgType.caption.copyWith(color: c.text2),
                          ),
                          if (_contextError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _contextError!,
                              key: const Key('room-settings-context-error'),
                              style: NgType.bodySmall.copyWith(color: c.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FilledButton(
                              key: const Key('room-settings-context-save'),
                              onPressed:
                                  !_mutating && contextValid && contextDirty
                                  ? () => unawaited(_saveContext())
                                  : null,
                              child: Text(l10n.ng_room_context_save),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (canMembers) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      c: c,
                      key: const Key('room-settings-members-section'),
                      title: l10n.ng_room_members_section,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RoomMemberPicker(
                            options: memberOptions,
                            selectedProfiles: _selectedProfiles,
                            enabled: !_mutating,
                            onToggle: (profile, selected) {
                              setState(() {
                                if (selected) {
                                  _selectedProfiles = {
                                    ..._selectedProfiles,
                                    profile,
                                  };
                                } else {
                                  _selectedProfiles = {
                                    for (final p in _selectedProfiles)
                                      if (p != profile) p,
                                  };
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.ng_h1mg_room_members_range_note,
                            key: const Key('room-settings-members-range'),
                            style: NgType.caption.copyWith(color: c.text2),
                          ),
                          if (_selectedProfiles.length >= roomMaxMembers) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.ng_h1mg_room_members_max_reached,
                              key: const Key('room-settings-members-max'),
                              style: NgType.caption.copyWith(color: c.warning),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            l10n.ng_room_members_idle_note,
                            style: NgType.caption.copyWith(color: c.text2),
                          ),
                          if (hasPeerMember) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.ng_room_members_peer_locked,
                              style: NgType.caption.copyWith(color: c.text2),
                            ),
                          ],
                          if (_selectedProfiles.isEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              l10n.ng_bots_select_member,
                              style: NgType.caption.copyWith(color: c.text2),
                            ),
                          ],
                          if (_membersError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _membersError!,
                              key: const Key('room-settings-members-error'),
                              style: NgType.bodySmall.copyWith(color: c.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FilledButton(
                              key: const Key('room-settings-members-save'),
                              onPressed:
                                  !_mutating &&
                                      _selectedProfiles.isNotEmpty &&
                                      _selectedProfiles.length <=
                                          roomMaxMembers &&
                                      _membersChanged
                                  ? () => unawaited(_saveMembers())
                                  : null,
                              child: Text(l10n.ng_room_members_save),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (canDisband) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      c: c,
                      key: const Key('room-settings-disband-section'),
                      title: l10n.ng_room_disband_section,
                      borderColor: c.danger.withValues(alpha: 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.ng_room_disband_hint,
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                          if (_disbandError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _disbandError!,
                              key: const Key('room-settings-disband-error'),
                              style: NgType.bodySmall.copyWith(color: c.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: OutlinedButton.icon(
                              key: const Key('room-settings-disband'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.danger,
                                side: BorderSide(color: c.danger),
                              ),
                              icon: const Icon(Icons.delete_forever_outlined),
                              label: Text(l10n.ng_room_disband),
                              onPressed: _mutating
                                  ? null
                                  : () => unawaited(_confirmAndDisband()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _sectionCard({
    required NgColors c,
    required Key key,
    required String title,
    required Widget child,
    Color? borderColor,
  }) => Container(
    key: key,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: c.surface,
      borderRadius: BorderRadius.circular(NgRadii.md),
      border: Border.all(color: borderColor ?? c.stroke),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          style: NgType.eyebrow.copyWith(color: c.text3),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}
