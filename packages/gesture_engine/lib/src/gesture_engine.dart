import 'dart:math' as math;

import 'gesture_action.dart';
import 'gesture_config.dart';
import 'hand_pose.dart';
import 'landmark.dart';
import 'one_euro_filter.dart';

/// Stateful pure Dart gesture engine translating 21-landmark frames into control events.
///
/// Supports:
/// - one-finger (non-thumb) cursor movement with One Euro smoothing & dead zone
/// - two-finger vertical and horizontal scroll
/// - pinch click, double-pinch Play / Pause (`<= 300 ms`), pinch-hold drag (`> 400 ms`)
/// - fist-before-pinch priority check & fist held `1 s` -> Close (release to re-arm)
/// - open palm (5 fingers) held `2 s` -> Pause / Resume (release to re-arm)
/// - YouTube mode: three-finger volume up/down & seek left/right (`J`/`L`), thumbs up `1 s` fullscreen (`F`)
/// - safety release on hand loss, reset, or pause
class GestureEngine {
  GestureEngine({
    this.config = const GestureConfig(),
  })  : _pointerFilter = OneEuroFilter2D(
          minCutoff: config.oneEuroMinCutoff,
          beta: config.oneEuroBeta,
          dCutoff: config.oneEuroDCutoff,
        ),
        _scrollFilter = OneEuroFilter2D(
          minCutoff: config.oneEuroMinCutoff,
          beta: config.oneEuroBeta,
          dCutoff: config.oneEuroDCutoff,
        ),
        _threeFingerFilter = OneEuroFilter2D(
          minCutoff: config.oneEuroMinCutoff,
          beta: config.oneEuroBeta,
          dCutoff: config.oneEuroDCutoff,
        );

  final GestureConfig config;
  final OneEuroFilter2D _pointerFilter;
  final OneEuroFilter2D _scrollFilter;
  final OneEuroFilter2D _threeFingerFilter;

  HandPose _candidatePose = HandPose.none;
  int _candidateFrames = 0;
  HandPose _stablePose = HandPose.none;

  int? _activeCursorFinger;
  (double, double)? _lastFilteredPointer;
  (double, double)? _lastFilteredScroll;
  (double, double)? _threeFingerAnchor;
  int _lastYtVolumeAtMs = -10000;
  int _lastYtSeekAtMs = -10000;

  bool _isPinching = false;
  int? _pinchStartedAtMs;
  bool _isDragging = false;

  int? _pendingClickExpiresAtMs;
  bool _secondPinchInDoubleWindow = false;

  int? _fistHoldStartedAtMs;
  bool _fistFired = false;

  int? _palmHoldStartedAtMs;
  bool _palmFired = false;
  bool _isPaused = false;

  int? _thumbsUpHoldStartedAtMs;
  bool _thumbsUpFired = false;

  String _transientLabel = 'Ready';
  int? _transientLabelUntilMs;

  bool get isDragging => _isDragging;
  bool get isPinching => _isPinching;
  bool get isPaused => _isPaused;
  bool get hasPendingClick => _pendingClickExpiresAtMs != null;

  /// Updates pause state (used when the desktop sends `Ctrl+Alt+S` stop status).
  List<GestureEvent> setPaused(bool paused) {
    if (_isPaused == paused) {
      return const <GestureEvent>[];
    }
    _isPaused = paused;
    final events = <GestureEvent>[];
    if (paused && _isDragging) {
      events.add(const DragEndEvent());
      events.add(const SafetyReleaseEvent());
    }
    _pendingClickExpiresAtMs = null;
    _secondPinchInDoubleWindow = false;
    _isPinching = false;
    _pinchStartedAtMs = null;
    _isDragging = false;
    _fistHoldStartedAtMs = null;
    _fistFired = false;
    _thumbsUpHoldStartedAtMs = null;
    _thumbsUpFired = false;
    _resetMotionFilters();
    return events;
  }

