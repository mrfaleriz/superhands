import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_desktop/src/input/desktop_control_bridge.dart';
import 'package:superhands_desktop/src/input/windows_input_dispatcher.dart';
import 'package:superhands_desktop/src/window/foreground_window_service.dart';
import 'package:superhands_protocol/protocol.dart';

class _FakePointerBackend implements PointerInputBackend {
  final List<String> calls = <String>[];
  bool _held = false;

  @override
  bool get leftButtonHeld => _held;

  @override
  VirtualScreenBounds readVirtualScreenBounds() => const VirtualScreenBounds(
        originX: -1920,
        originY: 0,
        width: 3840,
        height: 1080,
        monitorCount: 2,
      );

  @override
  void moveCursorRelative(double dx, double dy) {
    calls.add('move:${dx.toStringAsFixed(1)},${dy.toStringAsFixed(1)}');
  }

  @override
  void leftClick() => calls.add('click');

  @override
  void dragStart() {
    _held = true;
    calls.add('dragStart');
  }

  @override
  void dragEnd() {
    _held = false;
    calls.add('dragEnd');
  }

  @override
  void scroll(double dx, double dy) {
    calls.add('scroll:${dx.toStringAsFixed(1)},${dy.toStringAsFixed(1)}');
  }

  @override
  void playPauseMedia() => calls.add('playPause');

  @override
  void sendCtrlW() => calls.add('ctrlW');

  @override
  void sendAltF4() => calls.add('altF4');

  bool beamCursor = false;

  @override
  void volumeUp() => calls.add('volUp');

  @override
  void volumeDown() => calls.add('volDown');

  @override
  void sendKeyL() => calls.add('keyL');

  @override
  void sendKeyJ() => calls.add('keyJ');

  @override
  void sendKeyF() => calls.add('keyF');

  @override
  bool isTextBeamCursorActive() => beamCursor;

  @override
  void releaseAllHeldButtons() {
    if (_held) {
      _held = false;
      calls.add('safetyRelease');
    }
  }
}

class _FakeForegroundReader implements ForegroundWindowReader {
  _FakeForegroundReader(this.window);

  ForegroundWindowInfo window;

  @override
  int get currentProcessId => 999;

  @override
  ForegroundWindowInfo readForegroundWindow() => window;
}

