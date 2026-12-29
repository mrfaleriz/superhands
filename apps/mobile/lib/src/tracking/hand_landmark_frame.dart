import 'package:flutter/foundation.dart';

/// Normalized 3D MediaPipe hand landmark point in upright, preview-matched space.
@immutable
class HandPoint {
  const HandPoint({
    required this.x,
    required this.y,
    required this.z,
  });

  final double x;
  final double y;
  final double z;
}

/// Canonical MediaPipe 21-landmark hand skeleton edges for overlay rendering.
const List<(int, int)> kHandConnections = <(int, int)>[
  // Thumb
  (0, 1), (1, 2), (2, 3), (3, 4),
  // Index finger
  (0, 5), (5, 6), (6, 7), (7, 8),
  // Middle finger
  (0, 9), (9, 10), (10, 11), (11, 12),
  // Ring finger
  (0, 13), (13, 14), (14, 15), (15, 16),
  // Pinky
  (0, 17), (17, 18), (18, 19), (19, 20),
  // Palm bridge
  (5, 9), (9, 13), (13, 17),
];

/// Single tracking update emitted from the native Kotlin CameraX + MediaPipe bridge.
@immutable
class HandLandmarkFrame {
  const HandLandmarkFrame({
    required this.landmarks,
    required this.handFound,
    required this.lowLight,
    required this.fps,
    required this.frameWidth,
    required this.frameHeight,
    required this.isFrontCamera,
    required this.rotationDegrees,
    required this.delegate,
    required this.timestampMs,
  });

  final List<HandPoint> landmarks;
  final bool handFound;
  final bool lowLight;
  final double fps;
  final int frameWidth;
  final int frameHeight;
  final bool isFrontCamera;
  final int rotationDegrees;
  final String delegate;
  final int timestampMs;

  static HandLandmarkFrame? tryParse(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    if (raw['type'] != 'frame') {
      return null;
    }

    final rawLandmarks = raw['landmarks'];
    final points = <HandPoint>[];
    if (rawLandmarks is List) {
      for (final item in rawLandmarks) {
        if (item is List && item.length >= 3) {
          final x = item[0];
          final y = item[1];
          final z = item[2];
          if (x is num && y is num && z is num) {
            points.add(
              HandPoint(
                x: x.toDouble(),
                y: y.toDouble(),
                z: z.toDouble(),
              ),
            );
          }
        }
      }
    }

    final rawFps = raw['fps'];
    final rawWidth = raw['frameWidth'];
    final rawHeight = raw['frameHeight'];
    final rawRotation = raw['rotationDegrees'];
    final rawDelegate = raw['delegate'];
    final rawTs = raw['timestampMs'];

    return HandLandmarkFrame(
      landmarks: List<HandPoint>.unmodifiable(points),
      handFound: raw['handFound'] == true && points.length == 21,
      lowLight: raw['lowLight'] == true,
      fps: rawFps is num ? rawFps.toDouble() : 0,
      frameWidth: rawWidth is int ? rawWidth : 0,
      frameHeight: rawHeight is int ? rawHeight : 0,
      isFrontCamera: raw['isFrontCamera'] != false,
      rotationDegrees: rawRotation is int ? rawRotation : 0,
      delegate: rawDelegate is String ? rawDelegate : 'CPU',
      timestampMs: rawTs is int ? rawTs : 0,
    );
  }
}
