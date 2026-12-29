import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart';

/// Action allowed when the user holds a fist to close the active window.
enum CloseDecision {
  ignore,
  closeTabCtrlW,
  closeWindowAltF4,
}

/// Snapshot of the currently focused Windows foreground window.
@immutable
class ForegroundWindowInfo {
  const ForegroundWindowInfo({
    required this.title,
    required this.className,
    required this.executableName,
    required this.processId,
  });

  static const ForegroundWindowInfo empty = ForegroundWindowInfo(
    title: '',
    className: '',
    executableName: '',
    processId: 0,
  );

  final String title;
  final String className;
  final String executableName;
  final int processId;

  bool get isYouTubeTitle => title.toLowerCase().contains('youtube');
}

const Set<String> _ignoredWindowClasses = <String>{
  'progman',
  'workerw',
  'shell_traywnd',
  'shell_secondarytraywnd',
};

const Set<String> _browserExecutables = <String>{
  'chrome.exe',
  'msedge.exe',
  'firefox.exe',
  'brave.exe',
  'opera.exe',
  'vivaldi.exe',
};

/// Returns true when the foreground window is a supported browser displaying YouTube.
bool isYouTubeBrowserWindow(ForegroundWindowInfo window) {
  final exeLower = window.executableName.trim().toLowerCase();
  final titleLower = window.title.trim().toLowerCase();
  if (!titleLower.contains('youtube')) {
    return false;
  }
  return _browserExecutables.contains(exeLower) ||
      titleLower.contains(' - google chrome') ||
      titleLower.contains(' - microsoft edge') ||
      titleLower.contains('mozilla firefox');
}

/// Decides whether Close should be ignored, send `Ctrl+W`, or send `Alt+F4`.
CloseDecision decideCloseAction(
  ForegroundWindowInfo window, {
  required int selfProcessId,
}) {
  if (window.processId == 0 &&
      window.className.isEmpty &&
      window.title.isEmpty) {
    return CloseDecision.ignore;
  }

  final classNameLower = window.className.trim().toLowerCase();
  final exeLower = window.executableName.trim().toLowerCase();
  final titleLower = window.title.trim().toLowerCase();

  if (window.processId == selfProcessId || exeLower == 'superhands_desktop.exe') {
    return CloseDecision.ignore;
  }

  if (_ignoredWindowClasses.contains(classNameLower)) {
    return CloseDecision.ignore;
  }

  if (_browserExecutables.contains(exeLower) ||
      titleLower.contains(' - google chrome') ||
      titleLower.contains(' - microsoft edge') ||
      titleLower.contains('mozilla firefox')) {
    return CloseDecision.closeTabCtrlW;
  }

  return CloseDecision.closeWindowAltF4;
}

/// Abstract foreground-window reader enabling pure unit tests on any OS.
abstract interface class ForegroundWindowReader {
  int get currentProcessId;
  ForegroundWindowInfo readForegroundWindow();
}

/// Win32 foreground window inspector using `GetForegroundWindow`, `GetClassName`,
/// `GetWindowText`, and `QueryFullProcessImageName`.
class WindowsForegroundWindowReader implements ForegroundWindowReader {
  @override
  int get currentProcessId => Platform.isWindows ? GetCurrentProcessId() : -1;

  @override
  ForegroundWindowInfo readForegroundWindow() {
    if (!Platform.isWindows) {
      return ForegroundWindowInfo.empty;
    }

    final hwnd = GetForegroundWindow();
    if (hwnd.address == 0) {
      return ForegroundWindowInfo.empty;
    }

    final title = _readWindowTitle(hwnd);
    final className = _readWindowClassName(hwnd);

    final pidPtr = calloc<Uint32>();
    var pid = 0;
    try {
      GetWindowThreadProcessId(hwnd, pidPtr);
      pid = pidPtr.value;
    } finally {
      calloc.free(pidPtr);
    }

    final exeName = pid > 0 ? _readExecutableName(pid) : '';
    return ForegroundWindowInfo(
      title: title,
      className: className,
      executableName: exeName,
      processId: pid,
    );
  }

  String _readWindowTitle(HWND hwnd) {
    final buf = calloc<Uint16>(512);
    try {
      final result = GetWindowText(hwnd, PWSTR(buf.cast<Utf16>()), 512);
      if (result.value <= 0) {
        return '';
      }
      return PWSTR(buf.cast<Utf16>()).toDartString();
    } finally {
      calloc.free(buf);
    }
  }

  String _readWindowClassName(HWND hwnd) {
    final buf = calloc<Uint16>(256);
    try {
      final result = GetClassName(hwnd, PWSTR(buf.cast<Utf16>()), 256);
      if (result.value <= 0) {
        return '';
      }
      return PWSTR(buf.cast<Utf16>()).toDartString();
    } finally {
      calloc.free(buf);
    }
  }

  String _readExecutableName(int pid) {
    final procResult = OpenProcess(
      PROCESS_QUERY_LIMITED_INFORMATION,
      false,
      pid,
    );
    final handle = procResult.value;
    if (handle.address == 0) {
      return '';
    }

    final buf = calloc<Uint16>(512);
    final sizePtr = calloc<Uint32>()..value = 512;
    try {
      final ok = QueryFullProcessImageName(
        handle,
        PROCESS_NAME_WIN32,
        PWSTR(buf.cast<Utf16>()),
        sizePtr,
      );
      if (!ok.value) {
        return '';
      }
      final fullPath = PWSTR(buf.cast<Utf16>()).toDartString();
      final parts = fullPath.split(RegExp(r'[/\\]'));
      return parts.isEmpty ? '' : parts.last;
    } finally {
      calloc.free(buf);
      calloc.free(sizePtr);
      CloseHandle(handle);
    }
  }
}
