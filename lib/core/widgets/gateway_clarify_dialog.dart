import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/attachment_draft.dart';
import '../models/gateway_clarify.dart';
import '../services/attachment_draft_service.dart';
import '../services/image_picker_recovery_guard.dart';
import 'draft_thumbnail_provider.dart';

import 'package:hermes_android/core/l10n/l10n.dart';

typedef ClarifyResponder = Future<void> Function(String answer);

/// Whether the card may still close the route it was opened in.
///
/// A gateway `request.cancel` closes the card itself while an answer is in
/// flight, and the screen that opened the card may have opened the next
/// question's card by the time [ClarifyResponder] completes. Popping then
/// closes whatever route is on top instead — the chat screen, or the next
/// question — so the card asks before it pops.
typedef ClarifyRouteOwner = bool Function();

class GatewayClarifyDialog extends StatefulWidget {
  final GatewayClarifyRequest request;
  final ClarifyResponder onRespond;

  /// Uploads into the session that owns this question, never a new turn.
  /// Omit for consumers without the Desktop Gateway attachment transport.
  final AttachmentUploadCallback? onUploadImage;
  final AttachmentDraftService? attachmentDraftService;
  final String? imagePickerOwner;

  @visibleForTesting
  final Future<List<XFile>> Function({required bool camera})? pickImages;

  /// Defaults to owning the route: a card mounted as a route of its own
  /// (tests, a single-question prompt) closes itself.
  final ClarifyRouteOwner? canCloseRoute;

  const GatewayClarifyDialog({
    required this.request,
    required this.onRespond,
    this.onUploadImage,
    this.attachmentDraftService,
    this.imagePickerOwner,
    this.pickImages,
    this.canCloseRoute,
    super.key,
  });

  @override
  State<GatewayClarifyDialog> createState() => _GatewayClarifyDialogState();
}

class _GatewayClarifyDialogState extends State<GatewayClarifyDialog> {
  final TextEditingController _otherController = TextEditingController();
  final Set<int> _selectedIndices = {};
  final List<AttachmentDraft> _images = [];
  final ImagePicker _imagePicker = ImagePicker();
  late final AttachmentDraftService _draftService =
      widget.attachmentDraftService ?? AttachmentDraftService();
  Future<void> _pendingWork = Future.value();
  int? _selectedIndex;
  bool _preparing = false;
  bool _submitting = false;
  String? _error;

  bool get _busy => _preparing || _submitting;
  bool get _ownsRequest => mounted && (widget.canCloseRoute?.call() ?? true);

  @override
  void didUpdateWidget(covariant GatewayClarifyDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ownerChanged =
        oldWidget.request.identityKey != widget.request.identityKey ||
        oldWidget.imagePickerOwner != widget.imagePickerOwner;
    if (ownerChanged) {
      final stale = List<AttachmentDraft>.of(_images);
      _images.clear();
      _selectedIndices.clear();
      _selectedIndex = null;
      _otherController.clear();
      _error = null;
      _preparing = false;
      _submitting = false;
      if (stale.isNotEmpty) {
        unawaited(_cleanUpImages(stale));
      }
    }
  }

  @override
  void dispose() {
    _otherController.dispose();
    // Let an accepted file read/upload finish before deleting its cache. A
    // picker returning after cancellation cleans its newly prepared file too.
    final stale = List<AttachmentDraft>.of(_images);
    if (stale.isNotEmpty) {
      unawaited(_cleanUpImages(stale));
    }
    super.dispose();
  }

  Future<void> _cleanUpImages(List<AttachmentDraft> stale) {
    return cleanupDraftThumbnails(
      service: _draftService,
      drafts: stale,
      cacheWidth: legacyClarifyThumbnailCacheExtent,
      cacheHeight: legacyClarifyThumbnailCacheExtent,
      pendingWork: _pendingWork,
    );
  }

  void _pickImages({bool camera = false}) {
    if (_busy || !_ownsRequest || widget.onUploadImage == null) return;
    setState(() {
      _preparing = true;
      _error = null;
    });
    _pendingWork = _prepareImages(
      camera: camera,
      targetIdentity: widget.request.identityKey,
    );
  }

