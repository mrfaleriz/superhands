import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:superhands_theme/superhands_theme.dart';

import 'hand_landmark_frame.dart';

/// Projects normalized hand landmarks onto a `FILL_CENTER` (cover) camera preview.
Offset projectLandmarkToCanvas({
  required HandPoint point,
  required int frameWidth,
  required int frameHeight,
  required Size canvasSize,
}) {
  if (frameWidth <= 0 || frameHeight <= 0 || canvasSize.isEmpty) {
    return Offset(point.x * canvasSize.width, point.y * canvasSize.height);
  }

  final scale = math.max(
    canvasSize.width / frameWidth,
    canvasSize.height / frameHeight,
  );
  final scaledWidth = frameWidth * scale;
  final scaledHeight = frameHeight * scale;
  final offsetX = (canvasSize.width - scaledWidth) / 2;
  final offsetY = (canvasSize.height - scaledHeight) / 2;

  return Offset(
    offsetX + (point.x * scaledWidth),
    offsetY + (point.y * scaledHeight),
  );
}

/// Renders the 21 MediaPipe hand landmarks and bone connections above the camera preview.
class HandLandmarkPainter extends CustomPainter {
  const HandLandmarkPainter({required this.frame});

  final HandLandmarkFrame? frame;

  @override
  void paint(Canvas canvas, Size size) {
    final current = frame;
    if (current == null || !current.handFound || current.landmarks.length != 21) {
      return;
    }

    final points = current.landmarks
        .map(
          (lm) => projectLandmarkToCanvas(
            point: lm,
            frameWidth: current.frameWidth,
            frameHeight: current.frameHeight,
            canvasSize: size,
          ),
        )
        .toList(growable: false);

    final bonePaint = Paint()
      ..color = SuperHandsColors.accent.withValues(alpha: 0.85)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final (int start, int end) in kHandConnections) {
      canvas.drawLine(points[start], points[end], bonePaint);
    }

    final jointPaint = Paint()
      ..color = SuperHandsColors.textPrimary
      ..style = PaintingStyle.fill;

    final tipPaint = Paint()
      ..color = SuperHandsColors.accent
      ..style = PaintingStyle.fill;

    const tipIndices = <int>{4, 8, 12, 16, 20};
    for (var i = 0; i < points.length; i++) {
      final isTip = tipIndices.contains(i);
      canvas.drawCircle(points[i], isTip ? 7 : 4.5, isTip ? tipPaint : jointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant HandLandmarkPainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}
