import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../nextgen/ui/markdown_prose.dart';
import '../../nextgen/ui/markdown_runs.dart';
import '../l10n/l10n.dart';
import '../render/rich_transcript.dart';
import '../services/remote_files_client.dart';
import '../utils/delivered_files.dart';
import '../utils/media_tags.dart';
import '../widgets/markdown_code_block.dart';
import '../widgets/markdown_link_handler.dart';
import '../widgets/media_artifact_card.dart';
import '../widgets/transcript_body.dart';

/// Authoritative, fenced media scope for one public room message.
///
/// Separate factories enforce least privilege:
/// - [memberFilesClient]: non-null ONLY for verified local roster members
///   (`!member.isPeer && actorConnectionId.isEmpty`), bound to that exact
///   member's profile (never default-profile borrow, last session borrow, or
///   profile synthesized from `display_name`).
/// - [kanbanFilesClient]: non-null ONLY for local-gateway room events
///   (`actorConnectionId.isEmpty && member?.isPeer != true`) on the room's
///   owning dashboard, used ONLY for same-origin trusted
///   `/api/plugins/kanban/attachments/{id}` URLs.
final class RoomMessageMediaContext {
  const RoomMessageMediaContext({
    required this.sourceIdentity,
    required this.dashboardBaseUrl,
    this.memberFilesClient,
    this.kanbanFilesClient,
    this.kanbanDefaultProfile,
    this.allowedKanbanProfiles = const {},
    this.ownerValidity,
    this.isOwnerCurrent,
    this.unavailableReason,
  });

  final Object sourceIdentity;
  final String dashboardBaseUrl;
  final RemoteFilesDataSource Function()? memberFilesClient;
  final RemoteFilesDataSource Function()? kanbanFilesClient;
  final String? kanbanDefaultProfile;
  final Set<String> allowedKanbanProfiles;
  final ValueListenable<bool>? ownerValidity;
  final bool Function()? isOwnerCurrent;
  final String? unavailableReason;
}

/// Public room message body. Keeps [text] verbatim while reusing normal chat's
/// safe prose, table, copyable code fence, and `MEDIA:` / same-origin Kanban
/// file card components. Never executes HTML/widgets, enables arbitrary board
/// directives, or opens foreign sessions from message links.
class RoomMessageBody extends StatefulWidget {
  const RoomMessageBody({
    super.key,
    required this.text,
    this.mediaContext,
    this.isAgentMention,
    this.onAgentMention,
  });

  final String text;
  final RoomMessageMediaContext? mediaContext;

  /// Known agent handles in this room. Only those `@` tags are accented.
  final bool Function(String handle)? isAgentMention;

  /// Opens the agent card for a highlighted tag.
  final void Function(String handle)? onAgentMention;

  @override
  State<RoomMessageBody> createState() => _RoomMessageBodyState();
}

class _RoomMessageBodyState extends State<RoomMessageBody> {
  final _inlineMemberPreviewKey = GlobalKey<InlineMediaPreviewOwner>();
  final _inlineKanbanPreviewKey = GlobalKey<InlineMediaPreviewOwner>();

  Object? _cacheKey;
  List<Widget> _blocks = const [];
  List<MediaTagRef> _memberInlineRefs = const [];
  List<MediaTagRef> _kanbanInlineRefs = const [];

  TrustedKanbanAttachmentRef? _parseKanban(String rawUrl) {
    final media = widget.mediaContext;
    if (media == null ||
        media.kanbanFilesClient == null ||
        media.dashboardBaseUrl.isEmpty) {
      return null;
    }
    return parseTrustedKanbanAttachmentUrl(
      rawUrl,
      dashboardBaseUrl: media.dashboardBaseUrl,
      allowedProfile: media.kanbanDefaultProfile,
      additionalAllowedProfiles: media.allowedKanbanProfiles,
    );
  }

  MediaTagRef _kanbanTagRef(
    BuildContext context,
    TrustedKanbanAttachmentRef kanban,
  ) => MediaTagRef(
    path: kanban.canonicalUrl,
    suggestedFilename:
        kanban.label ??
        context.sharedL10n.attachment_kanban_label(kanban.attachmentId),
  );

