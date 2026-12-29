import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:superhands_gesture_engine/gesture_engine.dart';
import 'package:superhands_protocol/protocol.dart';
import 'package:superhands_theme/superhands_theme.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../connection/pc_connection_service.dart';
import '../guide/gesture_guide_page.dart';
import '../settings/control_settings_store.dart';
import 'hand_landmark_frame.dart';
import 'hand_landmark_painter.dart';
import 'hand_tracking_service.dart';

enum _PermissionViewState {
  checking,
  granted,
  denied,
  permanentlyDenied,
}

/// Live hand-tracking camera screen with front/back camera shifter, landmark overlay,
/// gesture dispatch, hold progress ring, pause sync, sensitivity slider, and safety release.
class HandTrackingPage extends StatefulWidget {
  const HandTrackingPage({
    this.connectionController,
    super.key,
  });

  final PcConnectionController? connectionController;

  @override
  State<HandTrackingPage> createState() => _HandTrackingPageState();
}

class _HandTrackingPageState extends State<HandTrackingPage>
    with WidgetsBindingObserver {
  final HandTrackingService _trackingService = HandTrackingService();
  final GestureEngine _gestureEngine = GestureEngine();
  final ControlSettingsStore _settingsStore = ControlSettingsStore();

  _PermissionViewState _permissionState = _PermissionViewState.checking;
  double _sensitivity = ControlSettingsStore.defaultSensitivity;
  double _scrollSpeed = ControlSettingsStore.defaultScrollSpeed;
  bool _defaultFrontCamera = true;
  String _gestureLabel = 'Waiting for hand';
  double _holdProgress = 0;
  String? _holdLabel;
  int _lastProcessedTimestampMs = -1;
  int _seq = 0;
  Timer? _pendingClickTimer;
  bool _lastRemotePaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trackingService.addListener(_onTrackingUpdate);
    widget.connectionController?.addListener(_onConnectionChanged);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final sensitivity = await _settingsStore.loadSensitivity();
    final scrollSpeed = await _settingsStore.loadScrollSpeed();
    final frontCam = await _settingsStore.loadDefaultFrontCamera();
    if (mounted) {
      setState(() {
        _sensitivity = sensitivity;
        _scrollSpeed = scrollSpeed;
        _defaultFrontCamera = frontCam;
      });
    }
    await _requestPermissionAndStart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_permissionState != _PermissionViewState.granted) {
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
        _emitSafetyReset();
        unawaited(_trackingService.stop());
        unawaited(WakelockPlus.disable());
    }
  }

  @override
  void dispose() {
    _pendingClickTimer?.cancel();
    _emitSafetyReset();
    WidgetsBinding.instance.removeObserver(this);
    _trackingService.removeListener(_onTrackingUpdate);
    widget.connectionController?.removeListener(_onConnectionChanged);
    unawaited(WakelockPlus.disable());
    _trackingService.dispose();
    super.dispose();
  }

  void _onConnectionChanged() {
    final snap = widget.connectionController?.snapshot;
    if (snap == null) {
      return;
    }
    if (snap.phase != PcConnectionPhase.connected) {
      _gestureEngine.reset();
      _lastRemotePaused = false;
      return;
    }
    if (snap.remotePaused != _lastRemotePaused) {
      _lastRemotePaused = snap.remotePaused;
      final events = _gestureEngine.setPaused(snap.remotePaused);
      _dispatchEvents(events);
      if (mounted) {
        setState(() {
          _gestureLabel = snap.remotePaused
              ? 'Paused by PC (Ctrl+Alt+S)'
              : 'Resumed';
        });
      }
    }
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

    final connectionSnap = widget.connectionController?.snapshot;
    final youtubeActive = connectionSnap != null &&
        connectionSnap.phase == PcConnectionPhase.connected &&
        connectionSnap.youtubeMode;

    final output = _gestureEngine.processFrame(
      landmarks,
      timestampMs: frame.timestampMs,
      sensitivity: _sensitivity,
      scrollSpeed: _scrollSpeed,
      youtubeMode: youtubeActive,
    );

    _syncPendingClickTimer(frame.timestampMs);
    _dispatchEvents(output.events);

    if (mounted &&
        (_gestureLabel != output.label ||
            _holdProgress != output.holdProgress ||
            _holdLabel != output.holdLabel)) {
      setState(() {
        _gestureLabel = output.label;
        _holdProgress = output.holdProgress;
        _holdLabel = output.holdLabel;
      });
    }
  }

  void _syncPendingClickTimer(int frameTimestampMs) {
    if (_gestureEngine.hasPendingClick) {
      _pendingClickTimer?.cancel();
      _pendingClickTimer = Timer(
        Duration(milliseconds: _gestureEngine.config.doublePinchWindowMs + 25),
        () {
          final flushed = _gestureEngine.flushPendingEvents(
            frameTimestampMs + _gestureEngine.config.doublePinchWindowMs + 30,
          );
          _dispatchEvents(flushed);
          if (mounted && flushed.isNotEmpty) {
            setState(() => _gestureLabel = 'Click');
          }
        },
      );
    } else {
      _pendingClickTimer?.cancel();
      _pendingClickTimer = null;
    }
  }

  void _emitSafetyReset() {
    _pendingClickTimer?.cancel();
    _pendingClickTimer = null;
    final events = _gestureEngine.reset();
    _dispatchEvents(events);
  }

  void _dispatchEvents(List<GestureEvent> events) {
    if (events.isEmpty) {
      return;
    }
    final controller = widget.connectionController;
    if (controller == null) {
      return;
    }
    final snap = controller.snapshot;
    final token = snap.pairedPc?.token;
    if (snap.phase != PcConnectionPhase.connected || token == null) {
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final event in events) {
      final ProtocolMessage msg = switch (event) {
        CursorMoveEvent(:final dx, :final dy) => ProtocolMessage.cursorMove(
            seq: ++_seq,
            ts: nowMs,
            token: token,
            dx: dx,
            dy: dy,
          ),
        ClickEvent() => ProtocolMessage.click(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        DragStartEvent() => ProtocolMessage.dragStart(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        DragMoveEvent(:final dx, :final dy) => ProtocolMessage.dragMove(
            seq: ++_seq,
            ts: nowMs,
            token: token,
            dx: dx,
            dy: dy,
          ),
        DragEndEvent() => ProtocolMessage.dragEnd(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        ScrollEvent(:final dx, :final dy) => ProtocolMessage.scroll(
            seq: ++_seq,
            ts: nowMs,
            token: token,
            dx: dx,
            dy: dy,
          ),
        PlayPauseEvent() => ProtocolMessage.playPause(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        CloseActiveEvent() => ProtocolMessage.closeActive(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        ControlPauseEvent() => ProtocolMessage.controlPause(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        ControlResumeEvent() => ProtocolMessage.controlResume(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        YtVolumeEvent(:final delta) => ProtocolMessage.ytVolume(
            seq: ++_seq,
            ts: nowMs,
            token: token,
            delta: delta,
          ),
        YtSeekEvent(:final seconds) => ProtocolMessage.ytSeek(
            seq: ++_seq,
            ts: nowMs,
            token: token,
            seconds: seconds,
          ),
        YtFullscreenEvent() => ProtocolMessage.ytFullscreen(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
        SafetyReleaseEvent() => ProtocolMessage.safetyRelease(
            seq: ++_seq,
            ts: nowMs,
            token: token,
          ),
      };
      controller.sendMessage(msg);
    }
  }

  Future<void> _requestPermissionAndStart() async {
    setState(() => _permissionState = _PermissionViewState.checking);
    final status = await Permission.camera.request();
    if (!mounted) {
      return;
    }

    if (status.isGranted || status.isLimited) {
      setState(() => _permissionState = _PermissionViewState.granted);
      await WakelockPlus.enable();
      await _trackingService.start(frontCamera: _defaultFrontCamera);
    } else if (status.isPermanentlyDenied || status.isRestricted) {
      setState(() => _permissionState = _PermissionViewState.permanentlyDenied);
    } else {
      setState(() => _permissionState = _PermissionViewState.denied);
    }
  }

  void _onSensitivityChanged(double next) {
    setState(() => _sensitivity = next);
    unawaited(_settingsStore.saveSensitivity(next));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SuperHandsColors.background,
      body: switch (_permissionState) {
        _PermissionViewState.checking => _buildPermissionScaffold(
            const StatePanel(
              kind: ScreenStatusKind.loading,
              title: 'Checking camera permission',
              message:
                  'Preparing on-device hand tracking. Camera frames never leave your phone.',
            ),
          ),
        _PermissionViewState.denied => _buildPermissionScaffold(
            StatePanel(
              kind: ScreenStatusKind.error,
              title: 'Camera permission needed',
              message:
                  'SuperHands needs the camera to see your hand gestures. '
                  'Frames stay strictly on your phone.',
              actionLabel: 'Allow camera',
              onAction: _requestPermissionAndStart,
            ),
          ),
        _PermissionViewState.permanentlyDenied => _buildPermissionScaffold(
            StatePanel(
              kind: ScreenStatusKind.error,
              title: 'Camera access blocked',
              message:
                  'Camera permission is turned off in Android Settings. '
                  'Enable Camera permission for SuperHands to track your hand.',
              actionLabel: 'Open Settings',
              onAction: openAppSettings,
            ),
          ),
        _PermissionViewState.granted => _buildTrackingView(),
      },
    );
  }

  Widget _buildPermissionScaffold(Widget panel) {
    return SafeArea(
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
            panel,
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackingView() {
    final connection = widget.connectionController;
    final listenable = connection == null
        ? _trackingService
        : Listenable.merge(<Listenable>[_trackingService, connection]);

    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        final frame = _trackingService.latestFrame;
        final error = _trackingService.errorMessage;
        final connected =
            connection?.snapshot.phase == PcConnectionPhase.connected;

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const AndroidView(
              viewType: HandTrackingService.viewType,
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: HandLandmarkPainter(frame: frame),
                size: Size.infinite,
              ),
            ),
            if (_holdProgress > 0 && _holdLabel != null)
              IgnorePointer(
                child: Center(
                  child: _HoldProgressRing(
                    progress: _holdProgress,
                    label: _holdLabel!,
                    isWarning: _holdLabel == 'Hold to close',
                  ),
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(SuperHandsSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildTopBar(frame, connected),
                    const Spacer(),
                    if (error != null)
                      StatePanel(
                        kind: ScreenStatusKind.error,
                        title: 'Tracking issue',
                        message: error,
                        actionLabel: 'Retry',
                        onAction: _trackingService.start,
                      )
                    else
                      _buildBottomHud(frame, connected),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTopBar(HandLandmarkFrame? frame, bool connected) {
    final isFront = _trackingService.isFrontCamera;
    final snap = widget.connectionController?.snapshot;
    final ytActive = connected && (snap?.youtubeMode ?? false);
    final textBoxFocused = ytActive && (snap?.textBoxFocused ?? false);
    final fpsText = frame != null && frame.fps > 0
        ? '${frame.fps.toStringAsFixed(0)} FPS · ${frame.delegate}'
        : 'Starting…';

    return Row(
      children: <Widget>[
        _OverlayIconButton(
          tooltip: 'Back',
          icon: Icons.arrow_back_rounded,
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: SuperHandsSpacing.sm),
        Expanded(
          child: Wrap(
            spacing: SuperHandsSpacing.xs,
            runSpacing: SuperHandsSpacing.xs,
            children: <Widget>[
              _HintPill(
                icon: _gestureEngine.isPaused
                    ? Icons.pause_circle_rounded
                    : (connected ? Icons.wifi_rounded : Icons.wifi_off_rounded),
                color: _gestureEngine.isPaused
                    ? SuperHandsColors.warning
                    : (connected
                        ? SuperHandsColors.accent
                        : SuperHandsColors.warning),
                text: _gestureEngine.isPaused
                    ? 'Paused'
                    : (connected ? 'PC connected' : 'Preview only'),
              ),
              if (ytActive)
                const _HintPill(
                  icon: Icons.smart_display_rounded,
                  color: SuperHandsColors.accent,
                  text: 'YouTube mode',
                ),
              if (textBoxFocused)
                const _HintPill(
                  icon: Icons.keyboard_rounded,
                  color: SuperHandsColors.warning,
                  text: 'L/J/F paused (typing)',
                ),
              if (kDebugMode)
                _HintPill(
                  icon: Icons.speed_rounded,
                  color: SuperHandsColors.accent,
                  text: '$fpsText · ${isFront ? 'Front' : 'Back'}',
                ),
            ],
          ),
        ),
        const SizedBox(width: SuperHandsSpacing.xs),
        _OverlayIconButton(
          tooltip: 'Gesture guide',
          icon: Icons.help_rounded,
          onPressed: () {
            _emitSafetyReset();
            unawaited(
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const GestureGuidePage(),
                ),
              ),
            );
          },
        ),
        const SizedBox(width: SuperHandsSpacing.xs),
        _OverlayIconButton(
          tooltip: isFront ? 'Switch to back camera' : 'Switch to front camera',
          icon: Icons.flip_camera_android_rounded,
          onPressed: () {
            _emitSafetyReset();
            unawaited(_trackingService.switchCamera());
          },
        ),
      ],
    );
  }

  Widget _buildBottomHud(HandLandmarkFrame? frame, bool connected) {
    final showLowLight = frame != null && frame.lowLight;
    final showHandMissing = frame == null || !frame.handFound;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: SuperHandsSpacing.xs,
          runSpacing: SuperHandsSpacing.xs,
          children: <Widget>[
            _HintPill(
              icon: _gestureIcon(),
              color: _gestureEngine.isPaused
                  ? SuperHandsColors.warning
                  : (showHandMissing
                      ? SuperHandsColors.textPrimary
                      : SuperHandsColors.accent),
              text: _gestureLabel,
            ),
            if (showLowLight)
              const _HintPill(
                icon: Icons.light_mode_rounded,
                color: SuperHandsColors.warning,
                text: 'Low light — add more lighting',
              ),
          ],
        ),
        const SizedBox(height: SuperHandsSpacing.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: SuperHandsSpacing.md,
            vertical: SuperHandsSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: SuperHandsColors.card.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.tune_rounded,
                color: SuperHandsColors.accent,
                size: 20,
              ),
              const SizedBox(width: SuperHandsSpacing.xs),
              Text('Speed', style: textTheme.labelMedium),
              Expanded(
                child: Slider(
                  value: _sensitivity,
                  min: ControlSettingsStore.minSensitivity,
                  max: ControlSettingsStore.maxSensitivity,
                  activeColor: SuperHandsColors.accent,
                  inactiveColor: SuperHandsColors.surfaceElevated,
                  onChanged: _onSensitivityChanged,
                ),
              ),
              Text(
                '${_sensitivity.toStringAsFixed(1)}×',
                style: textTheme.labelMedium?.copyWith(
                  color: connected
                      ? SuperHandsColors.accent
                      : SuperHandsColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _gestureIcon() {
    if (_gestureEngine.isPaused) {
      return Icons.pause_circle_rounded;
    }
    if (_gestureEngine.isDragging) {
      return Icons.open_with_rounded;
    }
    if (_gestureEngine.isPinching) {
      return Icons.touch_app_rounded;
    }
    return Icons.pan_tool_rounded;
  }
}

class _HoldProgressRing extends StatelessWidget {
  const _HoldProgressRing({
    required this.progress,
    required this.label,
    required this.isWarning,
  });

  final double progress;
  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final color = isWarning ? SuperHandsColors.error : SuperHandsColors.accent;
    return Container(
      padding: const EdgeInsets.all(SuperHandsSpacing.lg),
      decoration: BoxDecoration(
        color: SuperHandsColors.card.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: 6,
                  backgroundColor: SuperHandsColors.surfaceElevated,
                  color: color,
                ),
                Center(
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: color,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SuperHandsColors.card.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: SuperHandsColors.textPrimary),
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  const _HintPill({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SuperHandsSpacing.md,
        vertical: SuperHandsSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: SuperHandsColors.card.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: color, size: 18),
          const SizedBox(width: SuperHandsSpacing.xs),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
