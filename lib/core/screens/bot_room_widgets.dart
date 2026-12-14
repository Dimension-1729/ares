import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';

/// Picked attachment ready for `groups.attachment.upload`.
typedef PickedRoomAttachment = ({String name, String mime, Uint8List bytes});

/// Classifies a MIME type into Hermes's closed `groups.attachment.upload`
/// `kind` set (`session_rules/hosted_attachments.py:38`).
String roomAttachmentKindForMime(String mime) {
  final lower = mime.trim().toLowerCase();
  if (lower.startsWith('image/')) return 'image';
  if (lower == 'application/pdf') return 'pdf';
  return 'file';
}

/// Sniffs common media/document MIME types from magic bytes and filename
/// extension (mirroring `gateway/hosted_room_attachments.py::_sniff_known_mime`).
String sniffRoomAttachmentMime(String name, Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2D) {
    return 'application/pdf';
  }
  final dot = name.lastIndexOf('.');
  final ext = dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  return switch (ext) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'bmp' => 'image/bmp',
    'pdf' => 'application/pdf',
    'txt' || 'log' => 'text/plain',
    'md' => 'text/markdown',
    'json' => 'application/json',
    'csv' => 'text/csv',
    'yaml' || 'yml' => 'text/yaml',
    _ => 'application/octet-stream',
  };
}

/// Default file picker using Ares's existing `file_picker` pipeline.
Future<PickedRoomAttachment?> pickRoomAttachmentFile() async {
  final picked = await FilePicker.pickFiles(withData: true);
  if (picked == null || picked.files.isEmpty) return null;
  final file = picked.files.single;
  Uint8List? bytes = file.bytes;
  if (bytes == null && file.path != null) {
    final diskFile = File(file.path!);
    final length = await diskFile.length();
    if (length > roomMaxAttachmentBytes) {
      throw const RoomAttachmentTooLargeException();
    }
    bytes = await diskFile.readAsBytes();
  }
  if (bytes == null) return null;
  if (bytes.length > roomMaxAttachmentBytes) {
    throw const RoomAttachmentTooLargeException();
  }
  final name = file.name.trim().isEmpty ? 'attachment' : file.name.trim();
  final mime = sniffRoomAttachmentMime(name, bytes);
  return (name: name, mime: mime, bytes: bytes);
}

final class RoomAttachmentTooLargeException implements Exception {
  const RoomAttachmentTooLargeException();
}

/// Renders one pending room-level action (`approval`, `retry`, `discard`) from
/// `RoomDriverStatus.pendingActions` using [NgColors] / [NgType] only.
class RoomPendingActionCard extends StatelessWidget {
  const RoomPendingActionCard({
    super.key,
    required this.action,
    required this.memberLabel,
    required this.busy,
    required this.canApprove,
    required this.canDeny,
    required this.canRetry,
    required this.canDiscard,
    required this.onApprove,
    required this.onDeny,
    required this.onRetry,
    required this.onDiscard,
    required this.onRefresh,
  });

  final RoomPendingAction action;
  final String memberLabel;
  final bool busy;
  final bool canApprove;
  final bool canDeny;
  final bool canRetry;
  final bool canDiscard;
  final VoidCallback onApprove;
  final VoidCallback onDeny;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final isApproval = action.kind == 'approval';
    final preview = action.approvalPreview;
    final choices = action.approval?.choices ?? const <String>[];

    final prompt = switch (action.kind) {
      'approval' => l.ng_h1mg_room_approval_prompt(memberLabel),
      'retry' => l.ng_h1mg_room_retry_prompt(memberLabel),
      'discard' => l.ng_h1mg_room_discard_prompt(memberLabel),
      _ => memberLabel,
    };

