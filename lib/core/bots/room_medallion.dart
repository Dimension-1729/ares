// Medallion for a multi-agent group room: either a custom picture framed in
// the Pantheon coin rim, or the room's members' own faces arranged evenly on a
// circle inside the coin.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../services/remote_workspace.dart';
import 'bot_face_builder.dart';
import 'agent_activity.dart';
import 'pantheon.dart';

/// Deterministic slot geometry for [RoomMedallion], derived solely from the
/// medallion's [size] and total [memberCount].
@immutable
class RoomMedallionLayout {
  const RoomMedallionLayout({
    required this.size,
    required this.innerRimRadius,
    required this.slotDiameter,
    required this.centres,
    required this.visibleMembers,
    required this.overflowCount,
  });

  /// Maximum number of slots rendered inside the coin before collapsing the
  /// tail into a `+N` disc.
  static const int maxSlots = 6;

  final double size;

  /// Radius of the coin's inner well (inside [PantheonPainter.rimInner]).
  final double innerRimRadius;

  /// Diameter of each member face or overflow disc.
  final double slotDiameter;

  /// Centres of each slot in the medallion's local `(0..size, 0..size)` box.
  final List<Offset> centres;

  /// How many leading members from the roster are drawn as faces.
  final int visibleMembers;

  /// Number shown on the trailing `+N` disc (0 when [memberCount] <= 6).
  final int overflowCount;

  static RoomMedallionLayout compute(double size, int memberCount) {
    final innerRimRadius = size * (PantheonPainter.rimInner / 64.0);
    // Keep a small margin clear of the inner rim bevel so faces never touch it.
    final safeRadius = size * ((PantheonPainter.rimInner - 1.0) / 64.0);
    final centre = Offset(size / 2, size / 2);

    if (memberCount <= 0) {
      return RoomMedallionLayout(
        size: size,
        innerRimRadius: innerRimRadius,
        slotDiameter: 0,
        centres: const [],
        visibleMembers: 0,
        overflowCount: 0,
      );
    }

    final overflow = memberCount > maxSlots ? memberCount - (maxSlots - 1) : 0;
    final visibleMembers = overflow > 0 ? maxSlots - 1 : memberCount;
    final slotCount = overflow > 0 ? maxSlots : memberCount;

    if (slotCount == 1) {
      final radius = safeRadius * 0.86;
      return RoomMedallionLayout(
        size: size,
        innerRimRadius: innerRimRadius,
        slotDiameter: radius * 2,
        centres: [centre],
        visibleMembers: 1,
        overflowCount: 0,
      );
    }

    // Solve d + r = safeRadius with chord 2*d*sin(pi/n) = 2*r*(1 + gap)
    // so adjacent faces never touch each other or the raised rim.
    const gap = 0.08;
    final k = math.sin(math.pi / slotCount) / (1.0 + gap);
    final ringRadius = safeRadius / (1.0 + k);
    final faceRadius = safeRadius * k / (1.0 + k);
    // Two members read best side-by-side; 3–6 start at 12 o'clock clockwise.
    final startAngle = slotCount == 2 ? math.pi : -math.pi / 2;
    final centres = <Offset>[
      for (var i = 0; i < slotCount; i++)
        Offset(
          centre.dx +
              math.cos(startAngle + i * 2 * math.pi / slotCount) * ringRadius,
          centre.dy +
              math.sin(startAngle + i * 2 * math.pi / slotCount) * ringRadius,
        ),
    ];

    return RoomMedallionLayout(
      size: size,
      innerRimRadius: innerRimRadius,
      slotDiameter: faceRadius * 2,
      centres: List<Offset>.unmodifiable(centres),
      visibleMembers: visibleMembers,
      overflowCount: overflow,
    );
  }
}

/// A group room's avatar medallion, styled as a companion to
/// [PantheonMedallion].
///
/// When [customImage] is present it is clipped to a circle inside the same
/// raised coin rim; otherwise each member's face (built with [buildBotFace] or
/// its default [PantheonMedallion] when absent from [roster]) is placed evenly
/// around a circle inside the coin.
class RoomMedallion extends StatelessWidget {
  const RoomMedallion({
    super.key,
    required this.members,
    this.roster = const [],
    this.avatarOf,
    this.localPantheon = const {},
    this.customImage,
    this.size = 40,
    this.semanticLabel,
  });

