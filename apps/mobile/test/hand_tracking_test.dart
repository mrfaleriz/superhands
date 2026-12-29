import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_mobile/src/tracking/hand_landmark_frame.dart';
import 'package:superhands_mobile/src/tracking/hand_landmark_painter.dart';

void main() {
  test('HandLandmarkFrame.tryParse validates 21 landmarks and flags', () {
    final landmarks = List<List<double>>.generate(
      21,
      (i) => <double>[i / 20, 0.5, 0],
    );
    final frame = HandLandmarkFrame.tryParse(<String, Object>{
      'type': 'frame',
      'landmarks': landmarks,
      'handFound': true,
      'lowLight': true,
      'fps': 29.4,
      'frameWidth': 480,
      'frameHeight': 640,
      'isFrontCamera': true,
      'rotationDegrees': 270,
      'delegate': 'GPU',
      'timestampMs': 123456,
    });

    expect(frame, isNotNull);
    expect(frame!.handFound, isTrue);
    expect(frame.lowLight, isTrue);
    expect(frame.landmarks.length, 21);
    expect(frame.fps, closeTo(29.4, 0.001));
    expect(frame.delegate, 'GPU');
    expect(frame.frameWidth, 480);
    expect(frame.frameHeight, 640);
  });

  test('HandLandmarkFrame.tryParse ignores non-frame events and incomplete hands', () {
    expect(
      HandLandmarkFrame.tryParse(<String, Object>{'type': 'error', 'message': 'x'}),
      isNull,
    );
    final incomplete = HandLandmarkFrame.tryParse(<String, Object>{
      'type': 'frame',
      'landmarks': <List<double>>[<double>[0.1, 0.2, 0.0]],
      'handFound': true,
    });
    expect(incomplete?.handFound, isFalse);
  });

  test('projectLandmarkToCanvas applies FILL_CENTER crop accurately', () {
    // Frame is 480x640 (aspect 0.75) inside square 480x480 canvas:
    // scale = max(480/480, 480/640) = 1.0, centered Y offset = (480 - 640) / 2 = -80.
    final center = projectLandmarkToCanvas(
      point: const HandPoint(x: 0.5, y: 0.5, z: 0),
      frameWidth: 480,
      frameHeight: 640,
      canvasSize: const Size(480, 480),
    );
    expect(center.dx, closeTo(240, 0.01));
    expect(center.dy, closeTo(240, 0.01));

    final topEdge = projectLandmarkToCanvas(
      point: const HandPoint(x: 0.0, y: 0.0, z: 0),
      frameWidth: 480,
      frameHeight: 640,
      canvasSize: const Size(480, 480),
    );
    expect(topEdge.dx, closeTo(0, 0.01));
    expect(topEdge.dy, closeTo(-80, 0.01));
  });
}
