import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Normalized 3D hand landmark coordinate in preview-aligned image space.
@immutable
class Landmark3D {
  const Landmark3D(this.x, this.y, [this.z = 0]);

  final double x;
  final double y;
  final double z;

  double distanceTo(Landmark3D other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return math.sqrt((dx * dx) + (dy * dy));
  }
}

/// Canonical MediaPipe 21-landmark indices.
abstract final class HandLandmarkIndex {
  static const int wrist = 0;
  static const int thumbCmc = 1;
  static const int thumbMcp = 2;
  static const int thumbIp = 3;
  static const int thumbTip = 4;
  static const int indexMcp = 5;
  static const int indexPip = 6;
  static const int indexDip = 7;
  static const int indexTip = 8;
  static const int middleMcp = 9;
  static const int middlePip = 10;
  static const int middleDip = 11;
  static const int middleTip = 12;
  static const int ringMcp = 13;
  static const int ringPip = 14;
  static const int ringDip = 15;
  static const int ringTip = 16;
  static const int pinkyMcp = 17;
  static const int pinkyPip = 18;
  static const int pinkyDip = 19;
  static const int pinkyTip = 20;
}
