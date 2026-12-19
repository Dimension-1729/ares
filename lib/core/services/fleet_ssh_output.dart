/// Shell output for the Fleet SSH screen: terminal escape sequences removed,
/// a bounded tail kept, and each chunk handled once rather than the whole
/// transcript being rescanned on every read.
library;

class FleetShellOutput {
  FleetShellOutput({this.maxChars = 32768});

  final int maxChars;
  final StringBuffer _text = StringBuffer();
  String _cached = '';
  bool _dirty = false;

  /// An escape sequence that a chunk boundary cut in two, kept until the rest
  /// arrives (bounded, so a stray ESC cannot hold output back for ever).
  String _pending = '';

  /// CSI (`ESC [ ... final`), OSC (`ESC ] ... BEL` or `ESC ] ... ESC \`) and
  /// two-character escapes (`ESC x`).
  static final RegExp _escape = RegExp(
    r'\x1b\[[0-?]*[ -/]*[@-~]'
    r'|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)'
    r'|\x1b[@-Z\\-_]',
  );

  /// The start of an escape sequence with no end yet, at the end of a chunk.
  static final RegExp _openTail = RegExp(
    r'\x1b(?:\[[0-?]*[ -/]*|\][^\x07\x1b]*\x1b?)?$',
  );

  static final RegExp _controls = RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]');

  /// Adds [chunk]; returns false when nothing visible changed.
  bool append(String chunk) {
    var input = _pending + chunk;
    _pending = '';
    final open = _openTail.firstMatch(input);
    if (open != null && input.length - open.start <= 256) {
      _pending = input.substring(open.start);
      input = input.substring(0, open.start);
    }
    final clean = input.replaceAll(_escape, '').replaceAll(_controls, '');
    if (clean.isEmpty) return false;
    _text.write(clean);
    _dirty = true;
    if (_text.length > maxChars * 2) _trim();
    return true;
  }

  void _trim() {
    final all = _text.toString();
    _text
      ..clear()
      ..write(all.substring(all.length - maxChars));
  }

  /// The visible tail, at most [maxChars] long.
  String get text {
    if (_dirty) {
      final all = _text.toString();
      _cached = all.length > maxChars
          ? all.substring(all.length - maxChars)
          : all;
      _dirty = false;
    }
    return _cached;
  }

  void clear() {
    _text.clear();
    _pending = '';
    _cached = '';
    _dirty = false;
  }
}