    return Container(
      key: Key('room-pending-${action.kind}-${action.taskId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isApproval ? c.warningSoft : c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.md),
        border: Border.all(
          color: isApproval ? c.warning.withValues(alpha: 0.45) : c.stroke,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(prompt, style: NgType.label.copyWith(color: c.text)),
          if (isApproval) ...[
            if (preview.description.isNotEmpty &&
                preview.description != preview.actualCommand) ...[
              const SizedBox(height: 6),
              Text(
                l.ng_h1mg_room_approval_action_label,
                style: NgType.caption.copyWith(color: c.text3),
              ),
              Text(
                preview.description,
                style: NgType.bodySmall.copyWith(color: c.text),
              ),
            ],
            if (preview.actualCommand.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                l.ng_h1mg_room_approval_command_label,
                style: NgType.caption.copyWith(color: c.text3),
              ),
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.well,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                  border: Border.all(color: c.stroke),
                ),
                child: SelectableText(
                  preview.actualCommand,
                  style: NgType.caption.copyWith(
                    fontFamily: NgType.mono,
                    color: c.text,
                  ),
                ),
              ),
            ],
            if (!preview.reviewable) ...[
              const SizedBox(height: 6),
              Text(
                l.ng_h1mg_room_approval_details_missing,
                key: Key('room-approval-incomplete-${action.taskId}'),
                style: NgType.caption.copyWith(color: c.text2),
              ),
            ],
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isApproval &&
                  canApprove &&
                  preview.reviewable &&
                  choices.contains('once'))
                FilledButton(
                  key: Key('room-approve-once-${action.taskId}'),
                  onPressed: busy ? null : onApprove,
                  child: Text(l.ng_h1mg_room_approval_allow_once),
                ),
              if (isApproval && canDeny && choices.contains('deny'))
                OutlinedButton(
                  key: Key('room-approve-deny-${action.taskId}'),
                  onPressed: busy ? null : onDeny,
                  child: Text(l.ng_h1mg_room_approval_deny),
                ),
              if (isApproval && !preview.reviewable)
                OutlinedButton(
                  key: Key('room-approval-refresh-${action.taskId}'),
                  onPressed: busy ? null : onRefresh,
                  child: Text(l.refresh),
                ),
              if (action.kind == 'retry' && canRetry)
                FilledButton(
                  key: Key('room-retry-${action.taskId}'),
                  onPressed: busy ? null : onRetry,
                  child: Text(l.ng_h1mg_room_retry_action),
                ),
              if (action.kind == 'discard' && canDiscard)
                OutlinedButton(
                  key: Key('room-discard-${action.taskId}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.danger,
                    side: BorderSide(color: c.danger),
                  ),
                  onPressed: busy ? null : onDiscard,
                  child: Text(l.ng_h1mg_room_discard_action),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Renders a `room.activity` (`status == 'bounded'`) pause notice with an
/// optional Continue action when [paused.actionable] and [canContinue].
class RoomPausedDiscussionCard extends StatelessWidget {
  const RoomPausedDiscussionCard({
    super.key,
    required this.seq,
    required this.paused,
    required this.canContinue,
    required this.busy,
    required this.onContinue,
    required this.onStop,
  });

  final int seq;
  final PausedRoomDiscussion paused;
  final bool canContinue;
  final bool busy;
  final VoidCallback onContinue;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    return Container(
      key: Key('room-paused-$seq'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            l.ng_h1mg_room_continue_paused(paused.count),
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          if (paused.actionable && canContinue)
            FilledButton.tonal(
              key: Key('room-continue-$seq'),
              onPressed: busy ? null : onContinue,
              child: Text(l.ng_h1mg_room_continue_action),
            ),
          if (paused.actionable)
            TextButton(
              key: Key('room-paused-stop-$seq'),
              onPressed: busy ? null : onStop,
              child: Text(l.ng_bots_stop_room),
            ),
        ],
      ),
    );
  }
}

/// Renders attachment chips in the room composer (removable) or room history
/// (downloadable when [canDownload] is true).
class RoomAttachmentStrip extends StatelessWidget {
  const RoomAttachmentStrip({
    super.key,
    required this.attachments,
    required this.busy,
    this.canDownload = false,
    this.onRemove,
    this.onDownload,
  });

  final List<RoomAttachment> attachments;
  final bool busy;
  final bool canDownload;
  final void Function(RoomAttachment attachment)? onRemove;
  final void Function(RoomAttachment attachment)? onDownload;

  IconData _iconFor(String kind) => switch (kind) {
    'image' => Icons.image_outlined,
    'pdf' => Icons.picture_as_pdf_outlined,
    _ => Icons.attach_file,
  };

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in attachments)
          Container(
            key: Key(
              onRemove != null
                  ? 'room-staged-attachment-${item.attachmentId}'
                  : 'room-log-attachment-${item.attachmentId}',
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(NgRadii.sm),
              border: Border.all(color: c.stroke),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_iconFor(item.kind), size: 16, color: c.text2),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    item.name,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(color: c.text),
                  ),
                ),
                if (onDownload != null && canDownload && item.eventId != null)
                  IconButton(
                    key: Key('room-download-attachment-${item.attachmentId}'),
                    tooltip: l.ng_h1mg_room_attachment_download(item.name),
                    icon: Icon(
                      Icons.download_outlined,
                      size: 16,
                      color: c.accentText,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: busy ? null : () => onDownload!(item),
                  ),
                if (onRemove != null)
                  IconButton(
                    key: Key('room-remove-attachment-${item.attachmentId}'),
                    tooltip: l.ng_h1mg_room_remove_attachment(item.name),
                    icon: Icon(Icons.close, size: 16, color: c.text2),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: busy ? null : () => onRemove!(item),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
