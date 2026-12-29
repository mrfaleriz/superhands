import 'package:meta/meta.dart';

import 'hand_pose.dart';

/// Base class for control events produced by the pure Dart gesture engine.
sealed class GestureEvent {
  const GestureEvent();
}

final class CursorMoveEvent extends GestureEvent {
  const CursorMoveEvent({required this.dx, required this.dy});

  final double dx;
  final double dy;
}

final class ClickEvent extends GestureEvent {
  const ClickEvent();
}

final class DragStartEvent extends GestureEvent {
  const DragStartEvent();
}

final class DragMoveEvent extends GestureEvent {
  const DragMoveEvent({required this.dx, required this.dy});

  final double dx;
  final double dy;
}

final class DragEndEvent extends GestureEvent {
  const DragEndEvent();
}

final class ScrollEvent extends GestureEvent {
  const ScrollEvent({required this.dx, required this.dy});

  final double dx;
  final double dy;
}

final class PlayPauseEvent extends GestureEvent {
  const PlayPauseEvent();
}

final class CloseActiveEvent extends GestureEvent {
  const CloseActiveEvent();
}

final class ControlPauseEvent extends GestureEvent {
  const ControlPauseEvent();
}

final class ControlResumeEvent extends GestureEvent {
  const ControlResumeEvent();
}

final class YtVolumeEvent extends GestureEvent {
  const YtVolumeEvent({required this.delta});

  /// `+1` for volume up, `-1` for volume down.
  final int delta;
}

final class YtSeekEvent extends GestureEvent {
  const YtSeekEvent({required this.seconds});

  /// `+10` for forward (`L`), `-10` for back (`J`).
  final int seconds;
}

final class YtFullscreenEvent extends GestureEvent {
  const YtFullscreenEvent();
}

final class SafetyReleaseEvent extends GestureEvent {
  const SafetyReleaseEvent();
}

/// Output returned for each processed landmark frame.
@immutable
class GestureOutput {
  const GestureOutput({
    required this.pose,
    required this.label,
    required this.isPinching,
    required this.isDragging,
    required this.isCursorFrozen,
    required this.isPaused,
    required this.events,
    this.holdProgress = 0,
    this.holdLabel,
  });

  final HandPose pose;
  final String label;
  final bool isPinching;
  final bool isDragging;
  final bool isCursorFrozen;
  final bool isPaused;

  /// Normalized `0.0..1.0` hold ring progress for fist / open palm (and Phase 5 thumbs up).
  final double holdProgress;

  /// Optional human-readable label for the active hold progress ring.
  final String? holdLabel;

  final List<GestureEvent> events;
}