  /// Flushes a deferred single-click once the double-pinch window has elapsed.
  List<GestureEvent> flushPendingEvents(int timestampMs) {
    final expires = _pendingClickExpiresAtMs;
    if (expires != null && timestampMs >= expires && !_isPinching) {
      _pendingClickExpiresAtMs = null;
      _setTransientLabel('Click', timestampMs);
      return const <GestureEvent>[ClickEvent()];
    }
    return const <GestureEvent>[];
  }

  /// Clears tracking state and returns a safety release event if dragging was active.
  List<GestureEvent> reset() {
    final events = <GestureEvent>[];
    if (_isDragging) {
      events.add(const DragEndEvent());
      events.add(const SafetyReleaseEvent());
    }
    _clearTrackingState(keepPaused: _isPaused);
    return events;
  }

  GestureOutput processFrame(
    List<Landmark3D>? landmarks, {
    required int timestampMs,
    double sensitivity = 1.0,
    double scrollSpeed = 1.0,
    bool youtubeMode = false,
  }) {
    final events = <GestureEvent>[];
    events.addAll(flushPendingEvents(timestampMs));

    if (landmarks == null || landmarks.length != 21) {
      if (_isDragging) {
        events.add(const DragEndEvent());
        events.add(const SafetyReleaseEvent());
      }
      _clearTrackingState(keepPaused: _isPaused);
      return GestureOutput(
        pose: HandPose.none,
        label: _isPaused ? 'Paused · No hand' : 'No hand',
        isPinching: false,
        isDragging: false,
        isCursorFrozen: false,
        isPaused: _isPaused,
        events: events,
      );
    }

    final classification = classifyPose(
      landmarks,
      config,
      wasPinching: _isPinching,
    );

    if (classification.pose == _candidatePose) {
      _candidateFrames++;
    } else {
      _candidatePose = classification.pose;
      _candidateFrames = 1;
    }

    if (_candidateFrames >= config.stabilityFrames) {
      _stablePose = _candidatePose;
    }

    // Open palm (5 fingers) hold toggles pause/resume in both active and paused modes.
    var holdProgress = 0.0;
    String? holdLabel;
    if (_stablePose == HandPose.openPalm) {
      _palmHoldStartedAtMs ??= timestampMs;
      if (!_palmFired) {
        final elapsed = timestampMs - _palmHoldStartedAtMs!;
        holdProgress = (elapsed / config.openPalmHoldMs).clamp(0.0, 1.0);
        holdLabel = _isPaused ? 'Hold to resume' : 'Hold to pause';
        if (elapsed >= config.openPalmHoldMs) {
          _palmFired = true;
          final nextPaused = !_isPaused;
          events.addAll(setPaused(nextPaused));
          if (nextPaused) {
            events.add(const ControlPauseEvent());
            _setTransientLabel('Paused', timestampMs);
          } else {
            events.add(const ControlResumeEvent());
            _setTransientLabel('Resumed', timestampMs);
          }
          holdProgress = 1.0;
        }
      }
    } else {
      _palmHoldStartedAtMs = null;
      _palmFired = false;
    }

    if (_isPaused) {
      return GestureOutput(
        pose: _stablePose,
        label: holdLabel ?? 'Paused — hold open palm to resume',
        isPinching: false,
        isDragging: false,
        isCursorFrozen: false,
        isPaused: true,
        holdProgress: holdProgress,
        holdLabel: holdLabel,
        events: events,
      );
    }

    // Fist held 1s -> Close (fires once; requires hand release before firing again).
    if (_stablePose == HandPose.fist) {
      _fistHoldStartedAtMs ??= timestampMs;
      if (!_fistFired) {
        final elapsed = timestampMs - _fistHoldStartedAtMs!;
        holdProgress = (elapsed / config.fistHoldMs).clamp(0.0, 1.0);
        holdLabel = 'Hold to close';
        if (elapsed >= config.fistHoldMs) {
          _fistFired = true;
          events.add(const CloseActiveEvent());
          _setTransientLabel('Close sent', timestampMs);
          holdProgress = 1.0;
        }
      }
    } else {
      _fistHoldStartedAtMs = null;
      _fistFired = false;
    }

    // Thumbs up held 1s (YouTube mode only) -> toggle fullscreen (`F` key).
    if (youtubeMode && _stablePose == HandPose.thumbsUp) {
      _thumbsUpHoldStartedAtMs ??= timestampMs;
      if (!_thumbsUpFired) {
        final elapsed = timestampMs - _thumbsUpHoldStartedAtMs!;
        holdProgress = (elapsed / config.thumbsUpHoldMs).clamp(0.0, 1.0);
        holdLabel = 'Hold for fullscreen';
        if (elapsed >= config.thumbsUpHoldMs) {
          _thumbsUpFired = true;
          events.add(const YtFullscreenEvent());
          _setTransientLabel('Fullscreen', timestampMs);
          holdProgress = 1.0;
        }
      }
    } else {
      _thumbsUpHoldStartedAtMs = null;
      _thumbsUpFired = false;
    }

    // Pinch state machine: single click (deferred 300ms), double pinch Play/Pause, drag (> 400ms).
    final isStablePinch = _stablePose == HandPose.pinch;
    if (isStablePinch && !_isPinching) {
      _isPinching = true;
      _pinchStartedAtMs = timestampMs;
      final pending = _pendingClickExpiresAtMs;
      if (pending != null && timestampMs <= pending) {
        _pendingClickExpiresAtMs = null;
        _secondPinchInDoubleWindow = true;
      } else {
        _secondPinchInDoubleWindow = false;
      }
      _resetMotionFilters();
    } else if (isStablePinch && _isPinching) {
      final started = _pinchStartedAtMs ?? timestampMs;
      if (!_isDragging && (timestampMs - started) >= config.dragHoldMs) {
        _isDragging = true;
        _secondPinchInDoubleWindow = false;
        events.add(const DragStartEvent());
        _resetMotionFilters();
      }
    } else if (!isStablePinch && _isPinching) {
      if (_isDragging) {
        _isDragging = false;
        events.add(const DragEndEvent());
        _setTransientLabel('Dropped', timestampMs);
      } else if (_secondPinchInDoubleWindow) {
        _secondPinchInDoubleWindow = false;
        events.add(const PlayPauseEvent());
        _setTransientLabel('Play / Pause', timestampMs);
      } else {
        _pendingClickExpiresAtMs = timestampMs + config.doublePinchWindowMs;
      }
      _isPinching = false;
      _pinchStartedAtMs = null;
      _resetMotionFilters();
    }

    final isNonIndexPointer = _stablePose == HandPose.cursor &&
        classification.activeCursorFingerTip != null &&
        classification.activeCursorFingerTip != HandLandmarkIndex.indexTip;

    final isCursorFrozen =
        !_isDragging &&
        !isNonIndexPointer &&
        (_isPinching || classification.pinchRatio <= config.pinchFreezeRatio) &&
        _stablePose != HandPose.fist;

    final clampedSensitivity = sensitivity.clamp(0.4, 2.5);
    final clampedScroll = scrollSpeed.clamp(0.4, 2.5);

    if (_isDragging) {
      _lastFilteredScroll = null;
      _scrollFilter.reset();
      _threeFingerAnchor = null;
      _threeFingerFilter.reset();
      final anchor = _midpoint(
        landmarks[HandLandmarkIndex.thumbTip],
        landmarks[HandLandmarkIndex.indexTip],
      );
      final delta = _computeSmoothedDelta(
        filter: _pointerFilter,
        previous: _lastFilteredPointer,
        savePrevious: (v) => _lastFilteredPointer = v,
        rawX: anchor.x,
        rawY: anchor.y,
        timestampMs: timestampMs,
        deadZone: config.cursorDeadZone,
        gain: config.cursorBaseGain * clampedSensitivity,
      );
      if (delta != null) {
        events.add(DragMoveEvent(dx: delta.$1, dy: delta.$2));
      }
    } else if (_stablePose == HandPose.threeFingers &&
        youtubeMode &&
        classification.extendedNonThumbIndices.length == 3) {
      _activeCursorFinger = null;
      _lastFilteredPointer = null;
      _lastFilteredScroll = null;
      _pointerFilter.reset();
      _scrollFilter.reset();
      _processThreeFingerYouTube(
        landmarks: landmarks,
        indices: classification.extendedNonThumbIndices,
        timestampMs: timestampMs,
        events: events,
      );
    } else if (_stablePose == HandPose.twoFingers &&
        classification.extendedNonThumbIndices.length == 2) {
      _activeCursorFinger = null;
      _lastFilteredPointer = null;
      _threeFingerAnchor = null;
      _pointerFilter.reset();
      _threeFingerFilter.reset();
      final a = landmarks[classification.extendedNonThumbIndices[0]];
      final b = landmarks[classification.extendedNonThumbIndices[1]];
      final anchor = _midpoint(a, b);
      final delta = _computeSmoothedDelta(
        filter: _scrollFilter,
        previous: _lastFilteredScroll,
        savePrevious: (v) => _lastFilteredScroll = v,
        rawX: anchor.x,
        rawY: anchor.y,
        timestampMs: timestampMs,
        deadZone: config.scrollDeadZone,
        gain: config.scrollBaseGain * clampedScroll,
      );
      if (delta != null) {
        events.add(ScrollEvent(dx: delta.$1, dy: delta.$2));
      }
    } else if (_stablePose == HandPose.cursor && !isCursorFrozen) {
      _lastFilteredScroll = null;
      _threeFingerAnchor = null;
      _scrollFilter.reset();
      _threeFingerFilter.reset();
      final tipIndex = classification.activeCursorFingerTip;
      if (tipIndex != null) {
        if (_activeCursorFinger != tipIndex) {
          _activeCursorFinger = tipIndex;
          _lastFilteredPointer = null;
          _pointerFilter.reset();
        }
        final tip = landmarks[tipIndex];
        final delta = _computeSmoothedDelta(
          filter: _pointerFilter,
          previous: _lastFilteredPointer,
          savePrevious: (v) => _lastFilteredPointer = v,
          rawX: tip.x,
          rawY: tip.y,
          timestampMs: timestampMs,
          deadZone: config.cursorDeadZone,
          gain: config.cursorBaseGain * clampedSensitivity,
        );
        if (delta != null) {
          events.add(CursorMoveEvent(dx: delta.$1, dy: delta.$2));
        }
      }
    } else {
      _activeCursorFinger = null;
      _resetMotionFilters();
    }

    final label = _resolveLabel(
      timestampMs: timestampMs,
      isCursorFrozen: isCursorFrozen,
      holdLabel: holdLabel,
      youtubeMode: youtubeMode,
    );

    return GestureOutput(
      pose: _stablePose,
      label: label,
      isPinching: _isPinching,
      isDragging: _isDragging,
      isCursorFrozen: isCursorFrozen,
      isPaused: _isPaused,
      holdProgress: holdProgress,
      holdLabel: holdLabel,
      events: events,
    );
  }

