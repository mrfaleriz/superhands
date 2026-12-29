import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart';

/// Describes the combined bounding rectangle across all attached monitors.
@immutable
class VirtualScreenBounds {
  const VirtualScreenBounds({
    required this.originX,
    required this.originY,
    required this.width,
    required this.height,
    required this.monitorCount,
  });

  final int originX;
  final int originY;
  final int width;
  final int height;
  final int monitorCount;

  /// Converts a clamped virtual-screen pixel position to Win32 absolute coordinates `[0..65535]`.
  (int, int) toAbsoluteNormalized(double targetX, double targetY) {
    final maxX = originX + math.max(1, width) - 1;
    final maxY = originY + math.max(1, height) - 1;
    final clampedX = targetX.clamp(originX.toDouble(), maxX.toDouble());
    final clampedY = targetY.clamp(originY.toDouble(), maxY.toDouble());

    final normX = width <= 1
        ? 0
        : (((clampedX - originX) * 65535.0) / (width - 1)).round().clamp(0, 65535);
    final normY = height <= 1
        ? 0
        : (((clampedY - originY) * 65535.0) / (height - 1)).round().clamp(0, 65535);
    return (normX, normY);
  }

  String get summary =>
      '$monitorCount ${monitorCount == 1 ? 'monitor' : 'monitors'} · $width × $height';
}

/// Abstract input backend enabling pure unit tests without calling real Win32 APIs.
abstract interface class PointerInputBackend {
  bool get leftButtonHeld;
  VirtualScreenBounds readVirtualScreenBounds();
  void moveCursorRelative(double dx, double dy);
  void leftClick();
  void dragStart();
  void dragEnd();
  void scroll(double dx, double dy);
  void playPauseMedia();
  void sendCtrlW();
  void sendAltF4();
  void volumeUp();
  void volumeDown();
  void sendKeyL();
  void sendKeyJ();
  void sendKeyF();
  bool isTextBeamCursorActive();
  void releaseAllHeldButtons();
}

/// Win32 `SendInput` dispatcher supporting multi-monitor pointer, scroll, media, and shortcuts.
class WindowsInputDispatcher implements PointerInputBackend {
  bool _leftButtonHeld = false;
  double _subpixelX = 0;
  double _subpixelY = 0;
  double _scrollAccumX = 0;
  double _scrollAccumY = 0;

  @override
  bool get leftButtonHeld => _leftButtonHeld;

  @override
  VirtualScreenBounds readVirtualScreenBounds() {
    if (!Platform.isWindows) {
      return const VirtualScreenBounds(
        originX: 0,
        originY: 0,
        width: 1920,
        height: 1080,
        monitorCount: 1,
      );
    }

    final originX = GetSystemMetrics(SM_XVIRTUALSCREEN);
    final originY = GetSystemMetrics(SM_YVIRTUALSCREEN);
    final width = math.max(1, GetSystemMetrics(SM_CXVIRTUALSCREEN));
    final height = math.max(1, GetSystemMetrics(SM_CYVIRTUALSCREEN));
    final monitors = math.max(1, GetSystemMetrics(SM_CMONITORS));
    return VirtualScreenBounds(
      originX: originX,
      originY: originY,
      width: width,
      height: height,
      monitorCount: monitors,
    );
  }

  @override
  void moveCursorRelative(double dx, double dy) {
    if (!Platform.isWindows) {
      return;
    }

    _subpixelX += dx;
    _subpixelY += dy;
    final intDeltaX = _subpixelX.truncate();
    final intDeltaY = _subpixelY.truncate();
    if (intDeltaX == 0 && intDeltaY == 0) {
      return;
    }
    _subpixelX -= intDeltaX;
    _subpixelY -= intDeltaY;

    final pointPtr = calloc<POINT>();
    try {
      final result = GetCursorPos(pointPtr);
      if (!result.value) {
        return;
      }
      final bounds = readVirtualScreenBounds();
      final (normX, normY) = bounds.toAbsoluteNormalized(
        (pointPtr.ref.x + intDeltaX).toDouble(),
        (pointPtr.ref.y + intDeltaY).toDouble(),
      );
      _sendMouseInput(
        dx: normX,
        dy: normY,
        flags: MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK,
      );
    } finally {
      calloc.free(pointPtr);
    }
  }

  @override
  void leftClick() {
    if (!Platform.isWindows) {
      return;
    }
    releaseAllHeldButtons();
    _sendMouseInput(flags: MOUSEEVENTF_LEFTDOWN);
    _sendMouseInput(flags: MOUSEEVENTF_LEFTUP);
  }

  @override
  void dragStart() {
    if (!Platform.isWindows || _leftButtonHeld) {
      return;
    }
    _leftButtonHeld = true;
    _sendMouseInput(flags: MOUSEEVENTF_LEFTDOWN);
  }

  @override
  void dragEnd() {
    if (!Platform.isWindows || !_leftButtonHeld) {
      return;
    }
    _leftButtonHeld = false;
    _sendMouseInput(flags: MOUSEEVENTF_LEFTUP);
  }

