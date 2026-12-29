import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'hand_landmark_frame.dart';

/// Platform channel bridge to native Kotlin CameraX + MediaPipe Hand Landmarker.
class HandTrackingService extends ChangeNotifier {
  static const String viewType = 'com.superhands.mobile/hand_camera_view';
  static const MethodChannel _methodChannel =
      MethodChannel('com.superhands.mobile/hand_tracking');
  static const EventChannel _eventChannel =
      EventChannel('com.superhands.mobile/hand_landmarks');

  StreamSubscription<Object?>? _eventSubscription;
  HandLandmarkFrame? _latestFrame;
  String? _errorMessage;
  bool _isFrontCamera = true;
  bool _isRunning = false;
  bool _disposed = false;

  HandLandmarkFrame? get latestFrame => _latestFrame;
  String? get errorMessage => _errorMessage;
  bool get isFrontCamera => _isFrontCamera;
  bool get isRunning => _isRunning;

  Future<void> start({bool? frontCamera}) async {
    if (frontCamera != null) {
      _isFrontCamera = frontCamera;
    }
    _errorMessage = null;
    _eventSubscription ??= _eventChannel.receiveBroadcastStream().listen(
      _onEvent,
      onError: (Object error) {
        _errorMessage = 'Hand tracking stream error: $error';
        _notify();
      },
    );

    try {
      await _methodChannel.invokeMethod<void>(
        'start',
        <String, Object>{'frontCamera': _isFrontCamera},
      );
      _isRunning = true;
      _notify();
    } on PlatformException catch (error) {
      _errorMessage = error.message ?? 'Could not start camera tracking.';
      _notify();
    } on MissingPluginException {
      _errorMessage = 'Hand tracking is supported on the Android app build.';
      _notify();
    }
  }

  Future<void> stop() async {
    _isRunning = false;
    try {
      await _methodChannel.invokeMethod<void>('stop');
    } on Object {
      // Safe teardown when plugin is unavailable or detached.
    }
    _notify();
  }

  Future<void> switchCamera() async {
    _isFrontCamera = !_isFrontCamera;
    _notify();
    try {
      await _methodChannel.invokeMethod<void>(
        'switchCamera',
        <String, Object>{'frontCamera': _isFrontCamera},
      );
    } on PlatformException catch (error) {
      _errorMessage = error.message ?? 'Could not switch camera.';
      _notify();
    } on MissingPluginException {
      _errorMessage = 'Camera switching is supported on the Android app build.';
      _notify();
    }
  }

  void _onEvent(Object? raw) {
    if (raw is Map && raw['type'] == 'error') {
      final msg = raw['message'];
      _errorMessage =
          msg is String && msg.isNotEmpty ? msg : 'Hand tracking error.';
      _notify();
      return;
    }

    final frame = HandLandmarkFrame.tryParse(raw);
    if (frame != null) {
      _latestFrame = frame;
      _errorMessage = null;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final sub = _eventSubscription;
    _eventSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    unawaited(stop());
    super.dispose();
  }
}