  void _processThreeFingerYouTube({
    required List<Landmark3D> landmarks,
    required List<int> indices,
    required int timestampMs,
    required List<GestureEvent> events,
  }) {
    final avgX = (landmarks[indices[0]].x +
            landmarks[indices[1]].x +
            landmarks[indices[2]].x) /
        3.0;
    final avgY = (landmarks[indices[0]].y +
            landmarks[indices[1]].y +
            landmarks[indices[2]].y) /
        3.0;

    final filtered = _threeFingerFilter.filter(avgX, avgY, timestampMs);
    final anchor = _threeFingerAnchor;
    if (anchor == null) {
      _threeFingerAnchor = filtered;
      return;
    }

    final dx = filtered.$1 - anchor.$1;
    final dy = filtered.$2 - anchor.$2;

    if (dy.abs() >= dx.abs() && dy.abs() >= config.threeFingerVolumeStep) {
      if (timestampMs - _lastYtVolumeAtMs >= config.ytVolumeCooldownMs) {
        final up = dy < 0;
        events.add(YtVolumeEvent(delta: up ? 1 : -1));
        _setTransientLabel(up ? 'Volume up' : 'Volume down', timestampMs);
        _lastYtVolumeAtMs = timestampMs;
        _threeFingerAnchor = filtered;
      }
    } else if (dx.abs() > dy.abs() && dx.abs() >= config.threeFingerSeekStep) {
      if (timestampMs - _lastYtSeekAtMs >= config.ytSeekCooldownMs) {
        final forward = dx > 0;
        events.add(YtSeekEvent(seconds: forward ? 10 : -10));
        _setTransientLabel(forward ? 'Seek +10s' : 'Seek -10s', timestampMs);
        _lastYtSeekAtMs = timestampMs;
        _threeFingerAnchor = filtered;
      }
    }
  }

