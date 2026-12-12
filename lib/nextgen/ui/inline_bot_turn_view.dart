part of 'chat_view.dart';

/// Dedicated bot controllers retain the transcript/request implementations of
/// this view, but never borrow the selected model's file or session authority.
extension _InlineBotTranscript on _NgChatViewState {
  Widget _inlineBotRow(NgColors c, NgInlineBotItem turn) {
    final child = turn.chat;
    final snapshot = turn.sharedJob?.snapshot;
    bool ownsTurn() =>
        child != null &&
        !child.isDisposed &&
        child.sendOwner?.call() != false &&
        chat.draftOwnerCurrent &&
        chat.transcriptItems.contains(turn);
    final verbose = verboseModeEnabled.value;
    return Padding(
      key: ValueKey('inline-bot-turn:${turn.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              buildBotFace(
                turn.bot,
                32,
                picture: turn.picture,
                localPantheon: readLocalPantheonLooks(
                  NgScope.of(context).prefs,
                  chat.gateway.connection.id,
                ),
                activityOverride: turn.activity,
                faceKey: ValueKey('inline-bot-face:${turn.id}'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(botDesktopDisplayName(turn.bot), style: NgType.body),
                    Text(
                      [
                        turn.sharedMode
                            ? ngL.ng_shared_sync
                            : ngL.ng_shared_legacy,
                        child?.model ?? turn.bot.model,
                      ].where((part) => part.isNotEmpty).join(' · '),
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                ),
              ),
              if (turn.sharedMode &&
                  turn.sharedJob != null &&
                  const {
                    'staged',
                    'waiting_source',
                    'prepared',
                    'creating',
                    'ready',
                  }.contains(turn.phase))
                IconButton(
                  tooltip: ngL.ng_cancel,
                  icon: const Icon(Icons.cancel_outlined),
                  onPressed: chat.draftOwnerCurrent
                      ? () => unawaited(chat.holdSharedBotTurn(turn))
                      : null,
                ),
              AgentActivityLabel(activity: turn.activity),
              if (child?.running == true)
                IconButton(
                  tooltip: ngL.ng_stop,
                  icon: const Icon(Icons.stop_circle_outlined),
                  onPressed: () {
                    if (ownsTurn()) unawaited(child!.stop());
                  },
                ),
            ],
          ),
          if (turn.sharedMode) ...[
            const SizedBox(height: 6),
            if (snapshot != null || turn.failure == null)
              Text(
                snapshot != null
                    ? ngL.ng_shared_receipt(
                        snapshot.includedRows,
                        snapshot.estimatedTokens,
                        turn.sharedJob!.attachments.length,
                      )
                    : turn.phase == 'held_user'
                    ? ngL.task_status_cancelled
                    : ngL.ng_shared_pending,
                style: NgType.caption.copyWith(color: c.text3),
              ),
            if (turn.sharedJob?.snapshot?.truncated == true)
              Text(
                ngL.ng_shared_truncated,
                style: NgType.caption.copyWith(color: c.warning),
              ),
            if ((turn.sharedJob?.snapshot?.publicMessagesOmitted ?? 0) > 0)
              Text(
                ngL.ng_shared_omitted(
                  turn.sharedJob!.snapshot!.publicMessagesOmitted,
                ),
                style: NgType.caption.copyWith(color: c.warning),
              ),
            Wrap(
              spacing: 6,
              children: [
                for (final attachment in turn.sharedJob?.attachments ?? [])
                  ActionChip(
                    label: Text(
                      attachment.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    avatar: const Icon(Icons.attachment, size: 16),
                    onPressed: ownsTurn()
                        ? () => showNgSharedAttachment(
                            context,
                            chat,
                            turn,
                            attachment,
                          )
                        : null,
                  ),
              ],
            ),
          ],
          if (turn.failure != null || child?.error != null)
            Text(
              turn.failure ?? child!.error!,
              style: NgType.caption.copyWith(color: c.danger),
            ),
          if (verbose && child?.status != null)
            Text(
              child!.status!,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          if (child != null) ...[
            for (final item in child.items)
              if (item is NgAssistantItem)
                _AssistantBlock(
                  key: ValueKey('${turn.key}:${item.key}'),
                  item: item,
                  last: identical(item, child.items.lastOrNull),
                  verbose: verbose,
                  showThinking:
                      _reasoningExpansions['${turn.key}:${item.key}'] ??
                      verbose,
                  onToggleThinking: (next) => _pinExpansion(
                    _reasoningExpansions,
                    '${turn.key}:${item.key}',
                    next,
                  ),
                  showTools:
                      _toolsGroupExpansions['${turn.key}:${item.key}'] ??
                      verbose,
                  onToggleTools: (next) => _pinExpansion(
                    _toolsGroupExpansions,
                    '${turn.key}:${item.key}',
                    next,
                  ),
                  isToolOpen: (toolId) =>
                      _toolRowExpansions['${turn.key}:${item.key}:$toolId'] ??
                      verbose,
                  onToggleTool: (toolId, next) => _pinExpansion(
                    _toolRowExpansions,
                    '${turn.key}:${item.key}:$toolId',
                    next,
                  ),
                  files: () {
                    if (!ownsTurn()) {
                      throw StateError(ngL.check_the_connection_and_try_again);
                    }
                    return child.gateway.createFilesClient(
                      sessionId: child.storedId,
                      maxDownloadBytes: maxAttachmentDownloadBytes,
                    );
                  },
                  filesIdentity: (child.gateway, child.storedId),
                  readAloud: _readAloud,
                  onShowAllAssistant:
                      item.truncated && child.fullMessageSupported
                      ? () => unawaited(child.fetchFullAssistantMessage(item))
                      : null,
                  onShowAllTool: child.fullMessageSupported
                      ? (tool) => unawaited(child.fetchFullToolOutput(tool))
                      : null,
                )
              else if (item is NgNoticeItem)
                Text(
                  item.text,
                  style: NgType.caption.copyWith(
                    color: item.error ? c.danger : c.text3,
                  ),
                ),
            if (child.request?.setupBeat case final card?)
              SetupBeatCard(
                key: ValueKey('${turn.key}:${card.requestId}'),
                request: card,
                onAnswer: (result) async =>
                    child.sendSetupBeat(card.requestId, result),
              ),
            if (child.request != null &&
                child.request!.kind != NgRequestKind.setupBeat)
              _InputPanel(
                key: ValueKey('inline-bot-input:${turn.id}'),
                chat: child,
                request: child.request!,
                available: MediaQuery.sizeOf(context).height,
                clarifyImagePicker: widget.clarifyImagePicker,
              ),
          ],
        ],
      ),
    );
  }
}
