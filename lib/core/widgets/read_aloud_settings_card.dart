// Settings > Voice: how provider-direct read aloud speaks a reply.
import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/read_aloud_preference.dart';

class ReadAloudSettingsCard extends StatelessWidget {
  const ReadAloudSettingsCard({super.key});

  static const segmentsSwitchKey = ValueKey('settings-read-aloud-segments');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ValueListenableBuilder<bool>(
      valueListenable: readAloudSegmentsEnabled,
      builder: (context, segments, _) => Card(
        child: SwitchListTile(
          key: segmentsSwitchKey,
          secondary: const Icon(Icons.graphic_eq_rounded),
          title: Text(l.ng_voice_stream_segments_title),
          subtitle: Text(l.ng_voice_stream_segments_subtitle),
          value: segments,
          onChanged: (on) =>
              unawaited(ReadAloudPreferenceStore.setSegmentsEnabled(on)),
        ),
      ),
    );
  }
}
