import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:superhands_protocol/protocol.dart';

import '../window/foreground_window_service.dart';
import 'windows_input_dispatcher.dart';

typedef DesktopStatusCallback = void Function({
  required bool paused,
  required bool youtubeMode,
  required String foregroundTitle,
  required bool textBoxFocused,
});

/// Routes authenticated protocol messages into Win32 input with Close, Pause,
/// YouTube mode detection, and text-box letter-key guard.
class DesktopControlBridge extends ChangeNotifier {
  DesktopControlBridge({
    PointerInputBackend? backend,
    ForegroundWindowReader? windowReader,
    this.onStatusChanged,
    bool startForegroundWatcher = false,
    Duration pollInterval = const Duration(milliseconds: 500),
  })  : _backend = backend ?? WindowsInputDispatcher(),
        _windowReader = windowReader ?? WindowsForegroundWindowReader() {
    refreshDisplayInfo();
    pollForegroundWindow();
    if (startForegroundWatcher) {
      _foregroundTimer = Timer.periodic(
        pollInterval,
        (_) => pollForegroundWindow(),
      );
    }
  }

  final PointerInputBackend _backend;
  final ForegroundWindowReader _windowReader;
  final DesktopStatusCallback? onStatusChanged;

  Timer? _foregroundTimer;
  String _lastActionLabel = 'Idle';
  late VirtualScreenBounds _screenBounds;
  bool _isPaused = false;
  bool _youtubeMode = false;
  String _foregroundTitle = '';
  bool _textBoxFocused = false;
  bool _disposed = false;

  String get lastActionLabel => _lastActionLabel;
  VirtualScreenBounds get screenBounds => _screenBounds;
  bool get leftButtonHeld => _backend.leftButtonHeld;
  bool get isPaused => _isPaused;
  bool get youtubeMode => _youtubeMode;
  String get foregroundTitle => _foregroundTitle;
  bool get textBoxFocused => _textBoxFocused;

  void refreshDisplayInfo() {
    _screenBounds = _backend.readVirtualScreenBounds();
    _notify();
  }

  /// Checks active window title/process and pushes status updates when changed.
  void pollForegroundWindow() {
    final fg = _windowReader.readForegroundWindow();
    final nextYt = isYouTubeBrowserWindow(fg);
    final nextTitle = fg.title;

    final windowChanged = nextTitle != _foregroundTitle;
    final statusChanged = nextYt != _youtubeMode || windowChanged;
    if (!statusChanged) {
      return;
    }

    _youtubeMode = nextYt;
    _foregroundTitle = nextTitle;
    if (windowChanged) {
      _textBoxFocused = false;
    }
    _emitStatus();
    _notify();
  }

  void clearTextBoxGuard() {
    if (!_textBoxFocused) {
      return;
    }
    _textBoxFocused = false;
    _setLabel('YouTube keys enabled');
    _emitStatus();
  }

  /// Stops gesture control immediately (triggered by `Ctrl+Alt+S` or UI button).
  void triggerEmergencyStop() {
    _isPaused = true;
    _backend.releaseAllHeldButtons();
    _setLabel('Stopped (Ctrl+Alt+S)');
    _emitStatus();
  }

  void setPausedFromDesktop(bool paused) {
    _isPaused = paused;
    if (paused) {
      _backend.releaseAllHeldButtons();
      _setLabel('Paused');
    } else {
      _setLabel('Active');
    }
    _emitStatus();
  }

  void pushCurrentStatus() {
    _emitStatus();
  }

