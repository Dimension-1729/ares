// The voice tools must not wait forever on a hung ffprobe or ffmpeg. A shell
// script stands in for the hung tool, so this runs on macOS and Linux; it
// says nothing about Windows process handling, which needs its own check.
@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/windows_voice_tools.dart';

void main() {
  late Directory root;
  late Directory drafts;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ares-voice-timeout-');
    drafts = Directory('${root.path}/voice_drafts')..createSync();
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String script(String name, String body) {
    final file = File('${root.path}/$name')
      ..writeAsStringSync('#!/bin/sh\n$body\n');
    Process.runSync('chmod', ['+x', file.path]);
    return file.path;
  }

  File draft(String name) =>
      File('${drafts.path}/$name')..writeAsBytesSync(List<int>.filled(8, 1));

  test('a hung ffprobe is killed at the deadline', () async {
    draft('voice.m4a');
    final tools = WindowsVoiceTools(
      ffprobePath: script('ffprobe', 'exec sleep 30'),
      probeTimeout: const Duration(milliseconds: 300),
    );
    final watch = Stopwatch()..start();
    await expectLater(
      tools.durationMs('${drafts.path}/voice.m4a', drafts),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 6)));
  });

  test('a hung ffmpeg fails the join and leaves no partial output', () async {
    draft('a.m4a');
    draft('b.m4a');
    final output = '${drafts.path}/joined.m4a';
    final tools = WindowsVoiceTools(
      ffprobePath: script('ffprobe', 'echo 1.0'),
      // Writes part of the output, then hangs; it must also get -nostdin.
      ffmpegPath: script('ffmpeg', r'''
for last; do :; done
echo partial > "$last"
# Without -nostdin, finish at once: the join would then wrongly succeed.
[ "$1" = "-nostdin" ] || exit 0
exec sleep 30'''),
      encodeTimeout: const Duration(milliseconds: 300),
    );
    final joined = await tools.join(
      paths: ['${drafts.path}/a.m4a', '${drafts.path}/b.m4a'],
      output: output,
      voiceDraftsRoot: drafts,
    );
    expect(joined, isFalse);
    expect(File(output).existsSync(), isFalse);
  });
}
