import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_desktop/src/window/foreground_window_service.dart';

void main() {
  test('ignores desktop, taskbar, SuperHands itself, and empty window', () {
    expect(
      decideCloseAction(
        const ForegroundWindowInfo(
          title: 'Program Manager',
          className: 'Progman',
          executableName: 'explorer.exe',
          processId: 100,
        ),
        selfProcessId: 999,
      ),
      CloseDecision.ignore,
    );
    expect(
      decideCloseAction(
        const ForegroundWindowInfo(
          title: '',
          className: 'Shell_TrayWnd',
          executableName: 'explorer.exe',
          processId: 100,
        ),
        selfProcessId: 999,
      ),
      CloseDecision.ignore,
    );
    expect(
      decideCloseAction(
        const ForegroundWindowInfo(
          title: 'SuperHands',
          className: 'FLUTTER_RUNNER_WIN32_WINDOW',
          executableName: 'superhands_desktop.exe',
          processId: 999,
        ),
        selfProcessId: 999,
      ),
      CloseDecision.ignore,
    );
    expect(
      decideCloseAction(ForegroundWindowInfo.empty, selfProcessId: 999),
      CloseDecision.ignore,
    );
  });

  test('sends Ctrl+W for Chrome, Edge, and Firefox and Alt+F4 for standard apps', () {
    for (final exe in <String>['chrome.exe', 'msedge.exe', 'firefox.exe']) {
      expect(
        decideCloseAction(
          ForegroundWindowInfo(
            title: 'Example - Browser',
            className: 'Chrome_WidgetWin_1',
            executableName: exe,
            processId: 200,
          ),
          selfProcessId: 999,
        ),
        CloseDecision.closeTabCtrlW,
      );
    }

    expect(
      decideCloseAction(
        const ForegroundWindowInfo(
          title: 'notes.txt - Notepad',
          className: 'Notepad',
          executableName: 'notepad.exe',
          processId: 300,
        ),
        selfProcessId: 999,
      ),
      CloseDecision.closeWindowAltF4,
    );
  });

  test('detects YouTube mode in Chrome, Edge, and Firefox only', () {
    for (final (String exe, String title) in <(String, String)>[
      ('chrome.exe', 'Music Video - YouTube - Google Chrome'),
      ('msedge.exe', 'YouTube - Microsoft Edge'),
      ('firefox.exe', 'Tutorial - YouTube — Mozilla Firefox'),
    ]) {
      expect(
        isYouTubeBrowserWindow(
          ForegroundWindowInfo(
            title: title,
            className: 'Chrome_WidgetWin_1',
            executableName: exe,
            processId: 400,
          ),
        ),
        isTrue,
      );
    }

    expect(
      isYouTubeBrowserWindow(
        const ForegroundWindowInfo(
          title: 'youtube-notes.txt - Notepad',
          className: 'Notepad',
          executableName: 'notepad.exe',
          processId: 500,
        ),
      ),
      isFalse,
    );
  });
}