  void _handleLinkTap(BuildContext context, String? href) {
    if (href == null || href.isEmpty) return;
    final media = widget.mediaContext;
    final deliveredPath = deliveredFilePathFromHref(href);
    if (deliveredPath != null) {
      final clientFactory = media?.memberFilesClient;
      if (clientFactory != null && (media!.isOwnerCurrent?.call() ?? true)) {
        final ref = MediaTagRef(path: deliveredPath);
        unawaited(
          openMediaFilePreview(
            context: context,
            filesClient: clientFactory,
            ref: ref,
            sourceIdentity: media.sourceIdentity,
            owner: _inlineMemberPreviewKey.currentState,
          ),
        );
      }
      // Host file paths never fall through to an external browser.
      return;
    }
    final kanban = _parseKanban(href);
    if (kanban != null) {
      final clientFactory = media?.kanbanFilesClient;
      if (clientFactory != null && (media!.isOwnerCurrent?.call() ?? true)) {
        final ref = _kanbanTagRef(context, kanban);
        unawaited(
          openMediaFilePreview(
            context: context,
            filesClient: clientFactory,
            ref: ref,
            sourceIdentity: ('kanban', media.sourceIdentity),
            owner: _inlineKanbanPreviewKey.currentState,
          ),
        );
      }
      return;
    }
    unawaited(openMarkdownWebLink(context, href));
  }

  Widget _mediaCardFor(BuildContext context, MediaTagRef ref, Object slot) {
    final media = widget.mediaContext;
    final kanban = _parseKanban(ref.path);
    if (kanban != null && media?.kanbanFilesClient != null) {
      final resolvedRef = _kanbanTagRef(context, kanban);
      return MediaArtifactCard(
        key: ValueKey((
          'room-kanban-card',
          media!.sourceIdentity,
          kanban.dedupeKey,
          slot,
        )),
        ref: resolvedRef,
        filesClient: media.kanbanFilesClient!,
        sourceIdentity: ('kanban', media.sourceIdentity),
        ownerValidity: media.ownerValidity,
        isOwnerCurrent: media.isOwnerCurrent,
      );
    }
    final isHttpUrl = RegExp(
      r'^https?://',
      caseSensitive: false,
    ).hasMatch(ref.path);
    if (!isHttpUrl) {
      final memberClient = media?.memberFilesClient;
      if (memberClient != null) {
        return MediaArtifactCard(
          key: ValueKey((
            'room-media-card',
            media!.sourceIdentity,
            ref.path,
            slot,
          )),
          ref: ref,
          filesClient: memberClient,
          sourceIdentity: media.sourceIdentity,
          ownerValidity: media.ownerValidity,
          isOwnerCurrent: media.isOwnerCurrent,
        );
      }
      return UnavailableMediaCard(
        key: ValueKey(('room-unavailable-media', ref.path, slot)),
        ref: ref,
        reason: media?.unavailableReason,
      );
    }
    // Foreign HTTPS URL inside an explicit MEDIA: directive: only fetchable
    // on explicit user tap via the unauthenticated URL client; never sends
    // dashboard auth/cookies/certs. Fail closed if no client context exists.
    final fallbackClient = media?.memberFilesClient ?? media?.kanbanFilesClient;
    if (fallbackClient != null &&
        ref.path.toLowerCase().startsWith('https://')) {
      return MediaArtifactCard(
        key: ValueKey(('room-url-card', media!.sourceIdentity, ref.path, slot)),
        ref: ref,
        filesClient: fallbackClient,
        sourceIdentity: media.sourceIdentity,
        ownerValidity: media.ownerValidity,
        isOwnerCurrent: media.isOwnerCurrent,
      );
    }
    return UnavailableMediaCard(
      key: ValueKey(('room-unavailable-media', ref.path, slot)),
      ref: ref,
      reason: media?.unavailableReason,
    );
  }

