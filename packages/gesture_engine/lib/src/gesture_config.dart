import 'package:meta/meta.dart';

/// Single source of truth for all gesture thresholds, smoothing, and timing constants.
@immutable
class GestureConfig {
  const GestureConfig({
    this.stabilityFrames = 3,
    this.oneEuroMinCutoff = 1.4,
    this.oneEuroBeta = 0.08,
    this.oneEuroDCutoff = 1.0,
    this.cursorDeadZone = 0.0025,
    this.cursorBaseGain = 1800,
    this.scrollDeadZone = 0.004,
    this.scrollBaseGain = 1400,
    this.pinchStartRatio = 0.38,
    this.pinchReleaseRatio = 0.52,
    this.pinchFreezeRatio = 0.62,
    this.dragHoldMs = 400,
    this.doublePinchWindowMs = 300,
    this.fistHoldMs = 1000,
    this.openPalmHoldMs = 2000,
    this.thumbsUpHoldMs = 1000,
    this.threeFingerVolumeStep = 0.04,
    this.threeFingerSeekStep = 0.08,
    this.ytVolumeCooldownMs = 140,
    this.ytSeekCooldownMs = 650,
    this.fingerExtendedMargin = 0.04,
    this.fistMaxAvgTipToWristRatio = 1.35,
    this.minHandSize = 0.04,
  });

  /// Consecutive frames a pose must remain stable before taking effect.
  final int stabilityFrames;

  /// One Euro filter baseline cutoff frequency (Hz). Lower = smoother when still.
  final double oneEuroMinCutoff;

  /// One Euro filter speed coefficient. Higher = less lag on fast moves.
  final double oneEuroBeta;

  /// One Euro derivative cutoff frequency (Hz).
  final double oneEuroDCutoff;

  /// Normalized relative movement dead zone applied after smoothing.
  final double cursorDeadZone;

  /// Virtual desktop pixels moved per normalized screen-width delta at sensitivity 1.0.
  final double cursorBaseGain;

  /// Normalized movement dead zone for two-finger scrolling.
  final double scrollDeadZone;

  /// Scroll wheel units emitted per normalized screen delta at scrollSpeed 1.0.
  final double scrollBaseGain;

  /// Thumb-index distance divided by hand size (`wrist -> middle_mcp`) to enter pinch.
  final double pinchStartRatio;

  /// Thumb-index distance divided by hand size to exit pinch (hysteresis).
  final double pinchReleaseRatio;

  /// Distance ratio below which cursor freezes so pinch clicks land accurately.
  final double pinchFreezeRatio;

  /// Pinch hold duration (ms) after which a pinch becomes drag.
  final int dragHoldMs;

  /// Window (ms) between two pinches to trigger Play / Pause.
  final int doublePinchWindowMs;

  /// Duration (ms) a fist must be held to trigger Close.
  final int fistHoldMs;

  /// Duration (ms) an open palm (5 fingers) must be held to toggle Pause / Resume.
  final int openPalmHoldMs;

  /// Duration (ms) a thumbs-up must be held in YouTube mode to toggle fullscreen.
  final int thumbsUpHoldMs;

  /// Normalized vertical three-finger movement required per volume step in YouTube mode.
  final double threeFingerVolumeStep;

  /// Normalized horizontal three-finger swipe required per 10s seek in YouTube mode.
  final double threeFingerSeekStep;

  /// Minimum cooldown (ms) between consecutive YouTube volume key steps.
  final int ytVolumeCooldownMs;

  /// Minimum cooldown (ms) between consecutive YouTube 10s seek shortcuts.
  final int ytSeekCooldownMs;

  /// Scale-invariant margin requiring fingertip to sit farther from wrist than PIP joint.
  final double fingerExtendedMargin;

  /// Maximum average fingertip-to-wrist ratio (vs hand size) allowed for a fist.
  final double fistMaxAvgTipToWristRatio;

  /// Minimum valid palm size (`wrist -> middle_mcp`) to reject noisy detections.
  final double minHandSize;
}