  @override
  void scroll(double dx, double dy) {
    if (!Platform.isWindows) {
      return;
    }

    _scrollAccumX += dx;
    _scrollAccumY += dy;
    final stepX = _scrollAccumX.truncate();
    final stepY = _scrollAccumY.truncate();
    if (stepX == 0 && stepY == 0) {
      return;
    }
    _scrollAccumX -= stepX;
    _scrollAccumY -= stepY;

    // Positive MOUSEEVENTF_WHEEL scrolls up; moving fingers down yields positive dy.
    if (stepY != 0) {
      _sendMouseInput(
        flags: MOUSEEVENTF_WHEEL,
        mouseData: -stepY,
      );
    }
    if (stepX != 0) {
      _sendMouseInput(
        flags: MOUSEEVENTF_HWHEEL,
        mouseData: stepX,
      );
    }
  }

  @override
  void playPauseMedia() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_MEDIA_PLAY_PAUSE, extended: true);
  }

  @override
  void sendCtrlW() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyCombo(VK_CONTROL, VK_W);
  }

  @override
  void sendAltF4() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyCombo(VK_MENU, VK_F4);
  }

  @override
  void volumeUp() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_VOLUME_UP, extended: true);
  }

  @override
  void volumeDown() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_VOLUME_DOWN, extended: true);
  }

  @override
  void sendKeyL() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_L);
  }

  @override
  void sendKeyJ() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_J);
  }

  @override
  void sendKeyF() {
    if (!Platform.isWindows) {
      return;
    }
    _sendKeyTap(VK_F);
  }

  @override
  bool isTextBeamCursorActive() {
    if (!Platform.isWindows) {
      return false;
    }
    final cursorInfo = calloc<CURSORINFO>()..ref.cbSize = sizeOf<CURSORINFO>();
    try {
      final infoOk = GetCursorInfo(cursorInfo);
      if (!infoOk.value || cursorInfo.ref.flags != CURSOR_SHOWING) {
        return false;
      }
      // Win32 MAKEINTRESOURCE(32513) = IDC_IBEAM (text input caret cursor).
      final iBeam = LoadCursor(
        null,
        PCWSTR(Pointer<Utf16>.fromAddress(32513)),
      );
      if (iBeam.value.address == 0) {
        return false;
      }
      return cursorInfo.ref.hCursor.address == iBeam.value.address;
    } finally {
      calloc.free(cursorInfo);
    }
  }

  @override
  void releaseAllHeldButtons() {
    _subpixelX = 0;
    _subpixelY = 0;
    _scrollAccumX = 0;
    _scrollAccumY = 0;
    if (!Platform.isWindows) {
      _leftButtonHeld = false;
      return;
    }
    if (_leftButtonHeld) {
      _leftButtonHeld = false;
      _sendMouseInput(flags: MOUSEEVENTF_LEFTUP);
    }
  }

  void _sendMouseInput({
    int dx = 0,
    int dy = 0,
    required MOUSE_EVENT_FLAGS flags,
    int mouseData = 0,
  }) {
    final inputPtr = calloc<INPUT>();
    try {
      inputPtr.ref.type = INPUT_MOUSE;
      inputPtr.ref.Anonymous.mi.dx = dx;
      inputPtr.ref.Anonymous.mi.dy = dy;
      inputPtr.ref.Anonymous.mi.mouseData = mouseData;
      inputPtr.ref.Anonymous.mi.dwFlags = flags;
      inputPtr.ref.Anonymous.mi.time = 0;
      inputPtr.ref.Anonymous.mi.dwExtraInfo = 0;
      SendInput(1, inputPtr, sizeOf<INPUT>());
    } finally {
      calloc.free(inputPtr);
    }
  }

  void _sendKeyTap(VIRTUAL_KEY key, {bool extended = false}) {
    final baseFlags =
        extended ? KEYEVENTF_EXTENDEDKEY : const KEYBD_EVENT_FLAGS(0);
    _sendKeyInput(key, baseFlags);
    _sendKeyInput(key, baseFlags | KEYEVENTF_KEYUP);
  }

  void _sendKeyCombo(VIRTUAL_KEY modifier, VIRTUAL_KEY key) {
    _sendKeyInput(modifier, const KEYBD_EVENT_FLAGS(0));
    _sendKeyInput(key, const KEYBD_EVENT_FLAGS(0));
    _sendKeyInput(key, KEYEVENTF_KEYUP);
    _sendKeyInput(modifier, KEYEVENTF_KEYUP);
  }

  void _sendKeyInput(VIRTUAL_KEY key, KEYBD_EVENT_FLAGS flags) {
    final inputPtr = calloc<INPUT>();
    try {
      inputPtr.ref.type = INPUT_KEYBOARD;
      inputPtr.ref.Anonymous.ki.wVk = key;
      inputPtr.ref.Anonymous.ki.wScan = 0;
      inputPtr.ref.Anonymous.ki.dwFlags = flags;
      inputPtr.ref.Anonymous.ki.time = 0;
      inputPtr.ref.Anonymous.ki.dwExtraInfo = 0;
      SendInput(1, inputPtr, sizeOf<INPUT>());
    } finally {
      calloc.free(inputPtr);
    }
  }
}
