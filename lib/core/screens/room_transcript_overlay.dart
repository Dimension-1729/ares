import 'package:flutter/material.dart';

/// Anchors only the floating control over the transcript, without a footer bar
/// or a clipping Stack around the message list's changing semantics subtree.
class RoomTranscriptOverlay extends StatefulWidget {
  const RoomTranscriptOverlay({
    super.key,
    required this.transcript,
    required this.overlay,
  });

  final Widget transcript;
  final Widget overlay;

  @override
  State<RoomTranscriptOverlay> createState() => _RoomTranscriptOverlayState();
}

class _RoomTranscriptOverlayState extends State<RoomTranscriptOverlay> {
  final _controller = OverlayPortalController();
  final _link = LayerLink();

  @override
  void initState() {
    super.initState();
    // The unattached controller retains this until the portal mounts. The
    // caller's Offstage controls visibility without reparenting message rows.
    _controller.show();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => OverlayPortal(
      controller: _controller,
      overlayChildBuilder: (context) => Positioned(
        top: 0,
        left: 0,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomCenter,
          followerAnchor: Alignment.bottomCenter,
          offset: const Offset(0, -8),
          child: SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: widget.overlay,
            ),
          ),
        ),
      ),
      child: CompositedTransformTarget(link: _link, child: widget.transcript),
    ),
  );
}