  void handleMessage(ProtocolMessage message) {
    if (message.type == MessageType.controlPause) {
      _isPaused = true;
      _backend.releaseAllHeldButtons();
      _setLabel('Paused by palm');
      _emitStatus();
      return;
    }

    if (message.type == MessageType.controlResume) {
      _isPaused = false;
      _setLabel('Resumed');
      _emitStatus();
      return;
    }

    if (message.type == MessageType.safetyRelease) {
      _backend.releaseAllHeldButtons();
      _setLabel('Safety release');
      return;
    }

    if (_isPaused) {
      return;
    }

    switch (message.type) {
      case MessageType.cursorMove:
        final dx = _readNum(message.payload['dx']);
        final dy = _readNum(message.payload['dy']);
        if (dx != null && dy != null) {
          _backend.moveCursorRelative(dx, dy);
          _setLabel('Move cursor');
        }
      case MessageType.click:
        final beamActive = _backend.isTextBeamCursorActive();
        _backend.leftClick();
        if (_textBoxFocused != beamActive) {
          _textBoxFocused = beamActive;
          _emitStatus();
        }
        _setLabel(beamActive ? 'Click (text box focused)' : 'Click');
      case MessageType.dragStart:
        _backend.dragStart();
        _setLabel('Dragging');
      case MessageType.dragMove:
        final dx = _readNum(message.payload['dx']);
        final dy = _readNum(message.payload['dy']);
        if (dx != null && dy != null) {
          _backend.moveCursorRelative(dx, dy);
          _setLabel('Dragging');
        }
      case MessageType.dragEnd:
        _backend.dragEnd();
        _setLabel('Dropped');
      case MessageType.scroll:
        final dx = _readNum(message.payload['dx']);
        final dy = _readNum(message.payload['dy']);
        if (dx != null && dy != null) {
          _backend.scroll(dx, dy);
          _setLabel('Scroll');
        }
      case MessageType.playPause:
        _backend.playPauseMedia();
        _setLabel('Play / Pause');
      case MessageType.closeActive:
        _handleCloseActive();
      case MessageType.ytVolume:
        _handleYtVolume(message.payload['delta']);
      case MessageType.ytSeek:
        _handleYtSeek(message.payload['seconds']);
      case MessageType.ytFullscreen:
        _handleYtFullscreen();
      case MessageType.hello:
      case MessageType.welcome:
      case MessageType.ping:
      case MessageType.pong:
      case MessageType.error:
      case MessageType.status:
      case MessageType.controlPause:
      case MessageType.controlResume:
      case MessageType.safetyRelease:
        break;
    }
  }

  void _handleCloseActive() {
    final fg = _windowReader.readForegroundWindow();
    final decision = decideCloseAction(
      fg,
      selfProcessId: _windowReader.currentProcessId,
    );
    switch (decision) {
      case CloseDecision.ignore:
        _setLabel('Close blocked (safe area)');
      case CloseDecision.closeTabCtrlW:
        _backend.sendCtrlW();
        _setLabel('Closed browser tab (Ctrl+W)');
      case CloseDecision.closeWindowAltF4:
        _backend.sendAltF4();
        _setLabel('Closed window (Alt+F4)');
    }
  }

  void _handleYtVolume(Object? rawDelta) {
    pollForegroundWindow();
    if (!_youtubeMode) {
      return;
    }
    final delta = rawDelta is num ? rawDelta.toInt() : 0;
    if (delta > 0) {
      _backend.volumeUp();
      _setLabel('YouTube · Volume up');
    } else if (delta < 0) {
      _backend.volumeDown();
      _setLabel('YouTube · Volume down');
    }
  }

  void _handleYtSeek(Object? rawSeconds) {
    pollForegroundWindow();
    if (!_youtubeMode) {
      return;
    }
    if (_textBoxFocused) {
      _setLabel('Seek blocked (text box focused)');
      return;
    }
    final seconds = rawSeconds is num ? rawSeconds.toInt() : 0;
    if (seconds > 0) {
      _backend.sendKeyL();
      _setLabel('YouTube · Forward 10s (L)');
    } else if (seconds < 0) {
      _backend.sendKeyJ();
      _setLabel('YouTube · Back 10s (J)');
    }
  }

  void _handleYtFullscreen() {
    pollForegroundWindow();
    if (!_youtubeMode) {
      return;
    }
    if (_textBoxFocused) {
      _setLabel('Fullscreen blocked (text box focused)');
      return;
    }
    _backend.sendKeyF();
    _setLabel('YouTube · Fullscreen (F)');
  }

  /// Ensures no mouse button stays stuck down after disconnect, timeout, or shutdown.
  void releaseSafety() {
    _backend.releaseAllHeldButtons();
    _setLabel(_isPaused ? 'Paused (released)' : 'Idle (released)');
  }

  void _emitStatus() {
    onStatusChanged?.call(
      paused: _isPaused,
      youtubeMode: _youtubeMode,
      foregroundTitle: _foregroundTitle,
      textBoxFocused: _textBoxFocused,
    );
  }

  double? _readNum(Object? raw) =>
      raw is num && raw.isFinite ? raw.toDouble() : null;

  void _setLabel(String next) {
    if (_lastActionLabel == next) {
      return;
    }
    _lastActionLabel = next;
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
    _backend.releaseAllHeldButtons();
    super.dispose();
  }
}
