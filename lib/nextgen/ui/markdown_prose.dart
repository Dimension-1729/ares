import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import '../../core/render/latex_math.dart';
import '../../core/presentation/transcript_reading.dart';
import '../../core/widgets/agent_mention_syntax.dart';
import '../../core/widgets/markdown_link_handler.dart';
import '../theme/nextgen_theme.dart';

/// The same safe Markdown prose in regular and group chats. No files client,
/// arbitrary host reads, raw HTML, session intents or executable embed reader.
class NgMarkdownProse extends StatelessWidget {
  const NgMarkdownProse({
    super.key,
    required this.text,
    this.inlineSyntaxes = const [],
    this.onTapLink,
    this.isAgentMention,
    this.onAgentMention,
  });
  final String text;
  final List<md.InlineSyntax> inlineSyntaxes;
  final void Function(String? href)? onTapLink;

  /// Known roster handles. Only those `@` tags are accented and tappable.
  final bool Function(String handle)? isAgentMention;

  /// Opens the agent card for a tag [isAgentMention] accepted.
  final void Function(String handle)? onAgentMention;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    // Settings > Typeset maths: re-parse when it flips either way.
    valueListenable: latexMathTypesetting,
    builder: (context, typeset, _) => _body(context, typeset),
  );

  Widget _body(BuildContext context, bool typeset) {
    final c = NgColors.of(context);
    final theme = Theme.of(context);
    final mentions = isAgentMention;
    final listBulletStyle = NgType.body.copyWith(color: c.text);
    return MarkdownBody(
      // MarkdownBody re-parses only when its data changes: a new key makes
      // the switch take effect at once.
      key: ValueKey(typeset),
      data: text,
      blockSyntaxes: latexMarkdownBlockSyntaxes(),
      inlineSyntaxes: [
        ...inlineSyntaxes,
        if (mentions != null) AgentMentionSyntax(mentions),
        ...latexMarkdownInlineSyntaxes(),
      ],
      builders: {
        ...latexMarkdownBuilders(),
        if (mentions != null)
          'agentmention': AgentMentionBuilder(onAgentMention ?? (_) {}),
      },
      selectable: false,
      // Issue #595: the default list marker is its own one-character Text, so
      // under the transcript SelectionArea the bullet/number glyph joins the
      // selection region and leaks into copies ("•bullet one•bullet two").
      // Rendering markers with selection disabled keeps copied text clean.
      bulletBuilder: (params) => SelectionContainer.disabled(
        child: Text(
          params.style == BulletStyle.unorderedList
              ? '•'
              : '${params.index + 1}.',
          textAlign: params.style == BulletStyle.unorderedList
              ? TextAlign.center
              : TextAlign.right,
          style: listBulletStyle,
        ),
      ),
      sizedImageBuilder: (image) => externalEmbed(
        context,
        uri: '${image.uri}',
        alt: image.alt ?? image.title,
        blocked: Text(
          image.alt ?? image.title ?? '',
          style: NgType.body.copyWith(color: c.text3),
        ),
        linkColor: c.accentText,
      ),
      onTapLink: (_, href, _) {
        if (onTapLink case final open?) {
          open(href);
        } else {
          unawaited(openMarkdownWebLink(context, href));
        }
      },
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        p: chatTypeface(context, NgType.body.copyWith(color: c.text)),
        listBullet: listBulletStyle,
        h1: NgType.title.copyWith(color: c.text),
        h2: NgType.heading.copyWith(color: c.text, fontSize: 18),
        h3: NgType.heading.copyWith(color: c.text),
        code: terminalTypeface(
          context,
          NgType.code.copyWith(color: c.text, backgroundColor: c.well),
        ),
        codeblockDecoration: BoxDecoration(
          color: c.well,
          borderRadius: BorderRadius.circular(NgRadii.md),
          border: Border.all(color: c.stroke),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: c.strokeStrong, width: 3)),
        ),
        a: NgType.body.copyWith(color: c.accentText),
        tableBorder: TableBorder.all(color: c.stroke),
      ),
    );
  }
}
