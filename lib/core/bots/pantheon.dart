// Pantheon avatars: an agent's face is one of fourteen gods, drawn as a flat
// medallion in the viewer's theme colour.
//
// What is stored for an agent is the god and a tone ("theme", "mono" or one
// of the six accents), never pixels, so every device draws the same god in
// its own colours. The glyphs are the ones from the approved mock-up, kept as
// their SVG path data in a 64 x 64 box and drawn by a small path reader here.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/theme/nextgen_theme.dart';
import 'agent_activity.dart';

/// One mark of a glyph.
@immutable
class PantheonMark {
  const PantheonMark.path(
    this.d, {
    this.fill = false,
    this.width = 2.6,
    this.knockout = false,
  }) : cx = 0,
       cy = 0,
       rx = 0,
       ry = 0,
       rotate = 0,
       kind = PantheonMarkKind.path;

  const PantheonMark.circle(
    this.cx,
    this.cy,
    double r, {
    this.fill = false,
    this.width = 2.6,
  }) : rx = r,
       ry = r,
       d = '',
       rotate = 0,
       knockout = false,
       kind = PantheonMarkKind.ellipse;

  const PantheonMark.ellipse(
    this.cx,
    this.cy,
    this.rx,
    this.ry, {
    this.rotate = 0,
  }) : d = '',
       fill = true,
       width = 0,
       knockout = false,
       kind = PantheonMarkKind.ellipse;

  /// A rounded rectangle outline: x, y, width, height in [cx], [cy], [rx],
  /// [ry], with corner radius [rotate] reused as the radius.
  const PantheonMark.rect(this.cx, this.cy, this.rx, this.ry, double radius)
    : d = '',
      fill = false,
      width = 2.6,
      knockout = false,
      rotate = radius,
      kind = PantheonMarkKind.rect;

  final String d;
  final bool fill;
  final double width;

  /// Painted in the medallion's own colour, to cut a shape out of a fill.
  final bool knockout;
  final double cx, cy, rx, ry, rotate;
  final PantheonMarkKind kind;
}

enum PantheonMarkKind { path, ellipse, rect }

/// The pattern embossed around a god's medallion, taken from what the god
/// is known for: lightning for Zeus, waves for Poseidon, grain for Demeter.
enum PantheonRim {
  lightning,
  jewels,
  waves,
  olive,
  rays,
  crescents,
  spears,
  pearls,
  wings,
  rivets,
  grain,
  grapes,
  keys,
  flames,
}

@immutable
class PantheonGod {
  const PantheonGod(
    this.id,
    this.name,
    this.domain,
    this.keywords,
    this.marks, {
    required this.rim,
  });

  /// The motif on the medallion's raised border.
  final PantheonRim rim;

  final String id;
  final String name;

  /// What the god looks after, shown under the name in the picker.
  final String domain;

  /// Words in an agent's title that suggest this god.
  final List<String> keywords;
  final List<PantheonMark> marks;
}

List<PantheonMark> _apollo() => [
  const PantheonMark.circle(32, 32, 7),
  for (var a = 0; a < 360; a += 45)
    PantheonMark.path(
      'M${32 + math.cos(a * math.pi / 180) * 11} '
      '${32 + math.sin(a * math.pi / 180) * 11}'
      'L${32 + math.cos(a * math.pi / 180) * 16} '
      '${32 + math.sin(a * math.pi / 180) * 16}',
    ),
];

