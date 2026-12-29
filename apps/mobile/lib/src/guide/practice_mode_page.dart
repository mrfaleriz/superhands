import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:superhands_gesture_engine/gesture_engine.dart';
import 'package:superhands_theme/superhands_theme.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../settings/control_settings_store.dart';
import '../tracking/hand_landmark_frame.dart';
import '../tracking/hand_landmark_painter.dart';
import '../tracking/hand_tracking_service.dart';
import 'gesture_guide_data.dart';

/// Purely local helper matching a [GestureOutput] to a Practice mode target card.
bool matchesPracticeTarget(GestureGuideId target, GestureOutput output) {
  return switch (target) {
    GestureGuideId.cursorMove =>
      output.events.any((e) => e is CursorMoveEvent),
    GestureGuideId.scroll => output.events.any((e) => e is ScrollEvent),
    GestureGuideId.click => output.events.any((e) => e is ClickEvent),
    GestureGuideId.drag =>
      output.isDragging || output.events.any((e) => e is DragStartEvent),
    GestureGuideId.doublePinch =>
      output.events.any((e) => e is PlayPauseEvent),
    GestureGuideId.closeFist =>
      output.events.any((e) => e is CloseActiveEvent),
    GestureGuideId.openPalmPause =>
      output.events.any((e) => e is ControlPauseEvent || e is ControlResumeEvent),
    GestureGuideId.ytVolume => output.events.any((e) => e is YtVolumeEvent),
    GestureGuideId.ytSeek => output.events.any((e) => e is YtSeekEvent),
    GestureGuideId.ytFullscreen =>
      output.events.any((e) => e is YtFullscreenEvent),
  };
}

/// Offline practice arena — shows a tick when each gesture is right and sends NOTHING to the PC.
class PracticeModePage extends StatefulWidget {
  const PracticeModePage({super.key});

  @override
  State<PracticeModePage> createState() => _PracticeModePageState();
}