void main() {
  test('maps multi-monitor coordinates with negative left origin cleanly', () {
    const bounds = VirtualScreenBounds(
      originX: -1920,
      originY: 0,
      width: 3840,
      height: 1080,
      monitorCount: 2,
    );

    expect(bounds.toAbsoluteNormalized(-1920, 0), (0, 0));
    expect(bounds.toAbsoluteNormalized(1919, 1079), (65535, 65535));
    expect(bounds.toAbsoluteNormalized(-9999, 9999), (0, 65535));
    expect(bounds.summary, '2 monitors · 3840 × 1080');
  });

  test('routes cursor, click, drag, scroll, media, and Close safety rules', () {
    final backend = _FakePointerBackend();
    final reader = _FakeForegroundReader(
      const ForegroundWindowInfo(
        title: 'Docs - Google Chrome',
        className: 'Chrome_WidgetWin_1',
        executableName: 'chrome.exe',
        processId: 200,
      ),
    );
    final bridge = DesktopControlBridge(backend: backend, windowReader: reader);
    addTearDown(bridge.dispose);

    bridge.handleMessage(
      ProtocolMessage.cursorMove(seq: 1, ts: 1, token: 't', dx: 12, dy: -4),
    );
    bridge.handleMessage(ProtocolMessage.click(seq: 2, ts: 2, token: 't'));
    bridge.handleMessage(
      ProtocolMessage.scroll(seq: 3, ts: 3, token: 't', dx: 4, dy: -10),
    );
    bridge.handleMessage(ProtocolMessage.playPause(seq: 4, ts: 4, token: 't'));
    bridge.handleMessage(ProtocolMessage.closeActive(seq: 5, ts: 5, token: 't'));

    // Switch foreground to desktop taskbar -> Close must do nothing.
    reader.window = const ForegroundWindowInfo(
      title: '',
      className: 'Shell_TrayWnd',
      executableName: 'explorer.exe',
      processId: 100,
    );
    bridge.handleMessage(ProtocolMessage.closeActive(seq: 6, ts: 6, token: 't'));

    // Switch to Notepad -> Alt+F4.
    reader.window = const ForegroundWindowInfo(
      title: 'todo.txt - Notepad',
      className: 'Notepad',
      executableName: 'notepad.exe',
      processId: 300,
    );
    bridge.handleMessage(ProtocolMessage.closeActive(seq: 7, ts: 7, token: 't'));

    expect(
      backend.calls,
      <String>[
        'move:12.0,-4.0',
        'click',
        'scroll:4.0,-10.0',
        'playPause',
        'ctrlW',
        'altF4',
      ],
    );
  });

  test('emergency stop pauses input, releases drag, and notifies status callback', () {
    final backend = _FakePointerBackend();
    bool? notifiedPaused;
    final bridge = DesktopControlBridge(
      backend: backend,
      onStatusChanged: ({
        required bool paused,
        required bool youtubeMode,
        required String foregroundTitle,
        required bool textBoxFocused,
      }) {
        notifiedPaused = paused;
      },
    );
    addTearDown(bridge.dispose);

    bridge.handleMessage(ProtocolMessage.dragStart(seq: 1, ts: 1, token: 't'));
    expect(bridge.leftButtonHeld, isTrue);

    bridge.triggerEmergencyStop();
    expect(bridge.isPaused, isTrue);
    expect(bridge.leftButtonHeld, isFalse);
    expect(notifiedPaused, isTrue);

    bridge.handleMessage(ProtocolMessage.click(seq: 2, ts: 2, token: 't'));
    expect(backend.calls, <String>['dragStart', 'safetyRelease']);
  });

  test('YouTube guard suppresses L/J/F after I-beam click but allows volume', () {
    final backend = _FakePointerBackend();
    final reader = _FakeForegroundReader(
      const ForegroundWindowInfo(
        title: 'Demo - YouTube - Google Chrome',
        className: 'Chrome_WidgetWin_1',
        executableName: 'chrome.exe',
        processId: 200,
      ),
    );
    final bridge = DesktopControlBridge(backend: backend, windowReader: reader);
    addTearDown(bridge.dispose);

    // Click while cursor is an I-beam (e.g. YouTube search box).
    backend.beamCursor = true;
    bridge.handleMessage(ProtocolMessage.click(seq: 1, ts: 1, token: 't'));
    expect(bridge.textBoxFocused, isTrue);

    bridge.handleMessage(
      ProtocolMessage.ytSeek(seq: 2, ts: 2, token: 't', seconds: 10),
    );
    bridge.handleMessage(ProtocolMessage.ytFullscreen(seq: 3, ts: 3, token: 't'));
    bridge.handleMessage(
      ProtocolMessage.ytVolume(seq: 4, ts: 4, token: 't', delta: 1),
    );
    expect(backend.calls, <String>['click', 'volUp']);

    // Click video area (arrow cursor) -> clears text box guard so L/J/F fire again.
    backend.beamCursor = false;
    bridge.handleMessage(ProtocolMessage.click(seq: 5, ts: 5, token: 't'));
    bridge.handleMessage(
      ProtocolMessage.ytSeek(seq: 6, ts: 6, token: 't', seconds: -10),
    );
    bridge.handleMessage(ProtocolMessage.ytFullscreen(seq: 7, ts: 7, token: 't'));
    expect(
      backend.calls,
      <String>['click', 'volUp', 'click', 'keyJ', 'keyF'],
    );
  });
}
