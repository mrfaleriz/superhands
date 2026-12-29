import 'package:meta/meta.dart';

import 'gesture_config.dart';
import 'landmark.dart';

/// Raw pose classified from a single 21-landmark frame before temporal state rules.
enum HandPose {
  none,
  cursor,
  pinch,
  fist,
  twoFingers,
  threeFingers,
  openPalm,
  thumbsUp,
}

/// Detailed classification snapshot used by [GestureEngine] and diagnostics.
@immutable
class PoseClassification {
  const PoseClassification({
    required this.pose,
    required this.handSize,
    required this.pinchRatio,
    required this.extendedNonThumbIndices,
    required this.thumbExtended,
  });

  final HandPose pose;
  final double handSize;
  final double pinchRatio;
  final List<int> extendedNonThumbIndices;
  final bool thumbExtended;

  int? get activeCursorFingerTip =>
      extendedNonThumbIndices.isNotEmpty ? extendedNonThumbIndices.first : null;
}

/// Evaluates pose rules on 21 hand landmarks with fist checked strictly before pinch.
PoseClassification classifyPose(
  List<Landmark3D> landmarks,
  GestureConfig config, {
  required bool wasPinching,
}) {
  if (landmarks.length != 21) {
    return const PoseClassification(
      pose: HandPose.none,
      handSize: 0,
      pinchRatio: double.infinity,
      extendedNonThumbIndices: <int>[],
      thumbExtended: false,
    );
  }

  final wrist = landmarks[HandLandmarkIndex.wrist];
  final middleMcp = landmarks[HandLandmarkIndex.middleMcp];
  final handSize = wrist.distanceTo(middleMcp);
  if (handSize < config.minHandSize) {
    return const PoseClassification(
      pose: HandPose.none,
      handSize: 0,
      pinchRatio: double.infinity,
      extendedNonThumbIndices: <int>[],
      thumbExtended: false,
    );
  }

  final fingerPairs = <(int, int)>[
    (HandLandmarkIndex.indexTip, HandLandmarkIndex.indexPip),
    (HandLandmarkIndex.middleTip, HandLandmarkIndex.middlePip),
    (HandLandmarkIndex.ringTip, HandLandmarkIndex.ringPip),
    (HandLandmarkIndex.pinkyTip, HandLandmarkIndex.pinkyPip),
  ];

  final extendedNonThumb = <int>[];
  var sumTipToWrist = 0.0;
  for (final (int tipIdx, int pipIdx) in fingerPairs) {
    final tipDist = wrist.distanceTo(landmarks[tipIdx]);
    final pipDist = wrist.distanceTo(landmarks[pipIdx]);
    sumTipToWrist += tipDist;
    if (tipDist > pipDist + (config.fingerExtendedMargin * handSize)) {
      extendedNonThumb.add(tipIdx);
    }
  }

  final thumbTip = landmarks[HandLandmarkIndex.thumbTip];
  final thumbIp = landmarks[HandLandmarkIndex.thumbIp];
  final indexMcp = landmarks[HandLandmarkIndex.indexMcp];
  final thumbExtended =
      thumbTip.distanceTo(indexMcp) > thumbIp.distanceTo(indexMcp) + (config.fingerExtendedMargin * handSize);

  final avgTipToWristRatio = (sumTipToWrist / 4.0) / handSize;
  final indexTip = landmarks[HandLandmarkIndex.indexTip];
  final pinchRatio = thumbTip.distanceTo(indexTip) / handSize;

  // Priority rule: evaluate fist strictly BEFORE pinch so curled fingers never trigger clicks,
  // while requiring thumb NOT extended so thumbs-up never triggers Close.
  if (extendedNonThumb.isEmpty &&
      !thumbExtended &&
      avgTipToWristRatio <= config.fistMaxAvgTipToWristRatio) {
    return PoseClassification(
      pose: HandPose.fist,
      handSize: handSize,
      pinchRatio: pinchRatio,
      extendedNonThumbIndices: const <int>[],
      thumbExtended: false,
    );
  }

  // If the user explicitly points with middle, ring, or pinky only, do not let
  // the curled index finger resting near the thumb trigger a false pinch.
  final isNonIndexSinglePointer = extendedNonThumb.length == 1 &&
      extendedNonThumb.first != HandLandmarkIndex.indexTip;

  // Separate start and release thresholds prevent pinch chatter.
  final pinchThreshold =
      wasPinching ? config.pinchReleaseRatio : config.pinchStartRatio;
  if (!isNonIndexSinglePointer && pinchRatio <= pinchThreshold) {
    return PoseClassification(
      pose: HandPose.pinch,
      handSize: handSize,
      pinchRatio: pinchRatio,
      extendedNonThumbIndices: extendedNonThumb,
      thumbExtended: thumbExtended,
    );
  }

  if (extendedNonThumb.isEmpty && thumbExtended) {
    return PoseClassification(
      pose: HandPose.thumbsUp,
      handSize: handSize,
      pinchRatio: pinchRatio,
      extendedNonThumbIndices: const <int>[],
      thumbExtended: true,
    );
  }

  final pose = switch (extendedNonThumb.length) {
    1 => HandPose.cursor,
    2 => HandPose.twoFingers,
    3 => HandPose.threeFingers,
    4 => thumbExtended ? HandPose.openPalm : HandPose.none,
    _ => HandPose.none,
  };

  return PoseClassification(
    pose: pose,
    handSize: handSize,
    pinchRatio: pinchRatio,
    extendedNonThumbIndices: extendedNonThumb,
    thumbExtended: thumbExtended,
  );
}
