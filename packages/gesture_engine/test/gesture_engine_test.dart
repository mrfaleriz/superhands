import 'package:superhands_gesture_engine/gesture_engine.dart';
import 'package:test/test.dart';

/// Builds a realistic 21-point upright hand fixture with configurable finger extension.
List<Landmark3D> buildHandFixture({
  bool thumbOut = false,
  bool indexUp = false,
  bool middleUp = false,
  bool ringUp = false,
  bool pinkyUp = false,
  bool pinch = false,
  double offsetX = 0,
  double offsetY = 0,
  bool fistWithCloseThumb = false,
}) {
  Landmark3D pt(double x, double y) => Landmark3D(x + offsetX, y + offsetY);

  final lm = List<Landmark3D>.filled(21, pt(0.5, 0.5));
  lm[HandLandmarkIndex.wrist] = pt(0.50, 0.78);
  lm[HandLandmarkIndex.indexMcp] = pt(0.42, 0.58);
  lm[HandLandmarkIndex.middleMcp] = pt(0.50, 0.58);
  lm[HandLandmarkIndex.ringMcp] = pt(0.57, 0.59);
  lm[HandLandmarkIndex.pinkyMcp] = pt(0.64, 0.62);

  lm[HandLandmarkIndex.thumbCmc] = pt(0.41, 0.70);
  lm[HandLandmarkIndex.thumbMcp] = pt(0.36, 0.64);
  lm[HandLandmarkIndex.thumbIp] = pt(0.35, 0.58);
  if (pinch) {
    lm[HandLandmarkIndex.thumbTip] = pt(0.42, 0.42);
  } else if (fistWithCloseThumb) {
    lm[HandLandmarkIndex.thumbTip] = pt(0.43, 0.62);
  } else if (thumbOut) {
    lm[HandLandmarkIndex.thumbTip] = pt(0.24, 0.50);
  } else {
    lm[HandLandmarkIndex.thumbTip] = pt(0.44, 0.60);
  }

  lm[HandLandmarkIndex.indexPip] = pt(0.42, 0.47);
  lm[HandLandmarkIndex.indexDip] = pt(0.42, indexUp ? 0.36 : 0.56);
  if (pinch) {
    lm[HandLandmarkIndex.indexTip] = pt(0.43, 0.42);
  } else if (fistWithCloseThumb) {
    lm[HandLandmarkIndex.indexTip] = pt(0.43, 0.63);
  } else {
    lm[HandLandmarkIndex.indexTip] = pt(0.42, indexUp ? 0.28 : 0.63);
  }

  lm[HandLandmarkIndex.middlePip] = pt(0.50, 0.46);
  lm[HandLandmarkIndex.middleDip] = pt(0.50, middleUp ? 0.34 : 0.57);
  lm[HandLandmarkIndex.middleTip] = pt(0.50, middleUp ? 0.25 : 0.64);

  lm[HandLandmarkIndex.ringPip] = pt(0.57, 0.48);
  lm[HandLandmarkIndex.ringDip] = pt(0.57, ringUp ? 0.37 : 0.58);
  lm[HandLandmarkIndex.ringTip] = pt(0.57, ringUp ? 0.29 : 0.65);

  lm[HandLandmarkIndex.pinkyPip] = pt(0.64, 0.52);
  lm[HandLandmarkIndex.pinkyDip] = pt(0.64, pinkyUp ? 0.43 : 0.60);
  lm[HandLandmarkIndex.pinkyTip] = pt(0.64, pinkyUp ? 0.36 : 0.67);

  return lm;
}