  (double, double)? _computeSmoothedDelta({
    required OneEuroFilter2D filter,
    required (double, double)? previous,
    required void Function((double, double)) savePrevious,
    required double rawX,
    required double rawY,
    required int timestampMs,
    required double deadZone,
    required double gain,
  }) {
    final filtered = filter.filter(rawX, rawY, timestampMs);
    savePrevious(filtered);
    if (previous == null) {
      return null;
    }

    final dxNorm = filtered.$1 - previous.$1;
    final dyNorm = filtered.$2 - previous.$2;
    final distance = math.sqrt((dxNorm * dxNorm) + (dyNorm * dyNorm));
    if (distance < deadZone) {
      return null;
    }

    return (dxNorm * gain, dyNorm * gain);
  }

  void _setTransientLabel(String label, int nowMs) {
    _transientLabel = label;
    _transientLabelUntilMs = nowMs + 450;
  }

  String _resolveLabel({
    required int timestampMs,
    required bool isCursorFrozen,
    required String? holdLabel,
    required bool youtubeMode,
  }) {
    final until = _transientLabelUntilMs;
    if (until != null && timestampMs <= until) {
      return _transientLabel;
    }
    if (holdLabel != null) {
      return holdLabel;
    }
    if (_isDragging) {
      return 'Dragging';
    }
    if (_isPinching) {
      return 'Pinch';
    }
    if (isCursorFrozen) {
      return 'Pinch forming';
    }
    return switch (_stablePose) {
      HandPose.cursor => 'Move cursor',
      HandPose.fist => _fistFired ? 'Release fist' : 'Fist',
      HandPose.twoFingers => 'Scroll',
      HandPose.threeFingers =>
        youtubeMode ? 'Vol / Seek' : 'Three fingers (YouTube only)',
      HandPose.openPalm => _palmFired ? 'Release palm' : 'Open palm',
      HandPose.thumbsUp => youtubeMode
          ? (_thumbsUpFired ? 'Release thumb' : 'Thumbs up')
          : 'Thumbs up (YouTube only)',
      HandPose.pinch => 'Pinch',
      HandPose.none => 'Tracking hand',
    };
  }

  Landmark3D _midpoint(Landmark3D a, Landmark3D b) {
    return Landmark3D((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0);
  }

  void _resetMotionFilters() {
    _lastFilteredPointer = null;
    _lastFilteredScroll = null;
    _threeFingerAnchor = null;
    _pointerFilter.reset();
    _scrollFilter.reset();
    _threeFingerFilter.reset();
  }

  void _clearTrackingState({required bool keepPaused}) {
    _candidatePose = HandPose.none;
    _candidateFrames = 0;
    _stablePose = HandPose.none;
    _activeCursorFinger = null;
    _isPinching = false;
    _pinchStartedAtMs = null;
    _isDragging = false;
    _pendingClickExpiresAtMs = null;
    _secondPinchInDoubleWindow = false;
    _fistHoldStartedAtMs = null;
    _fistFired = false;
    _palmHoldStartedAtMs = null;
    _palmFired = false;
    _thumbsUpHoldStartedAtMs = null;
    _thumbsUpFired = false;
    _isPaused = keepPaused;
    _transientLabelUntilMs = null;
    _resetMotionFilters();
  }
}