  final List<RoomMember> members;
  final List<BotRosterProfile> roster;
  final Uint8List? Function(BotRosterProfile bot)? avatarOf;
  final Map<String, PantheonLook> localPantheon;
  final Uint8List? customImage;
  final double size;
  final String? semanticLabel;

  BotRosterProfile? _findBot(String profile) {
    for (final bot in roster) {
      if (bot.name == profile) return bot;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final coin = pantheonColors(context, pantheonToneTheme);
    final image = customImage;

    Widget content;
    if (image != null) {
      // Clip the picture just past the inner edge so the raised rim frames it
      // cleanly without a hairline gap.
      final pictureDiameter =
          size * ((PantheonPainter.rimInner + 0.6) / 64.0) * 2;
      content = Stack(
        alignment: Alignment.center,
        children: [
          ClipOval(
            child: Image.memory(
              image,
              key: const Key('room-medallion-custom-image'),
              width: pictureDiameter,
              height: pictureDiameter,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: (pictureDiameter * 3).ceil(),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _RoomCoinRimPainter(
                fill: coin.fill,
                ink: coin.ink,
                paintDisc: false,
              ),
            ),
          ),
        ],
      );
    } else {
      final layout = RoomMedallionLayout.compute(size, members.length);
      final each = layout.slotDiameter;
      content = Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RoomCoinRimPainter(
                fill: coin.fill,
                ink: coin.ink,
                paintDisc: true,
                wellFill: c.surface2,
              ),
            ),
          ),
          if (members.isEmpty)
            Center(
              child: Icon(
                Icons.groups_outlined,
                key: const Key('room-medallion-empty'),
                size: layout.innerRimRadius * 1.05,
                color: c.text3,
              ),
            )
          else ...[
            for (var i = 0; i < layout.visibleMembers; i++)
              _positionedSlot(
                centre: layout.centres[i],
                diameter: each,
                child: KeyedSubtree(
                  key: Key('room-medallion-slot-$i'),
                  child: ExcludeSemantics(child: _memberFace(members[i], each)),
                ),
              ),
            if (layout.overflowCount > 0)
              _positionedSlot(
                centre: layout.centres.last,
                diameter: each,
                child: _OverflowDisc(
                  key: const Key('room-medallion-overflow'),
                  count: layout.overflowCount,
                  diameter: each,
                ),
              ),
          ],
        ],
      );
    }

    return Semantics(
      image: true,
      label: semanticLabel,
      child: SizedBox.square(dimension: size, child: content),
    );
  }

  Widget _memberFace(RoomMember member, double each) {
    final bot = _findBot(member.profile);
    if (bot != null) {
      return buildBotFace(
        bot,
        each,
        picture: avatarOf?.call(bot),
        localPantheon: localPantheon,
        activityOverride: AgentActivity.idle,
      );
    }
    return PantheonMedallion(
      god: defaultPantheonGod(member.profile, title: member.displayName),
      size: each,
    );
  }

  Widget _positionedSlot({
    required Offset centre,
    required double diameter,
    required Widget child,
  }) => Positioned(
    left: centre.dx - diameter / 2,
    top: centre.dy - diameter / 2,
    width: diameter,
    height: diameter,
    child: child,
  );
}

class _OverflowDisc extends StatelessWidget {
  const _OverflowDisc({super.key, required this.count, required this.diameter});

  final int count;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return ExcludeSemantics(
      child: Container(
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.surface3,
          shape: BoxShape.circle,
          border: Border.all(color: c.strokeStrong, width: 1),
        ),
        padding: EdgeInsets.all(math.max(1, diameter * 0.1)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '+$count',
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: NgType.label.copyWith(
              color: c.text,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomCoinRimPainter extends CustomPainter {
  const _RoomCoinRimPainter({
    required this.fill,
    required this.ink,
    required this.paintDisc,
    this.wellFill,
  });

  final Color fill;
  final Color ink;
  final bool paintDisc;
  final Color? wellFill;

  @override
  void paint(Canvas canvas, Size size) {
    PantheonPainter.paintCoinRim(
      canvas,
      size,
      fill: fill,
      ink: ink,
      paintDisc: paintDisc,
      wellFill: wellFill,
    );
  }

  @override
  bool shouldRepaint(_RoomCoinRimPainter old) =>
      old.fill != fill ||
      old.ink != ink ||
      old.paintDisc != paintDisc ||
      old.wellFill != wellFill;
}
