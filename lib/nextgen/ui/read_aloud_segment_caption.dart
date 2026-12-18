// The part of a reply being read aloud, shown under the reply while a
// provider-direct read plays it in segments (#550). Settings > Voice
// "Highlight the sentence being read" turns it off.
import 'package:flutter/material.dart';

import '../../core/services/read_aloud_preference.dart';
import '../data/read_aloud.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';

class NgReadAloudSegmentCaption extends StatelessWidget {
  const NgReadAloudSegmentCaption({
    super.key,
    required this.readAloud,
    required this.itemKey,
  });

  final NgReadAloud readAloud;

  /// The reply this caption belongs to; nothing shows for any other.
  final String itemKey;

  static const captionKey = ValueKey('ng-read-aloud-segment');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([readAloud, readAloudHighlightEnabled]),
      builder: (context, _) {
        final highlight = readAloudHighlightEnabled.value;
        final segment = readAloud.segmentText;
        // One segment is the whole reply: repeating it adds nothing.
        if (!highlight ||
            !readAloud.isReading(itemKey) ||
            segment == null ||
            segment.isEmpty ||
            readAloud.segmentCount < 2) {
          return const SizedBox.shrink();
        }
        final c = NgColors.of(context);
        final progress = ngL.ng_voice_segment_progress(
          '${readAloud.segmentIndex + 1}',
          '${readAloud.segmentCount}',
        );
        return Semantics(
          key: captionKey,
          container: true,
          liveRegion: true,
          label: progress,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: c.accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(NgRadii.sm),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$progress  ',
                    style: NgType.caption.copyWith(color: c.accentText),
                  ),
                  TextSpan(
                    text: plainSegmentText(segment),
                    style: NgType.body.copyWith(
                      color: c.text,
                      backgroundColor: c.accent.withValues(alpha: 0.18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The segment as a person reads it: heading marks, list bullets, emphasis
/// and code markers are dropped (the reply above shows the formatting).
String plainSegmentText(String segment) => segment
    .split('\n')
    .map(
      (line) => line
          .replaceFirst(RegExp(r'^\s{0,3}#{1,6}\s+'), '')
          .replaceFirst(RegExp(r'^\s*(?:[-*+]|\d+[.)])\s+'), '')
          .replaceAll(RegExp(r'\*\*|__|`+'), ''),
    )
    .join('\n')
    .trim();
