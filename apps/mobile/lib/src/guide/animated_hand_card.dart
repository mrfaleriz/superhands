import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:superhands_theme/superhands_theme.dart';

import 'gesture_guide_data.dart';

/// Animates each custom transparent, tightly cropped gesture PNG matching its real motion.
class AnimatedHandIllustration extends StatefulWidget {
  const AnimatedHandIllustration({
    required this.gestureId,
    required this.assetPath,
    this.size = 200,
    super.key,
  });

  final GestureGuideId gestureId;
  final String assetPath;
  final double size;

  @override
  State<AnimatedHandIllustration> createState() =>
      _AnimatedHandIllustrationState();
}

class _AnimatedHandIllustrationState extends State<AnimatedHandIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;

    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final wave = math.sin(t * 2 * math.pi);

          final (double dx, double dy, double scale) = switch (widget.gestureId) {
            GestureGuideId.cursorMove => (wave * 14, -wave.abs() * 4, 1.0),
            GestureGuideId.scroll => (0, wave * 14, 1.0),
            GestureGuideId.drag => (wave * 16, 0, 1.0),
            GestureGuideId.ytVolume => (0, wave * 15, 1.0),
            GestureGuideId.ytSeek => (wave * 18, 0, 1.0),
            GestureGuideId.click => (0, 0, 1.0 - (0.07 * math.max(0, wave))),
            GestureGuideId.doublePinch => (
                0,
                0,
                1.0 - (0.07 * math.max(0, math.sin(t * 4 * math.pi))),
              ),
            GestureGuideId.closeFist ||
            GestureGuideId.openPalmPause ||
            GestureGuideId.ytFullscreen =>
              (0, 0, 0.94 + (0.06 * (wave * 0.5 + 0.5))),
          };

          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: s * 0.92,
                height: s * 0.92,
                decoration: const BoxDecoration(
                  color: SuperHandsColors.surfaceElevated,
                  shape: BoxShape.circle,
                ),
              ),
              Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              ),
            ],
          );
        },
        child: Padding(
          padding: EdgeInsets.all(s * 0.14),
          child: Image.asset(
            widget.assetPath,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
