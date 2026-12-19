// A streamed reply grows by small deltas. Artifact history must resume after
// the last closed fence instead of rescanning the whole reply on every
// delta, and must still give exactly what a cold scan of the same text gives.
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/artifact_library.dart';

String _page(String title, String body) =>
    '<!doctype html><html><head><title>$title</title></head>'
    '<body><p>$body</p></body></html>';

String _reply() {
  final out = StringBuffer('Here is the first draft.\n\n');
  for (var i = 0; i < 6; i++) {
    out
      ..write('```html\n')
      ..write(_page('Dash', 'revision $i ${'x' * 120}'))
      ..write('\n```\n\nSome notes about revision $i, without code.\n\n');
  }
  out
    ..write('```html\n')
    ..write(_page('Other', 'second artefact'))
    ..write('\n```\n\nAnd an open one:\n\n```html\n')
    ..write(_page('Dash', 'still streaming'));
  return out.toString();
}

List<Object> _shape(List<VersionedArtifact> history) => [
  for (final artifact in history)
    [
      artifact.slug,
      for (final revision in artifact.revisions)
        [revision.index, revision.hash, revision.content],
    ],
];

void main() {
  setUp(resetArtifactCaches);

  test('a streamed reply gives the same history as a cold scan', () {
    final reply = _reply();
    final streamed = <int, List<Object>>{};
    for (var end = 20; end < reply.length + 20; end += 20) {
      final prefix = reply.substring(0, end.clamp(0, reply.length));
      streamed[prefix.length] = _shape(artifactHistoryFromText(prefix));
    }
    for (final entry in streamed.entries) {
      resetArtifactCaches();
      final cold = artifactHistoryFromText(reply.substring(0, entry.key));
      expect(entry.value, _shape(cold), reason: 'prefix ${entry.key}');
    }
    expect(streamed[reply.length], isNotEmpty);
  });

  test('streaming scans each character a bounded number of times', () {
    final reply = _reply();
    final before = debugArtifactFenceScanChars;
    for (var end = 20; end < reply.length + 20; end += 20) {
      artifactHistoryFromText(reply.substring(0, end.clamp(0, reply.length)));
    }
    final scanned = debugArtifactFenceScanChars - before;
    final deltas = (reply.length / 20).ceil();
    // A whole-reply rescan per delta would be about deltas * length / 2.
    expect(scanned, lessThan(reply.length * 8));
    expect(scanned, lessThan(deltas * reply.length ~/ 8));
  });

  test('unchanged text is still answered without another scan', () {
    final reply = _reply();
    final first = artifactHistoryFromText(reply);
    final scans = debugArtifactScans;
    expect(identical(artifactHistoryFromText(reply), first), isTrue);
    expect(debugArtifactScans, scans);
  });

  test('a different reply after a streamed one is scanned from the start', () {
    final reply = _reply();
    artifactHistoryFromText(reply);
    const other =
        '```html\n<!doctype html><html><head><title>Solo</title>'
        '</head><body><p>y</p></body></html>\n```\n';
    final history = artifactHistoryFromText(other);
    resetArtifactCaches();
    expect(_shape(history), _shape(artifactHistoryFromText(other)));
  });
}
