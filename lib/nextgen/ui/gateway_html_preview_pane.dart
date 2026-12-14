import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/preview/gateway_html_preview_controller.dart';
import '../../core/widgets/document_file_preview.dart';
import '../theme/nextgen_theme.dart';
import 'agent_browser_pane.dart' show AgentBrowserLayout;

/// Maps [GatewayHtmlPreviewError] to an existing localized user-facing message.
String gatewayHtmlPreviewErrorText(
  AppLocalizations l,
  GatewayHtmlPreviewError error,
) => switch (error) {
  GatewayHtmlPreviewError.unauthorized => l.attachment_unauthorized,
  GatewayHtmlPreviewError.notFound => l.attachment_not_found,
  GatewayHtmlPreviewError.tooLarge => l.render_artifact_too_long,
  GatewayHtmlPreviewError.unreadable => l.release_preview_page_unreadable,
  GatewayHtmlPreviewError.downloadFailed => l.attachment_download_failed,
};

/// Hosts the chat alongside (wide >= 850 px) or underneath (narrow < 850 px)
/// the sandboxed [GatewayHtmlPreviewPane].
///
/// Separate from [AgentBrowserLayout]: displays a bounded, credential-free
/// gateway HTML document via [DocumentFilePreview] / [SandboxHtmlDocumentView]
/// rather than a live interactive WebView.
class GatewayHtmlPreviewLayout extends StatelessWidget {
  const GatewayHtmlPreviewLayout({
    super.key,
    required this.controller,
    required this.chat,
  });

  final GatewayHtmlPreviewController controller;
  final Widget chat;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isOpen) return chat;
        final c = NgColors.of(context);
        return LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= AgentBrowserLayout.wideBreakpoint;
            final paneWidth = wide
                ? (box.maxWidth * 0.44).clamp(360.0, 650.0)
                : box.maxWidth;
            final showPane = wide || controller.sheetExpanded;
            return Stack(
              children: [
                Positioned.fill(
                  right: wide ? paneWidth : 0,
                  child: ExcludeFocus(
                    excluding: !wide && showPane,
                    child: chat,
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: paneWidth,
                  child: Offstage(
                    offstage: !showPane,
                    child: Material(
                      color: c.background,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: wide
                              ? Border(left: BorderSide(color: c.stroke))
                              : null,
                        ),
                        child: GatewayHtmlPreviewPane(
                          controller: controller,
                          isSheet: !wide,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Sandboxed local gateway HTML preview pane (side pane on wide windows,
/// collapsible full-height sheet on narrow screens).
class GatewayHtmlPreviewPane extends StatelessWidget {
  const GatewayHtmlPreviewPane({
    super.key,
    required this.controller,
    required this.isSheet,
  });

  final GatewayHtmlPreviewController controller;
  final bool isSheet;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = context.sharedL10n;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final heading = controller.label.isNotEmpty
            ? controller.label
            : (controller.filename.isNotEmpty
                  ? controller.filename
                  : l.preview_label);
        return SafeArea(
          child: Column(
            key: const ValueKey('gateway-html-preview-pane'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.stroke)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 18,
                      color: c.accentText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            heading,
                            key: const ValueKey('gateway-html-preview-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.label.copyWith(color: c.text),
                          ),
                          if (controller.path.isNotEmpty)
                            Text(
                              controller.path,
                              key: const ValueKey('gateway-html-preview-path'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.caption.copyWith(
                                fontFamily: NgType.mono,
                                color: c.text2,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('gateway-html-preview-reload'),
                      tooltip: l.release_preview_reload,
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: controller.loading ? c.text3 : c.text,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: controller.loading
                          ? null
                          : () => unawaited(controller.reload()),
                    ),
                    if (isSheet)
                      IconButton(
                        key: const ValueKey('gateway-html-preview-collapse'),
                        tooltip: l.release_preview_hide,
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: c.text,
                        ),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => controller.setSheetExpanded(false),
                      ),
                    IconButton(
                      key: const ValueKey('gateway-html-preview-close'),
                      tooltip: l.attachment_close,
                      icon: Icon(Icons.close_rounded, size: 18, color: c.text),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: controller.close,
                    ),
                  ],
                ),
              ),
              if (controller.loading)
                LinearProgressIndicator(
                  minHeight: 2,
                  color: c.accent,
                  backgroundColor: c.stroke,
                ),
              Expanded(child: _buildBody(context, c, l)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, NgColors c, AppLocalizations l) {
    if (controller.loading) {
      return Center(
        key: const ValueKey('gateway-html-preview-loading'),
        child: Semantics(
          label: l.attachment_loading,
          child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
        ),
      );
    }
    if (controller.error case final error?) {
      return Center(
        key: const ValueKey('gateway-html-preview-error'),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, size: 32, color: c.warning),
              const SizedBox(height: 12),
              Text(
                gatewayHtmlPreviewErrorText(l, error),
                textAlign: TextAlign.center,
                style: NgType.body.copyWith(color: c.text),
              ),
              if (controller.path.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  controller.path,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(
                    fontFamily: NgType.mono,
                    color: c.text2,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const ValueKey('gateway-html-preview-retry'),
                onPressed: () => unawaited(controller.reload()),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(l.attachment_retry),
              ),
            ],
          ),
        ),
      );
    }
    if (controller.htmlText case final htmlText?) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: DocumentFilePreview(
          key: ValueKey('${controller.path}#${controller.contentRevision}'),
          filename: controller.filename,
          text: htmlText,
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Compact pill shown above the composer on narrow screens while a local
/// gateway HTML preview is open (especially when collapsed to the sheet).
class GatewayHtmlPreviewChip extends StatelessWidget {
  const GatewayHtmlPreviewChip({super.key, required this.controller});

  final GatewayHtmlPreviewController controller;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = context.sharedL10n;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isOpen) return const SizedBox.shrink();
        final title = controller.label.isNotEmpty
            ? controller.label
            : (controller.filename.isNotEmpty
                  ? controller.filename
                  : l.preview_label);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Semantics(
            button: true,
            label: '${l.preview_label}: $title',
            child: Material(
              key: const ValueKey('gateway-html-preview-chip'),
              color: c.surface2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NgRadii.full),
                side: BorderSide(color: c.stroke),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(NgRadii.full),
                onTap: () => controller.setSheetExpanded(true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: 14,
                        color: c.accentText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.label.copyWith(color: c.text),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l.preview_label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.open_in_full_rounded,
                        size: 14,
                        color: c.text2,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