  Future<void> _prepareImages({
    required bool camera,
    required String targetIdentity,
  }) async {
    bool stillCurrent() =>
        _ownsRequest && widget.request.identityKey == targetIdentity;

    try {
      final images = await ImagePickerRecoveryGuard.pickForClarification(
        owner: widget.imagePickerOwner ?? targetIdentity,
        pick: () async {
          if (!stillCurrent()) return <XFile>[];
          final customPicker = widget.pickImages;
          if (customPicker != null) {
            return customPicker(camera: camera);
          }
          if (camera) {
            final image = await _imagePicker.pickImage(
              source: ImageSource.camera,
              imageQuality: 75,
              maxWidth: 1600,
              maxHeight: 1600,
            );
            return image == null ? <XFile>[] : [image];
          }
          return _imagePicker.pickMultiImage(
            imageQuality: 75,
            maxWidth: 1600,
            maxHeight: 1600,
          );
        },
      );
      for (final image in images) {
        if (!stillCurrent()) return;
        final draft = await _draftService.prepareImage(
          sourcePath: image.path,
          displayName: image.name,
          existingDrafts: _images,
          mode: AttachmentDraftMode.remoteGateway,
        );
        if (!stillCurrent()) {
          await _draftService.removeCachedFile(draft);
          return;
        }
        setState(() => _images.add(draft));
      }
    } on AttachmentDraftException catch (error) {
      if (stillCurrent()) {
        setState(() => _error = error.message);
      }
    } on StateError {
      if (stillCurrent()) {
        setState(() => _error = context.l10n.ng_gap_clarify_picker_busy);
      }
    } catch (_) {
      if (stillCurrent()) {
        setState(() {
          _error = context.l10n.unable_to_prepare_this_image_try_another_one;
        });
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  void _removeImage(AttachmentDraft draft) {
    if (_busy || !_ownsRequest) return;
    setState(() {
      _images.remove(draft);
      _error = null;
    });
    unawaited(
      cleanupDraftThumbnails(
        service: _draftService,
        drafts: [draft],
        cacheWidth: legacyClarifyThumbnailCacheExtent,
        cacheHeight: legacyClarifyThumbnailCacheExtent,
      ),
    );
  }

  String get _answer {
    final custom = _otherController.text.trim();
    if (!widget.request.multiSelect) {
      if (custom.isNotEmpty) return custom;
      final selectedIndex = _selectedIndex;
      return selectedIndex == null ? '' : widget.request.choices[selectedIndex];
    }

    final ordered = _selectedIndices.toList()..sort();
    final parts = [
      for (final index in ordered) widget.request.choices[index],
      if (custom.isNotEmpty) custom,
    ];
    return parts.join(', ');
  }

  void _selectChoice(int index) {
    if (_busy) return;
    setState(() {
      _error = null;
      if (widget.request.multiSelect) {
        if (!_selectedIndices.add(index)) {
          _selectedIndices.remove(index);
        }
      } else {
        _selectedIndex = index;
        _otherController.clear();
      }
    });
  }

  void _respond(String answer, {bool skip = false}) {
    if (_busy || !_ownsRequest) return;
    if (!skip && _images.isNotEmpty && widget.onUploadImage == null) {
      setState(() {
        _error = context.l10n.ng_gap_clarify_images_unsupported;
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    _pendingWork = _sendAnswer(
      answer,
      skip: skip,
      targetIdentity: widget.request.identityKey,
    );
  }

  Future<void> _sendAnswer(
    String answer, {
    required bool skip,
    required String targetIdentity,
  }) async {
    bool stillCurrent() =>
        _ownsRequest && widget.request.identityKey == targetIdentity;

    try {
      if (!skip && _images.isNotEmpty) {
        final upload = widget.onUploadImage;
        if (upload == null) {
          throw StateError('Image attachments are unavailable');
        }
        final snapshot = List<AttachmentDraft>.of(_images);
        try {
          await AttachmentDraftSendCoordinator(_draftService).uploadThenSubmit(
            drafts: snapshot,
            retainUploadedFiles: true,
            upload: ({required draft, required dataUrl}) {
              if (!stillCurrent()) {
                throw StateError('Question is no longer open');
              }
              return upload(draft: draft, dataUrl: dataUrl);
            },
            onChanged: (_) {
              if (stillCurrent()) setState(() {});
            },
            submitPrompt: (refs) async {
              if (!stillCurrent()) return;
              await widget.onRespond(
                [if (answer.isNotEmpty) answer, ...refs].join('\n\n'),
              );
            },
          );
        } finally {
          final uploaded = [
            for (final draft in snapshot)
              if (draft.status == AttachmentDraftStatus.attached) draft,
          ];
          if (uploaded.isNotEmpty) {
            await cleanupDraftThumbnails(
              service: _draftService,
              drafts: uploaded,
              cacheWidth: legacyClarifyThumbnailCacheExtent,
              cacheHeight: legacyClarifyThumbnailCacheExtent,
            );
          }
        }
      } else if (stillCurrent()) {
        await widget.onRespond(answer);
      }
      // The answer may have been sent while the gateway cancelled the request:
      // the cancellation closes this card's route, and the screen may already
      // have opened the next question's card. Popping then would close a route
      // this card no longer owns.
      if (stillCurrent() && mounted) {
        final route = ModalRoute.of(context);
        final navigator = Navigator.of(context);
        if (route == null || route.isCurrent) {
          navigator.pop(true);
        } else {
          // An approval can open above clarify while clarify.lock is pending.
          // A normal pop would close that approval, not this answered card.
          navigator.removeRoute(route, true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error =
            context.l10n.hermes_could_not_accept_the_answer_please_try_again;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final request = widget.request;
    final answer = _answer;

    return PopScope(
      // Back/barrier dismissal means Skip. Do not race that empty answer
      // against an accepted upload/answer; server cancellation still removes
      // this exact route through the owning screen.
      canPop: !_submitting,
      child: AlertDialog(
        icon: const Icon(Icons.help_outline_rounded),
        title: Text(context.l10n.hermes_needs_your_input),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(
                  request.question,
                  key: const Key('clarify-question'),
                  style: theme.textTheme.titleMedium,
                ),
                if (request.hasChoices) ...[
                  const SizedBox(height: 12),
                  Text(
                    request.multiSelect
                        ? context.l10n.select_one_or_more_options_then_continue
                        : context
                              .l10n
                              .select_one_option_or_enter_another_answer,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  for (var index = 0; index < request.choices.length; index++)
                    Semantics(
                      selected: request.multiSelect
                          ? _selectedIndices.contains(index)
                          : _selectedIndex == index,
                      button: true,
                      child: ListTile(
                        key: Key('clarify-choice-$index'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          request.multiSelect
                              ? (_selectedIndices.contains(index)
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded)
                              : (_selectedIndex == index
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded),
                        ),
                        title: Text(request.choices[index]),
                        enabled: !_busy,
                        onTap: () => _selectChoice(index),
                      ),
                    ),
                ],
                SizedBox(height: request.hasChoices ? 8 : 16),
                TextField(
                  key: const Key('clarify-other-field'),
                  controller: _otherController,
                  autofocus: !request.hasChoices,
                  enabled: !_busy,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: request.hasChoices
                        ? context.l10n.other_answer
                        : context.l10n.your_answer,
                  ),
                  onChanged: (value) {
                    setState(() {
                      _error = null;
                      if (!request.multiSelect && value.trim().isNotEmpty) {
                        _selectedIndex = null;
                      }
                    });
                  },
                  onSubmitted: (_) {
                    final currentAnswer = _answer;
                    if (currentAnswer.isNotEmpty || _images.isNotEmpty) {
                      _respond(currentAnswer);
                    }
                  },
                ),
                if (widget.onUploadImage != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        key: const Key('clarify-choose-images'),
                        onPressed:
                            _busy || _images.length >= maxRemoteAttachmentDrafts
                            ? null
                            : _pickImages,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(context.l10n.choose_images),
                      ),
                      TextButton.icon(
                        key: const Key('clarify-take-photo'),
                        onPressed:
                            _busy || _images.length >= maxRemoteAttachmentDrafts
                            ? null
                            : () => _pickImages(camera: true),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(context.l10n.take_photo),
                      ),
                    ],
                  ),
                  if (_preparing) const LinearProgressIndicator(),
                  for (final image in _images)
                    Row(
                      key: ValueKey('clarify-image-${image.id}'),
                      children: [
                        if (image.status == AttachmentDraftStatus.ready ||
                            image.status == AttachmentDraftStatus.failed)
                          Image(
                            image: draftThumbnailImageProvider(
                              image.cachedPath,
                              cacheWidth: legacyClarifyThumbnailCacheExtent,
                              cacheHeight: legacyClarifyThumbnailCacheExtent,
                            ),
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.image_outlined),
                          )
                        else if (image.status ==
                            AttachmentDraftStatus.uploading)
                          const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(Icons.check_circle_outline),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            image.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          key: ValueKey('clarify-remove-${image.id}'),
                          tooltip: context.l10n.remove_attachment,
                          onPressed: _busy ? null : () => _removeImage(image),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    key: const Key('clarify-error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const Key('clarify-skip'),
            onPressed: _busy ? null : () => _respond('', skip: true),
            child: Text(context.l10n.skip),
          ),
          FilledButton(
            key: const Key('clarify-continue'),
            onPressed: _busy || (answer.isEmpty && _images.isEmpty)
                ? null
                : () => _respond(_answer),
            child: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.l10n.continue_label),
          ),
        ],
      ),
    );
  }
}