void main() {
  test('moves cursor with any single non-thumb finger after stability frames', () {
    final fixtures = <List<Landmark3D> Function(double)>[
      (dx) => buildHandFixture(indexUp: true, offsetX: dx),
      (dx) => buildHandFixture(middleUp: true, offsetX: dx),
      (dx) => buildHandFixture(ringUp: true, offsetX: dx),
      (dx) => buildHandFixture(pinkyUp: true, offsetX: dx),
    ];

    for (final builder in fixtures) {
      final engine = GestureEngine();
      engine.processFrame(builder(0.00), timestampMs: 0);
      engine.processFrame(builder(0.00), timestampMs: 33);
      engine.processFrame(builder(0.00), timestampMs: 66);
      final moved = engine.processFrame(builder(0.05), timestampMs: 99);

      final moves = moved.events.whereType<CursorMoveEvent>().toList();
      expect(moves, isNotEmpty);
      expect(moves.first.dx, greaterThan(0));
      expect(moved.label, 'Move cursor');
    }
  });

  test('dead zone filters tiny hand jitter', () {
    final engine = GestureEngine();
    for (var i = 0; i < 4; i++) {
      engine.processFrame(buildHandFixture(indexUp: true), timestampMs: i * 33);
    }
    final tiny = engine.processFrame(
      buildHandFixture(indexUp: true, offsetX: 0.0005),
      timestampMs: 132,
    );
    expect(tiny.events.whereType<CursorMoveEvent>(), isEmpty);
  });

  test('checks fist strictly before pinch even when thumb touches curled index', () {
    final pose = classifyPose(
      buildHandFixture(fistWithCloseThumb: true),
      const GestureConfig(),
      wasPinching: false,
    );
    expect(pose.pose, HandPose.fist);
  });

  test('two fingers moving emits vertical and horizontal scroll events', () {
    final engine = GestureEngine();
    for (var i = 0; i < 3; i++) {
      engine.processFrame(
        buildHandFixture(indexUp: true, middleUp: true),
        timestampMs: i * 33,
      );
    }
    final moved = engine.processFrame(
      buildHandFixture(indexUp: true, middleUp: true, offsetX: 0.05, offsetY: -0.06),
      timestampMs: 99,
    );
    final scrolls = moved.events.whereType<ScrollEvent>().toList();
    expect(scrolls, hasLength(1));
    expect(scrolls.first.dx, greaterThan(0));
    expect(scrolls.first.dy, lessThan(0));
    expect(moved.label, 'Scroll');
  });

  test('single pinch waits 300ms then emits Click; double pinch emits PlayPause only', () {
    // Single pinch path
    final single = GestureEngine();
    for (var i = 0; i < 3; i++) {
      single.processFrame(buildHandFixture(pinch: true), timestampMs: i * 33);
    }
    for (var i = 0; i < 3; i++) {
      final out = single.processFrame(
        buildHandFixture(indexUp: true),
        timestampMs: 150 + (i * 33),
      );
      expect(out.events.whereType<ClickEvent>(), isEmpty);
    }
    final flushed = single.flushPendingEvents(600);
    expect(flushed.whereType<ClickEvent>(), hasLength(1));

    // Double pinch path (second pinch starts within 300ms of first release at t=216)
    final dbl = GestureEngine();
    for (var i = 0; i < 3; i++) {
      dbl.processFrame(buildHandFixture(pinch: true), timestampMs: i * 33);
    }
    for (var i = 0; i < 3; i++) {
      dbl.processFrame(buildHandFixture(indexUp: true), timestampMs: 150 + (i * 33));
    }
    for (var i = 0; i < 3; i++) {
      dbl.processFrame(buildHandFixture(pinch: true), timestampMs: 250 + (i * 33));
    }
    final allEvents = <GestureEvent>[];
    for (var i = 0; i < 3; i++) {
      final out = dbl.processFrame(
        buildHandFixture(indexUp: true),
        timestampMs: 360 + (i * 33),
      );
      allEvents.addAll(out.events);
    }
    expect(allEvents.whereType<PlayPauseEvent>(), hasLength(1));
    expect(allEvents.whereType<ClickEvent>(), isEmpty);
  });

  test('pinch held over 400 ms triggers drag start, move, and end', () {
    final engine = GestureEngine();
    for (var i = 0; i < 3; i++) {
      engine.processFrame(buildHandFixture(pinch: true), timestampMs: i * 33);
    }
    final dragStart = engine.processFrame(
      buildHandFixture(pinch: true),
      timestampMs: 520,
    );
    expect(dragStart.events.whereType<DragStartEvent>(), hasLength(1));
    expect(engine.isDragging, isTrue);

    engine.processFrame(
      buildHandFixture(pinch: true, offsetX: 0.02, offsetY: 0.01),
      timestampMs: 540,
    );
    final dragMove = engine.processFrame(
      buildHandFixture(pinch: true, offsetX: 0.10, offsetY: 0.05),
      timestampMs: 575,
    );
    final moves = dragMove.events.whereType<DragMoveEvent>().toList();
    expect(moves, hasLength(1));
    expect(moves.first.dx, greaterThan(0));
    expect(moves.first.dy, greaterThan(0));

    GestureOutput? drop;
    for (var i = 0; i < 3; i++) {
      drop = engine.processFrame(
        buildHandFixture(indexUp: true),
        timestampMs: 600 + (i * 33),
      );
    }
    expect(drop?.events.whereType<DragEndEvent>(), hasLength(1));
    expect(engine.isDragging, isFalse);
  });

  test('casual brief fist never triggers Close; 1s hold fires once until released', () {
    final engine = GestureEngine();
    for (var i = 0; i < 3; i++) {
      engine.processFrame(buildHandFixture(), timestampMs: i * 33);
    }
    // Brief hold (500ms) -> progress ~0.5, no Close event.
    final mid = engine.processFrame(buildHandFixture(), timestampMs: 566);
    expect(mid.holdProgress, closeTo(0.5, 0.05));
    expect(mid.events.whereType<CloseActiveEvent>(), isEmpty);

    // Reach 1000ms -> fires Close once.
    final fired = engine.processFrame(buildHandFixture(), timestampMs: 1100);
    expect(fired.events.whereType<CloseActiveEvent>(), hasLength(1));
    expect(fired.holdProgress, 1.0);

    // Continuing to hold does NOT fire a second Close.
    final heldLonger = engine.processFrame(buildHandFixture(), timestampMs: 2200);
    expect(heldLonger.events.whereType<CloseActiveEvent>(), isEmpty);

    // Release fist and hold 1s again -> fires again cleanly.
    for (var i = 0; i < 3; i++) {
      engine.processFrame(buildHandFixture(indexUp: true), timestampMs: 2300 + (i * 33));
    }
    for (var i = 0; i < 3; i++) {
      engine.processFrame(buildHandFixture(), timestampMs: 2500 + (i * 33));
    }
    final second = engine.processFrame(buildHandFixture(), timestampMs: 3600);
    expect(second.events.whereType<CloseActiveEvent>(), hasLength(1));
  });

  test('open palm held 2s pauses all control and resumes after release + 2s hold', () {
    final engine = GestureEngine();
    List<Landmark3D> palm() => buildHandFixture(
          thumbOut: true,
          indexUp: true,
          middleUp: true,
          ringUp: true,
          pinkyUp: true,
        );

    for (var i = 0; i < 3; i++) {
      engine.processFrame(palm(), timestampMs: i * 33);
    }
    final pausedOut = engine.processFrame(palm(), timestampMs: 2100);
    expect(pausedOut.events.whereType<ControlPauseEvent>(), hasLength(1));
    expect(engine.isPaused, isTrue);

    // While paused, cursor movement and close must do nothing.
    for (var i = 0; i < 4; i++) {
      final ignored = engine.processFrame(
        buildHandFixture(indexUp: true, offsetX: i * 0.05),
        timestampMs: 2200 + (i * 33),
      );
      expect(ignored.events, isEmpty);
      expect(ignored.isPaused, isTrue);
    }

    // Hold open palm 2s again to resume.
    for (var i = 0; i < 3; i++) {
      engine.processFrame(palm(), timestampMs: 2500 + (i * 33));
    }
    final resumedOut = engine.processFrame(palm(), timestampMs: 4600);
    expect(resumedOut.events.whereType<ControlResumeEvent>(), hasLength(1));
    expect(engine.isPaused, isFalse);
  });

  test('losing hand while dragging emits DragEnd and SafetyRelease', () {
    final engine = GestureEngine();
    for (var i = 0; i < 3; i++) {
      engine.processFrame(buildHandFixture(pinch: true), timestampMs: i * 33);
    }
    engine.processFrame(buildHandFixture(pinch: true), timestampMs: 520);
    expect(engine.isDragging, isTrue);

    final lost = engine.processFrame(null, timestampMs: 560);
    expect(lost.label, 'No hand');
    expect(lost.events.whereType<DragEndEvent>(), hasLength(1));
    expect(lost.events.whereType<SafetyReleaseEvent>(), hasLength(1));
    expect(engine.isDragging, isFalse);
  });

  test('pinch hysteresis holds pinch between start and release ratios', () {
    const cfg = GestureConfig();
    final midPinch = buildHandFixture(indexUp: true);
    midPinch[HandLandmarkIndex.thumbTip] = const Landmark3D(0.42, 0.37);
    midPinch[HandLandmarkIndex.indexTip] = const Landmark3D(0.42, 0.28);

    expect(classifyPose(midPinch, cfg, wasPinching: false).pose, isNot(HandPose.pinch));
    expect(classifyPose(midPinch, cfg, wasPinching: true).pose, HandPose.pinch);
  });

  test('YouTube three fingers controls volume and 10s seek only in YouTube mode', () {
    List<Landmark3D> three({double dx = 0, double dy = 0}) => buildHandFixture(
          indexUp: true,
          middleUp: true,
          ringUp: true,
          offsetX: dx,
          offsetY: dy,
        );

    final engine = GestureEngine();
    for (var i = 0; i < 4; i++) {
      final out = engine.processFrame(
        three(dy: -0.10 * i),
        timestampMs: i * 50,
        youtubeMode: false,
      );
      expect(out.events, isEmpty);
    }

    // Active YouTube mode: swipe up -> volume up, swipe right -> seek +10s.
    final yt = GestureEngine();
    for (var i = 0; i < 3; i++) {
      yt.processFrame(three(), timestampMs: i * 33, youtubeMode: true);
    }
    final volUp = yt.processFrame(
      three(dy: -0.14),
      timestampMs: 220,
      youtubeMode: true,
    );
    expect(volUp.events.whereType<YtVolumeEvent>().single.delta, 1);

    final seekFwd = yt.processFrame(
      three(dx: 0.22, dy: -0.14),
      timestampMs: 950,
      youtubeMode: true,
    );
    expect(seekFwd.events.whereType<YtSeekEvent>().single.seconds, 10);
  });

  test('YouTube thumbs up held 1s triggers fullscreen once in YouTube mode only', () {
    List<Landmark3D> thumb() => buildHandFixture(thumbOut: true);

    final outside = GestureEngine();
    for (var i = 0; i < 3; i++) {
      outside.processFrame(thumb(), timestampMs: i * 33, youtubeMode: false);
    }
    expect(
      outside.processFrame(thumb(), timestampMs: 1200, youtubeMode: false).events,
      isEmpty,
    );

    final yt = GestureEngine();
    for (var i = 0; i < 3; i++) {
      yt.processFrame(thumb(), timestampMs: i * 33, youtubeMode: true);
    }
    final fs = yt.processFrame(thumb(), timestampMs: 1120, youtubeMode: true);
    expect(fs.events.whereType<YtFullscreenEvent>(), hasLength(1));
    expect(
      yt.processFrame(thumb(), timestampMs: 2300, youtubeMode: true).events,
      isEmpty,
    );
  });
}