/// The fourteen gods, in the picker's order.
final List<PantheonGod> pantheonGods = List.unmodifiable([
  const PantheonGod(
    'zeus',
    'Zeus',
    'Sky & command',
    ['orchestr', 'lead', 'manager', 'default'],
    [PantheonMark.path('M36 13 23 34h8l-4 17 14-22h-8l5-16z', fill: true)],
    rim: PantheonRim.lightning,
  ),
  const PantheonGod(
    'hera',
    'Hera',
    'Order & household',
    ['admin', 'calendar', 'family', 'house'],
    [
      PantheonMark.path('M17 42 21 22l7 11 4-15 4 15 7-11 4 20z', fill: true),
      PantheonMark.circle(21, 20, 2.2, fill: true),
      PantheonMark.circle(32, 16, 2.2, fill: true),
      PantheonMark.circle(43, 20, 2.2, fill: true),
      PantheonMark.path('M18 47h28'),
    ],
    rim: PantheonRim.jewels,
  ),
  const PantheonGod(
    'poseidon',
    'Poseidon',
    'Seas & storms',
    ['network', 'infra', 'unifi', 'cloud'],
    [
      PantheonMark.path(
        'M32 50V15M23 15v9c0 4 4 6 9 6s9-2 9-6v-9'
        'M21 18l2-4 2 4M39 18l2-4 2 4M30 15l2-4 2 4',
      ),
    ],
    rim: PantheonRim.waves,
  ),
  const PantheonGod(
    'athena',
    'Athena',
    'Wisdom & strategy',
    ['research', 'analys', 'strategy', 'plan'],
    [
      PantheonMark.path('M21 26q11-12 22 0v8q0 13-11 16-11-3-11-16z'),
      PantheonMark.circle(27, 32, 4),
      PantheonMark.circle(37, 32, 4),
      PantheonMark.circle(27, 32, 1.6, fill: true),
      PantheonMark.circle(37, 32, 1.6, fill: true),
      PantheonMark.path('M30 37h4l-2 4z', fill: true),
      PantheonMark.path('M22 22l-2-5M42 22l2-5'),
    ],
    rim: PantheonRim.olive,
  ),
  PantheonGod(
    'apollo',
    'Apollo',
    'Light & verse',
    const ['writ', 'content', 'music', 'blog'],
    _apollo(),
    rim: PantheonRim.rays,
  ),
  const PantheonGod(
    'artemis',
    'Artemis',
    'The hunt',
    ['search', 'scout', 'find', 'discover', 'media-release'],
    [
      PantheonMark.path('M25 14q20 18 0 36'),
      PantheonMark.path('M25 14v36', width: 1.6),
      PantheonMark.path('M17 32h28M41 28l4 4-4 4M17 32l-1-3M17 32l-1 3'),
    ],
    rim: PantheonRim.crescents,
  ),
  const PantheonGod(
    'ares',
    'Ares',
    'War & defence',
    ['secur', 'monitor', 'sentinel', 'audit', 'red team'],
    [
      PantheonMark.path('M19 50V31q0-15 13-15t13 15v19z', fill: true),
      PantheonMark.path(
        'M22 30h8.5v4H22zM33.5 30H42v4h-8.5zM29.5 34h5v16h-5z',
        fill: true,
        knockout: true,
      ),
      PantheonMark.path('M20 21q12-16 24 0', width: 4.5),
    ],
    rim: PantheonRim.spears,
  ),
  const PantheonGod(
    'aphrodite',
    'Aphrodite',
    'Beauty & craft',
    ['design', 'ui', 'brand', 'art'],
    [
      PantheonMark.circle(32, 25, 9.5, width: 3),
      PantheonMark.path('M32 35v15M25 43h14', width: 3),
    ],
    rim: PantheonRim.pearls,
  ),
  const PantheonGod(
    'hermes',
    'Hermes',
    'Messengers',
    ['comm', 'mail', 'message', 'relay'],
    [
      PantheonMark.path('M32 14v36'),
      PantheonMark.path(
        'M32 21q-6-8-15-5 6 2 9 7 3 1 6-2z'
        'M32 21q6-8 15-5-6 2-9 7-3 1-6-2z',
        fill: true,
      ),
      PantheonMark.circle(32, 15, 2.4, fill: true),
      PantheonMark.path('M27 27q10 3 0 7t0 8M37 27q-10 3 0 7t0 8'),
    ],
    rim: PantheonRim.wings,
  ),
  const PantheonGod(
    'hephaestus',
    'Hephaestus',
    'The forge',
    ['build', 'release', 'devops', 'deploy', 'ci'],
    [
      PantheonMark.rect(21, 17, 20, 9, 1.5),
      PantheonMark.path('M31 26v22M43 33l4-3M45 38h5M42 41l4 3'),
    ],
    rim: PantheonRim.rivets,
  ),
  const PantheonGod(
    'demeter',
    'Demeter',
    'Harvest',
    ['data', 'report', 'finance', 'sheet'],
    [
      PantheonMark.path('M32 50V16'),
      PantheonMark.ellipse(28, 20, 3.3, 5.5, rotate: -35),
      PantheonMark.ellipse(36, 27, 3.3, 5.5, rotate: 35),
      PantheonMark.ellipse(28, 34, 3.3, 5.5, rotate: -35),
      PantheonMark.ellipse(36, 41, 3.3, 5.5, rotate: 35),
    ],
    rim: PantheonRim.grain,
  ),
  const PantheonGod(
    'dionysus',
    'Dionysus',
    'Revelry',
    ['fun', 'game', 'film', 'plex', 'party'],
    [
      PantheonMark.circle(25, 28, 3.4, width: 2.2),
      PantheonMark.circle(32, 28, 3.4, width: 2.2),
      PantheonMark.circle(39, 28, 3.4, width: 2.2),
      PantheonMark.circle(28.5, 35, 3.4, width: 2.2),
      PantheonMark.circle(35.5, 35, 3.4, width: 2.2),
      PantheonMark.circle(32, 42, 3.4, width: 2.2),
      PantheonMark.path('M32 24v-7'),
      PantheonMark.path('M32 19q7-7 13-1-6 5-13 1z', fill: true),
    ],
    rim: PantheonRim.grapes,
  ),
  const PantheonGod(
    'hades',
    'Hades',
    'The underworld',
    ['backup', 'archiv', 'storage', 'nas'],
    [
      PantheonMark.circle(32, 20, 6.5, width: 3),
      PantheonMark.path('M32 27v23M32 41h7M32 47h5', width: 3),
    ],
    rim: PantheonRim.keys,
  ),
  const PantheonGod(
    'hestia',
    'Hestia',
    'Hearth & home',
    ['home', 'assistant', 'ha', 'baby'],
    [
      PantheonMark.path(
        'M32 13c7 8 11 13 11 21a11 11 0 0 1-22 0c0-6 4-9 6-13 1 4 2 6 4 6 '
        '0-6-2-10 1-14z',
        fill: true,
      ),
    ],
    rim: PantheonRim.flames,
  ),
]);

