import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/fleet_ssh_output.dart';

void main() {
  test('colour and mode sequences are removed whole, not left as text', () {
    final out = FleetShellOutput()
      ..append('\x1b[0;32mok\x1b[0m\r\n\x1b[?2004h');
    expect(out.text, 'ok\r\n');
  });

  test('a sequence cut by a chunk boundary is still removed', () {
    final out = FleetShellOutput();
    out.append('ab\x1b[0;3');
    out.append('2mgreen\x1b');
    out.append('[0m end');
    expect(out.text, 'abgreen end');
  });

  test('window titles (OSC) and stray controls are removed, tabs kept', () {
    final out = FleetShellOutput()
      ..append('\x1b]0;user@host\x07tab\there\x00\x7f');
    expect(out.text, 'tab\there');
  });

  test('a chunk with nothing visible reports no change', () {
    final out = FleetShellOutput()..append('visible');
    expect(out.append('\x1b[2K'), isFalse);
    expect(out.text, 'visible');
  });

  test('only the newest maxChars are kept', () {
    final out = FleetShellOutput(maxChars: 10);
    for (var i = 0; i < 50; i++) {
      out.append('0123456789');
    }
    out.append('abc');
    expect(out.text, '3456789abc');
    expect(out.text.length, 10);
  });

  test('clear forgets text and any half-read sequence', () {
    final out = FleetShellOutput()..append('old\x1b[3');
    out.clear();
    out.append('1mnew');
    expect(out.text, '1mnew');
  });
}
