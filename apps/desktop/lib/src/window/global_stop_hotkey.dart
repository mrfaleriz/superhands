import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart';

/// Listens for the system-wide `Ctrl+Alt+S` emergency stop hotkey on Windows
/// using a dedicated isolate with its own Win32 message loop.
class GlobalStopHotkey {
  GlobalStopHotkey({required this.onTriggered});

  final VoidCallback onTriggered;

  static const int _hotKeyId = 1;

  Isolate? _isolate;
  ReceivePort? _receivePort;
  int? _workerThreadId;
  bool _registered = false;
  bool _disposed = false;

  bool get isRegistered => _registered;

  Future<bool> start() async {
    if (!Platform.isWindows || _isolate != null || _disposed) {
      return false;
    }

    final receivePort = ReceivePort();
    _receivePort = receivePort;
    final readyCompleter = Completer<bool>();

    receivePort.listen((Object? message) {
      if (message is Map) {
        final kind = message['kind'];
        if (kind == 'ready') {
          final threadId = message['threadId'];
          _workerThreadId = threadId is int ? threadId : null;
          _registered = message['registered'] == true;
          if (!readyCompleter.isCompleted) {
            readyCompleter.complete(_registered);
          }
          return;
        }
        if (kind == 'hotkey' && !_disposed) {
          onTriggered();
        }
      }
    });

    try {
      _isolate = await Isolate.spawn<SendPort>(
        _hotKeyWorkerMain,
        receivePort.sendPort,
        debugName: 'SuperHandsGlobalStopHotkey',
      );
      return await readyCompleter.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
    } on Object {
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    final threadId = _workerThreadId;
    _workerThreadId = null;
    if (Platform.isWindows && threadId != null && threadId != 0) {
      PostThreadMessage(threadId, WM_QUIT, const WPARAM(0), const LPARAM(0));
    }
    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _registered = false;
  }

  static void _hotKeyWorkerMain(SendPort sendPort) {
    final threadId = GetCurrentThreadId();
    final registered = RegisterHotKey(
      null,
      _hotKeyId,
      MOD_CONTROL | MOD_ALT | MOD_NOREPEAT,
      VK_S,
    );
    sendPort.send(<String, Object>{
      'kind': 'ready',
      'threadId': threadId,
      'registered': registered.value,
    });
    if (!registered.value) {
      return;
    }

    final msgPtr = calloc<MSG>();
    try {
      while (GetMessage(msgPtr, null, 0, 0).value) {
        if (msgPtr.ref.message == WM_HOTKEY) {
          sendPort.send(const <String, Object>{'kind': 'hotkey'});
        }
      }
    } finally {
      UnregisterHotKey(null, _hotKeyId);
      calloc.free(msgPtr);
    }
  }
}