PantheonGod? pantheonGod(String? id) {
  for (final god in pantheonGods) {
    if (god.id == id) return god;
  }
  return null;
}

/// The god an agent's title suggests, or null when no keyword matches.
PantheonGod? suggestPantheonGod(String title) {
  final text = title.toLowerCase();
  if (text.trim().isEmpty) return null;
  for (final god in pantheonGods) {
    if (god.keywords.any(text.contains)) return god;
  }
  return null;
}

/// The god an agent has until someone picks one: suggested by its title,
/// otherwise derived from its name, so the same name is the same god on
/// every device.
PantheonGod defaultPantheonGod(String name, {String title = ''}) {
  final suggested = suggestPantheonGod(title) ?? suggestPantheonGod(name);
  if (suggested != null) return suggested;
  var hash = 0;
  for (final unit in name.trim().toLowerCase().codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return pantheonGods[hash % pantheonGods.length];
}

/// The stored tones: "theme" follows the viewing device's accent, "mono" is
/// black or white, and an accent's name fixes that colour everywhere.
const String pantheonToneTheme = 'theme';
const String pantheonToneMono = 'mono';

List<String> get pantheonTones => [
  pantheonToneTheme,
  pantheonToneMono,
  for (final accent in NgAccent.values) accent.name,
];

/// The medallion's fill and ink for [tone] under the current theme.
({Color fill, Color ink}) pantheonColors(BuildContext context, String tone) {
  final c = NgColors.of(context);
  final brightness = Theme.of(context).brightness;
  if (tone == pantheonToneMono) {
    return (fill: c.text, ink: c.background);
  }
  for (final accent in NgAccent.values) {
    if (accent.name == tone) {
      final fixed = NgColors.build(brightness, accent, false, true);
      return (fill: fixed.accent, ink: fixed.onAccent);
    }
  }
  return (fill: c.accent, ink: c.onAccent);
}

/// An agent's avatar choice, as stored in `ui_meta.ares` on its profile.
@immutable
class PantheonLook {
  const PantheonLook({required this.god, this.tone = pantheonToneTheme});

  final String god;
  final String tone;

  static const String prefix = 'pantheon:';

  /// Reads `{avatar: "pantheon:athena", tone: "theme"}`; null for anything
  /// else, including a god this build does not know.
  static PantheonLook? fromMeta(Object? meta) {
    if (meta is! Map) return null;
    final avatar = meta['avatar'];
    if (avatar is! String || !avatar.startsWith(prefix)) return null;
    final god = pantheonGod(avatar.substring(prefix.length));
    if (god == null) return null;
    final tone = meta['tone'];
    return PantheonLook(
      god: god.id,
      tone: tone is String && pantheonTones.contains(tone)
          ? tone
          : pantheonToneTheme,
    );
  }

  Map<String, dynamic> toMeta() => {'avatar': '$prefix$god', 'tone': tone};

  @override
  bool operator ==(Object other) =>
      other is PantheonLook && other.god == god && other.tone == tone;

  @override
  int get hashCode => Object.hash(god, tone);
}

/// A god's medallion. While the agent works its border motif turns; with
/// an [activity] it also wears that state's halo (see [AgentActivityHalo]).
class PantheonMedallion extends StatefulWidget {
  const PantheonMedallion({
    super.key,
    required this.god,
    this.tone = pantheonToneTheme,
    this.size = 40,
    this.working = false,
    this.activity = AgentActivity.idle,
  });

  final PantheonGod god;
  final String tone;
  final double size;
  final bool working;
  final AgentActivity activity;

  /// Whether the border motif turns.
  bool get spinning => working || activity == AgentActivity.working;

  @override
  State<PantheonMedallion> createState() => _PantheonMedallionState();
}

class _PantheonMedallionState extends State<PantheonMedallion>
    with SingleTickerProviderStateMixin {
  AnimationController? _spin;

  bool get _animate =>
      widget.spinning &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _sync() {
    if (_animate) {
      _spin ??= AnimationController(
        vsync: this,
        duration: const Duration(seconds: 9),
      )..repeat();
    } else {
      _spin?.dispose();
      _spin = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PantheonMedallion old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _spin?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = pantheonColors(context, widget.tone);
    final spin = _spin;
    Widget paint(double turn) => CustomPaint(
      painter: PantheonPainter(
        god: widget.god,
        fill: colors.fill,
        ink: colors.ink,
        working: widget.spinning,
        turn: turn,
      ),
    );
    return Semantics(
      image: true,
      label: widget.god.name,
      child: AgentActivityHalo(
        activity: widget.activity,
        size: widget.size,
        child: SizedBox.square(
          dimension: widget.size,
          child: spin == null
              ? paint(0)
              : AnimatedBuilder(
                  animation: spin,
                  builder: (_, _) => paint(spin.value),
                ),
        ),
      ),
    );
  }
}

class PantheonPainter extends CustomPainter {
  PantheonPainter({
    required this.god,
    required this.fill,
    required this.ink,
    this.working = false,
    this.turn = 0,
  });

  final PantheonGod god;
  final Color fill;
  final Color ink;
  final bool working;

  /// 0 to 1, one turn of the ring.
  final double turn;

  static final Map<String, Path> _paths = {};
  static final Map<PantheonRim, ({Path stroke, Path fill})> _rims = {};

  // The border band, in the 64-unit box.
  static const double rimOuter = 31;
  static const double rimInner = 24.6;
  static const double rimMid = (rimOuter + rimInner) / 2;

  /// Paints the raised coin disc and bevelled border band in a 64 x 64
  /// coordinate space. Shared by [PantheonPainter] and `RoomMedallion` so
  /// agent and room medallions belong to the same visual family.
  ///
  /// When [paintDisc] is false, only the raised outer band and inner/outer
  /// bevels are painted (useful for framing a circular picture inside the rim).
  /// When [wellFill] is provided, the recessed inner circle inside [rimInner]
  /// is painted with [wellFill].
  static void paintCoinRim(
    Canvas canvas,
    Size size, {
    required Color fill,
    required Color ink,
    bool paintDisc = true,
    Color? wellFill,
  }) {
    canvas
      ..save()
      ..scale(size.width / 64, size.height / 64);
    const centre = Offset(32, 32);
    if (paintDisc) {
      canvas.drawCircle(centre, rimOuter, Paint()..color = fill);
    }
    if (wellFill != null) {
      canvas.drawCircle(centre, rimInner, Paint()..color = wellFill);
    }

    // The raised border. Light falls from the top left: the band's outer
    // edge is lit there and shaded opposite, and its inner edge the other
    // way round, which is what makes it read as standing proud of the face.
    final lit = Color.lerp(fill, NgDepth.light, .5)!;
    final shade = Color.lerp(fill, NgDepth.shade, .42)!;
    canvas.drawCircle(
      centre,
      rimMid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimOuter - rimInner
        ..color = Color.lerp(fill, ink, .07)!,
    );
    void bevel(double radius, double width, Color topLeft, Color bottomRight) {
      final rect = Rect.fromCircle(center: centre, radius: radius);
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = SweepGradient(
          transform: const GradientRotation(math.pi * .25),
          colors: [bottomRight, bottomRight, topLeft, topLeft, bottomRight],
          stops: const [0, .2, .5, .7, 1],
        ).createShader(rect);
      canvas.drawCircle(centre, radius, edge);
    }

    bevel(rimOuter - .7, 1.4, lit, shade);
    bevel(rimInner + .5, 1.0, shade, lit);
    canvas.restore();
  }

  /// The motif for [rim], drawn around the origin: what is stroked and what
  /// is filled.
  static ({Path stroke, Path fill}) _rimPath(PantheonRim rim) {
    final stroke = Path();
    final fill = Path();
    const r = rimMid;
    // Adds [shape], drawn around (0, 0) with "up" pointing away from the
    // centre, at [count] evenly spaced places on the band.
    void around(int count, Path shape, Path into, {double phase = 0}) {
      for (var i = 0; i < count; i++) {
        final angle = (i + phase) * 2 * math.pi / count;
        final matrix = Matrix4.identity()
          ..rotateZ(angle)
          ..translateByDouble(0, -r, 0, 1);
        into.addPath(shape, Offset.zero, matrix4: matrix.storage);
      }
    }

    Path dot(double radius, [Offset at = Offset.zero]) =>
        Path()..addOval(Rect.fromCircle(center: at, radius: radius));
    Path leaf(double degrees, [Offset at = Offset.zero]) {
      final matrix = Matrix4.identity()
        ..translateByDouble(at.dx, at.dy, 0, 1)
        ..rotateZ(degrees * math.pi / 180);
      return Path()..addPath(
        Path()..addOval(
          Rect.fromCenter(center: Offset.zero, width: 1.7, height: 4),
        ),
        Offset.zero,
        matrix4: matrix.storage,
      );
    }

    switch (rim) {
      case PantheonRim.lightning:
        // One unbroken zigzag.
        const points = 44;
        for (var i = 0; i <= points; i++) {
          final angle = i * 2 * math.pi / points;
          final radius = r + (i.isEven ? 1.7 : -1.7);
          final x = math.sin(angle) * radius, y = -math.cos(angle) * radius;
          i == 0 ? stroke.moveTo(x, y) : stroke.lineTo(x, y);
        }
      case PantheonRim.waves:
        // Scallops rolling round the band.
        const crests = 14;
        for (var i = 0; i < crests; i++) {
          final a0 = i * 2 * math.pi / crests;
          final a1 = (i + 1) * 2 * math.pi / crests;
          final mid = (a0 + a1) / 2;
          Offset at(double angle, double radius) =>
              Offset(math.sin(angle) * radius, -math.cos(angle) * radius);
          final from = at(a0, r - 1.3), to = at(a1, r - 1.3);
          final crest = at(mid, r + 3.4);
          if (i == 0) stroke.moveTo(from.dx, from.dy);
          stroke.quadraticBezierTo(crest.dx, crest.dy, to.dx, to.dy);
        }
      case PantheonRim.rays:
        around(
          28,
          Path()
            ..moveTo(0, -1.9)
            ..lineTo(0, 1.9),
          stroke,
        );
      case PantheonRim.pearls:
        around(22, dot(1.35), fill);
      case PantheonRim.jewels:
        around(
          10,
          Path()
            ..moveTo(0, -2.3)
            ..lineTo(1.7, 0)
            ..lineTo(0, 2.3)
            ..lineTo(-1.7, 0)
            ..close(),
          fill,
        );
        around(10, dot(.85), fill, phase: .5);
      case PantheonRim.olive:
        around(18, leaf(38), fill);
      case PantheonRim.crescents:
        around(
          14,
          Path()..addArc(
            Rect.fromCircle(center: const Offset(1.2, 0), radius: 2.2),
            math.pi * .62,
            math.pi * .76,
          ),
          stroke,
        );
      case PantheonRim.spears:
        around(
          18,
          Path()
            ..moveTo(0, -2.4)
            ..lineTo(1.5, 1.9)
            ..lineTo(-1.5, 1.9)
            ..close(),
          fill,
        );
      case PantheonRim.wings:
        around(
          18,
          Path()
            ..moveTo(-1.9, 1.3)
            ..lineTo(0, -1.5)
            ..lineTo(1.9, 1.3),
          stroke,
        );
      case PantheonRim.rivets:
        around(
          16,
          Path()..addRect(
            Rect.fromCenter(center: Offset.zero, width: 2.5, height: 2.5),
          ),
          fill,
        );
      case PantheonRim.grain:
        around(
          14,
          Path()
            ..addPath(leaf(32, const Offset(-1, 0)), Offset.zero)
            ..addPath(leaf(-32, const Offset(1, 0)), Offset.zero),
          fill,
        );
      case PantheonRim.grapes:
        around(
          12,
          Path()
            ..addPath(dot(1.05, const Offset(-1.2, -.8)), Offset.zero)
            ..addPath(dot(1.05, const Offset(1.2, -.8)), Offset.zero)
            ..addPath(dot(1.05, const Offset(0, 1.1)), Offset.zero),
          fill,
        );
      case PantheonRim.keys:
        around(
          16,
          Path()
            ..moveTo(0, -2)
            ..lineTo(0, 2)
            ..moveTo(0, 2)
            ..lineTo(1.7, 2)
            ..moveTo(0, .4)
            ..lineTo(1.2, .4),
          stroke,
        );
      case PantheonRim.flames:
        around(
          14,
          Path()
            ..moveTo(0, -2.6)
            ..quadraticBezierTo(2.2, .2, 0, 2.2)
            ..quadraticBezierTo(-2.2, .2, 0, -2.6)
            ..close(),
          fill,
        );
    }
    return (stroke: stroke, fill: fill);
  }

  @override
  void paint(Canvas canvas, Size size) {
    paintCoinRim(canvas, size, fill: fill, ink: ink);
    canvas
      ..save()
      ..scale(size.width / 64, size.height / 64);

    // The god's own motif, pressed into the band: a shadow and a highlight
    // a fraction of a pixel apart, then the motif itself. While the agent
    // works the motif brightens and turns.
    final lit = Color.lerp(fill, NgDepth.light, .5)!;
    final shade = Color.lerp(fill, NgDepth.shade, .42)!;
    final motif = _rims[god.rim] ??= _rimPath(god.rim);
    void stamp(Offset offset, Color color) {
      canvas
        ..save()
        ..translate(32 + offset.dx, 32 + offset.dy)
        ..rotate(turn * 2 * math.pi);
      canvas.drawPath(
        motif.stroke,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(motif.fill, Paint()..color = color);
      canvas.restore();
    }

    stamp(const Offset(.45, .45), shade.withValues(alpha: .55));
    stamp(const Offset(-.4, -.4), lit.withValues(alpha: .5));
    stamp(Offset.zero, ink.withValues(alpha: working ? .95 : .6));

    // The glyph sits a little smaller, clear of the border.
    canvas
      ..translate(32, 32)
      ..scale(.92)
      ..translate(-32, -32);

    for (final mark in god.marks) {
      final paint = Paint()
        ..color = mark.knockout ? fill : ink
        ..isAntiAlias = true;
      if (mark.fill) {
        paint.style = PaintingStyle.fill;
      } else {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = mark.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      }
      switch (mark.kind) {
        case PantheonMarkKind.path:
          canvas.drawPath(_paths[mark.d] ??= parseSvgPath(mark.d), paint);
        case PantheonMarkKind.ellipse:
          canvas
            ..save()
            ..translate(mark.cx, mark.cy)
            ..rotate(mark.rotate * math.pi / 180)
            ..drawOval(
              Rect.fromCenter(
                center: Offset.zero,
                width: mark.rx * 2,
                height: mark.ry * 2,
              ),
              paint,
            )
            ..restore();
        case PantheonMarkKind.rect:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(mark.cx, mark.cy, mark.rx, mark.ry),
              Radius.circular(mark.rotate),
            ),
            paint,
          );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PantheonPainter old) =>
      old.god != god ||
      old.fill != fill ||
      old.ink != ink ||
      old.working != working ||
      old.turn != turn;
}

final RegExp _svgToken = RegExp(
  r'[MmLlHhVvCcSsQqTtAaZz]|-?(?:\d+\.\d+|\.\d+|\d+)(?:e-?\d+)?',
);

/// Reads SVG path data (every command but the rarely used ones is here:
/// M L H V C S Q T A Z, absolute and relative, with implicit repeats).
@visibleForTesting
Path parseSvgPath(String d) {
  final tokens = _svgToken.allMatches(d).map((m) => m[0]!).toList();
  final path = Path();
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  // The last control point, for the smooth commands.
  double? cubicX, cubicY, quadX, quadY;
  var command = '';

  bool isCommand(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double next() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCommand(tokens[i])) {
      command = tokens[i++];
    } else if (command == 'M') {
      command = 'L';
    } else if (command == 'm') {
      command = 'l';
    }
    final relative = command == command.toLowerCase();
    final dx = relative ? x : 0.0, dy = relative ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = dx + next();
        y = dy + next();
        startX = x;
        startY = y;
        path.moveTo(x, y);
        cubicX = quadX = null;
      case 'L':
        x = dx + next();
        y = dy + next();
        path.lineTo(x, y);
        cubicX = quadX = null;
      case 'H':
        x = dx + next();
        path.lineTo(x, y);
        cubicX = quadX = null;
      case 'V':
        y = dy + next();
        path.lineTo(x, y);
        cubicX = quadX = null;
      case 'C':
        final x1 = dx + next(), y1 = dy + next();
        final x2 = dx + next(), y2 = dy + next();
        x = dx + next();
        y = dy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        quadX = null;
      case 'S':
        final x1 = cubicX == null ? x : 2 * x - cubicX;
        final y1 = cubicX == null ? y : 2 * y - cubicY!;
        final x2 = dx + next(), y2 = dy + next();
        x = dx + next();
        y = dy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        quadX = null;
      case 'Q':
        final x1 = dx + next(), y1 = dy + next();
        x = dx + next();
        y = dy + next();
        path.quadraticBezierTo(x1, y1, x, y);
        quadX = x1;
        quadY = y1;
        cubicX = null;
      case 'T':
        final x1 = quadX == null ? x : 2 * x - quadX;
        final y1 = quadX == null ? y : 2 * y - quadY!;
        x = dx + next();
        y = dy + next();
        path.quadraticBezierTo(x1, y1, x, y);
        quadX = x1;
        quadY = y1;
        cubicX = null;
      case 'A':
        final rx = next(), ry = next();
        final rotation = next();
        final large = next() != 0;
        final sweep = next() != 0;
        x = dx + next();
        y = dy + next();
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: large,
          clockwise: sweep,
        );
        cubicX = quadX = null;
      case 'Z':
        path.close();
        x = startX;
        y = startY;
        cubicX = quadX = null;
      default:
        throw FormatException('Unsupported path command $command in "$d"');
    }
  }
  return path;
}