class _PracticeModePageState extends State<PracticeModePage>
    with WidgetsBindingObserver {
  final HandTrackingService _trackingService = HandTrackingService();
  final GestureEngine _gestureEngine = GestureEngine();
  final ControlSettingsStore _settingsStore = ControlSettingsStore();
  final Set<GestureGuideId> _completed = <GestureGuideId>{};

  bool _permissionGranted = false;
  bool _checkingPermission = true;
  bool _permanentlyDenied = false;
  bool _defaultFrontCamera = true;
  int _targetIndex = 0;
  int _lastProcessedTimestampMs = -1;
  double _holdProgress = 0;
  String _liveLabel = 'Waiting for hand';
  Timer? _pendingClickTimer;

  GestureGuideItem get _currentItem => kGestureGuideItems[_targetIndex];
  bool get _currentDone => _completed.contains(_currentItem.id);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trackingService.addListener(_onTrackingUpdate);
    unawaited(_init());
  }

  Future<void> _init() async {
    _defaultFrontCamera = await _settingsStore.loadDefaultFrontCamera();
    final status = await Permission.camera.request();
    if (!mounted) {
      return;
    }
    if (status.isGranted || status.isLimited) {
      setState(() {
        _permissionGranted = true;
        _checkingPermission = false;
      });
      await WakelockPlus.enable();
      await _trackingService.start(frontCamera: _defaultFrontCamera);
    } else {
      setState(() {
        _permissionGranted = false;
        _checkingPermission = false;
        _permanentlyDenied = status.isPermanentlyDenied || status.isRestricted;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_permissionGranted) {
      return;
    }
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(WakelockPlus.enable());
        unawaited(_trackingService.start(frontCamera: _trackingService.isFrontCamera));
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _gestureEngine.reset();
        unawaited(_trackingService.stop());
        unawaited(WakelockPlus.disable());
    }
  }

  @override
  void dispose() {
    _pendingClickTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _trackingService.removeListener(_onTrackingUpdate);
    unawaited(WakelockPlus.disable());
    _trackingService.dispose();
    super.dispose();
  }

  void _onTrackingUpdate() {
    final frame = _trackingService.latestFrame;
    if (frame == null || frame.timestampMs == _lastProcessedTimestampMs) {
      return;
    }
    _lastProcessedTimestampMs = frame.timestampMs;

    final landmarks = frame.handFound
        ? frame.landmarks
            .map((lm) => Landmark3D(lm.x, lm.y, lm.z))
            .toList(growable: false)
        : null;

    // Practice enables youtubeMode locally so all 10 gestures can be mastered offline.
    final output = _gestureEngine.processFrame(
      landmarks,
      timestampMs: frame.timestampMs,
      youtubeMode: true,
    );

    if (_gestureEngine.hasPendingClick) {
      _pendingClickTimer?.cancel();
      _pendingClickTimer = Timer(
        Duration(milliseconds: _gestureEngine.config.doublePinchWindowMs + 25),
        () {
          final flushed = _gestureEngine.flushPendingEvents(
            frame.timestampMs + _gestureEngine.config.doublePinchWindowMs + 30,
          );
          if (flushed.any((e) => e is ClickEvent) &&
              _currentItem.id == GestureGuideId.click &&
              mounted) {
            setState(() => _completed.add(GestureGuideId.click));
          }
        },
      );
    }

    final matched = matchesPracticeTarget(_currentItem.id, output);
    if (mounted) {
      setState(() {
        _liveLabel = output.label;
        _holdProgress = output.holdProgress;
        if (matched) {
          _completed.add(_currentItem.id);
        }
      });
    }
  }

  void _selectStep(int nextIndex) {
    _pendingClickTimer?.cancel();
    _gestureEngine.reset();
    _gestureEngine.setPaused(false);
    setState(() {
      _targetIndex = nextIndex.clamp(0, kGestureGuideItems.length - 1);
      _holdProgress = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingPermission) {
      return const Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(SuperHandsSpacing.lg),
            child: Center(
              child: StatePanel(
                kind: ScreenStatusKind.loading,
                title: 'Opening practice camera',
                message: 'Practice sends nothing to your PC.',
              ),
            ),
          ),
        ),
      );
    }

    if (!_permissionGranted) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(SuperHandsSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                StatePanel(
                  kind: ScreenStatusKind.error,
                  title: _permanentlyDenied
                      ? 'Camera access blocked'
                      : 'Camera permission needed',
                  message:
                      'Allow camera access to practice gestures offline. Nothing is sent to your PC.',
                  actionLabel:
                      _permanentlyDenied ? 'Open Settings' : 'Allow camera',
                  onAction: _permanentlyDenied ? openAppSettings : _init,
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _trackingService,
        builder: (context, _) {
          final frame = _trackingService.latestFrame;
          final isFront = _trackingService.isFrontCamera;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const AndroidView(viewType: HandTrackingService.viewType),
              IgnorePointer(
                child: CustomPaint(
                  painter: HandLandmarkPainter(frame: frame),
                  size: Size.infinite,
                ),
              ),
              if (_holdProgress > 0 && !_currentDone)
                IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(SuperHandsSpacing.lg),
                      decoration: BoxDecoration(
                        color: SuperHandsColors.card.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(
                          SuperHandsSpacing.radiusLarge,
                        ),
                      ),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: CircularProgressIndicator(
                          value: _holdProgress,
                          strokeWidth: 6,
                          color: SuperHandsColors.accent,
                          backgroundColor: SuperHandsColors.surfaceElevated,
                        ),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(SuperHandsSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Material(
                            color: SuperHandsColors.card.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(
                              SuperHandsSpacing.radiusMedium,
                            ),
                            child: IconButton(
                              tooltip: 'Back',
                              icon: const Icon(Icons.arrow_back_rounded),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                          const SizedBox(width: SuperHandsSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: SuperHandsSpacing.md,
                              vertical: SuperHandsSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  SuperHandsColors.card.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(
                                SuperHandsSpacing.radiusPill,
                              ),
                            ),
                            child: Text(
                              'Practice · ${_completed.length}/${kGestureGuideItems.length} done',
                              style: textTheme.labelMedium?.copyWith(
                                color: SuperHandsColors.accent,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Material(
                            color: SuperHandsColors.card.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(
                              SuperHandsSpacing.radiusMedium,
                            ),
                            child: IconButton(
                              tooltip: isFront
                                  ? 'Switch to back camera'
                                  : 'Switch to front camera',
                              icon: const Icon(
                                Icons.flip_camera_android_rounded,
                              ),
                              onPressed: _trackingService.switchCamera,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(SuperHandsSpacing.lg),
                        decoration: BoxDecoration(
                          color: SuperHandsColors.card.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(
                            SuperHandsSpacing.radiusLarge,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  _currentDone
                                      ? Icons.check_circle_rounded
                                      : Icons.school_rounded,
                                  color: SuperHandsColors.accent,
                                  size: 28,
                                ),
                                const SizedBox(width: SuperHandsSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        _currentDone
                                            ? 'Sahi kiya! ${_currentItem.title}'
                                            : _currentItem.title,
                                        style: textTheme.titleMedium,
                                      ),
                                      Text(
                                        '${_currentItem.shortGesture} · $_liveLabel',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: SuperHandsColors.accent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: SuperHandsSpacing.xs),
                            Text(
                              'Offline practice — PC ko kuch bhi send nahi hota.',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: SuperHandsSpacing.md),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          SuperHandsColors.surfaceElevated,
                                      foregroundColor:
                                          SuperHandsColors.textPrimary,
                                    ),
                                    onPressed: _targetIndex == 0
                                        ? null
                                        : () => _selectStep(_targetIndex - 1),
                                    child: const Text('Previous'),
                                  ),
                                ),
                                const SizedBox(width: SuperHandsSpacing.sm),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _targetIndex ==
                                            kGestureGuideItems.length - 1
                                        ? () => Navigator.of(context).pop()
                                        : () => _selectStep(_targetIndex + 1),
                                    child: Text(
                                      _targetIndex ==
                                              kGestureGuideItems.length - 1
                                          ? 'Finish'
                                          : 'Next gesture',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