  void _rebuildBlocks(BuildContext context) {
    final media = widget.mediaContext;
    final blocks = <Widget>[];
    final cardPaths = <String>{};
    final kanbanKeys = <String>{};
    final seen = <String, int>{};
    final memberInlineRefs = <MediaTagRef>[];
    final kanbanInlineRefs = <MediaTagRef>[];

    Widget proseWidget(String proseText) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final chunk in ngMarkdownChunks(proseText))
          transcriptBody(
            Builder(
              builder: (ctx) => NgMarkdownProse(
                text: chunk,
                onTapLink: (href) => _handleLinkTap(ctx, href),
                isAgentMention: widget.isAgentMention,
                onAgentMention: widget.onAgentMention,
              ),
            ),
          ),
      ],
    );

    for (final (text, code) in ngSplitCodeFences(widget.text)) {
      if (code) {
        blocks.add(
          Builder(
            builder: (context) {
              final fence = ngCodeFenceParts(text);
              return MarkdownCodeBlock(
                code: fence.code,
                language: fence.language,
                selectable: false,
                showCopyLabel: true,
              );
            },
          ),
        );
        continue;
      }

      final segments = splitMediaTags(text, isFinal: true);
      if (!segments.any((s) => s.isMedia)) {
        final inlineText = inlineMediaTagsAsLinks(text, isFinal: true);
        blocks.addAll(
          richProseWidgets(
            text: inlineText,
            // Only normal prose/tables: no HTML/board/widget directive reader.
            tablesOnly: true,
            markdown: proseWidget,
          ),
        );
      } else {
        for (final segment in segments) {
          final tag = segment.media;
          if (tag != null) {
            cardPaths.add(tag.path);
            final kanban = _parseKanban(tag.path);
            if (kanban != null) kanbanKeys.add(kanban.dedupeKey);
            final count = seen.update(
              tag.path,
              (v) => v + 1,
              ifAbsent: () => 0,
            );
            blocks.add(_mediaCardFor(context, tag, count));
          } else if (segment.text.trim().isNotEmpty) {
            final inlineText = inlineMediaTagsAsLinks(
              segment.text,
              isFinal: true,
            );
            blocks.addAll(
              richProseWidgets(
                text: inlineText,
                tablesOnly: true,
                markdown: proseWidget,
              ),
            );
          }
        }
      }
    }

    for (final ref in extractMediaTagRefs(widget.text, isFinal: true)) {
      memberInlineRefs.add(ref);
    }

    // Markdown links to delivered host files outside code/blockquotes, once each.
    for (final ref in extractMarkdownFileRefs(widget.text, isFinal: true)) {
      memberInlineRefs.add(ref);
      if (cardPaths.add(ref.path)) {
        blocks.add(_mediaCardFor(context, ref, 'link'));
      }
    }

    // Same-origin trusted Kanban attachment URLs outside code/blockquotes.
    if (media != null &&
        media.kanbanFilesClient != null &&
        media.dashboardBaseUrl.isNotEmpty) {
      final kanbanUrls = extractTrustedKanbanAttachmentUrls(
        widget.text,
        dashboardBaseUrl: media.dashboardBaseUrl,
        allowedProfile: media.kanbanDefaultProfile,
        additionalAllowedProfiles: media.allowedKanbanProfiles,
      );
      for (final kanban in kanbanUrls) {
        final tagRef = _kanbanTagRef(context, kanban);
        kanbanInlineRefs.add(tagRef);
        if (kanbanKeys.add(kanban.dedupeKey)) {
          blocks.add(
            MediaArtifactCard(
              key: ValueKey((
                'room-kanban-card',
                media.sourceIdentity,
                kanban.dedupeKey,
              )),
              ref: tagRef,
              filesClient: media.kanbanFilesClient!,
              sourceIdentity: ('kanban', media.sourceIdentity),
              ownerValidity: media.ownerValidity,
              isOwnerCurrent: media.isOwnerCurrent,
            ),
          );
        }
      }
    }

    _blocks = blocks;
    _memberInlineRefs = memberInlineRefs;
    _kanbanInlineRefs = kanbanInlineRefs;
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.mediaContext;
    final nextKey = (
      widget.text,
      media?.sourceIdentity,
      media?.dashboardBaseUrl,
      media?.kanbanDefaultProfile,
      media?.memberFilesClient != null,
      media?.kanbanFilesClient != null,
      media?.unavailableReason,
      Localizations.maybeLocaleOf(context),
    );
    // Child widgets consume theme/reading preferences themselves. Cache the
    // parsed structure so status polls do not reparse long replies.
    if (_cacheKey != nextKey) {
      _cacheKey = nextKey;
      _rebuildBlocks(context);
    }

    final inner = SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _blocks,
      ),
    );

    if (media != null) {
      return InlineMediaPreviewScope(
        key: _inlineMemberPreviewKey,
        filesClient: media.memberFilesClient,
        sourceIdentity: media.sourceIdentity,
        references: _memberInlineRefs,
        builder: (_) => InlineMediaPreviewScope(
          key: _inlineKanbanPreviewKey,
          filesClient: media.kanbanFilesClient,
          sourceIdentity: ('kanban', media.sourceIdentity),
          references: _kanbanInlineRefs,
          builder: (_) => inner,
        ),
      );
    }

    return inner;
  }
}
