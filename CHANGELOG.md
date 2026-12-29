# Changelog

All notable changes to SuperHands are documented here.

## [1.0.0-rc1] - 2026-12-29

### Added (Phase 8: GitHub Release Builds)
- Configured Android release signing via untracked `key.properties` in `apps/mobile/android/app/build.gradle.kts`.
- Added Inno Setup script `installer/superhands.iss` packaging `SuperHands-Setup.exe` with runtime DLLs, desktop shortcut option, and Private-network TCP `48921` firewall rule (removed on uninstall).
- Added `.github/workflows/release.yml` triggered by `v*.*.*` tags: tests -> signed release APK (Ubuntu) + MSVC CRT DLL staging & Inno Setup installer (Windows) -> GitHub Release with `SHA256SUMS.txt`.
- Rewrote `README.md` with install steps, unsigned EXE SmartScreen warning, pairing, gesture table, troubleshooting, and exact Android keystore / GitHub Secrets setup guide.

## [0.8.0-phase7] - 2026-12-29

### Added
- Generated, chroma-keyed (transparent RGBA, zero background), and tightly auto-cropped 10 custom cyan/white gesture PNG assets in `apps/mobile/assets/images/gestures/` with `CREDITS.md`.
- Wired transparent gesture PNG assets into `AnimatedHandIllustration` inside the Hinglish Gesture Guide (removing duplicate baked-in hold rings for cleaner composition).
- Added explicit Windows Administrator / UAC (`UIPI`) simulated-input restriction notice to both the shared `NetworkHelpCard` and mobile `SettingsPage`.
- Guarded empty `buildNumber` formatting in `SettingsPage`.
- Completed static UI-rule audit across all packages and apps and updated `ACCEPTANCE.md` with the Phase 7 real-device test checklist.

## [0.7.0-phase6] - 2026-12-29

### Added
- Phase 6 gesture guide, offline practice mode, and settings (`apps/mobile`).
- Pinned `package_info_plus: 10.2.2` for real app version display.
- `GestureGuidePage` opening automatically on first launch with Skip and reopenable from `?` on both Home and Tracking screens, featuring 10 easy Hinglish cards with custom `AnimatedHandIllustration` animations.
- `PracticeModePage` verifying all 10 gestures offline with a check tick (`Sahi kiya!`) and front/back camera shifter — zero connection dependency, sends nothing to PC.
- `SettingsPage` with cursor sensitivity, scroll speed, default camera (Front / Back), guide/practice links, Forget PC confirmation, and dynamic app version.
- Added `guide_and_settings_test.dart`.

## [0.6.0-phase5] - 2026-12-29

### Added
- Phase 5 YouTube mode for Chrome, Edge, and Firefox.
- `packages/gesture_engine`: YouTube-gated three-finger volume (`±1`) and 10s seek (`±10`) with cooldowns and One Euro smoothing, plus thumbs-up `1 s` hold fullscreen with progress ring and release-to-rearm.
- `packages/protocol`: typed builders for `ytVolume`, `ytSeek`, `ytFullscreen`, and `textBoxFocused` in `status`.
- `apps/desktop`: `isYouTubeBrowserWindow`, `500 ms` foreground window watcher, `onClientConnected` initial status sync, Win32 `IDC_IBEAM` cursor check on click to suppress `L`/`J`/`F` when a text box is focused (while keeping media volume active), manual clear chip on desktop, and unit tests.
- `apps/mobile`: live **YouTube mode** and **L/J/F paused (typing)** badges and YouTube event dispatch.

## [0.5.0-phase4] - 2026-12-29

### Added
- Phase 4 scroll, double pinch Play/Pause, fist Close with safety rules, open palm pause/resume, and PC hotkey `Ctrl+Alt+S`.
- `packages/gesture_engine`: two-finger vertical/horizontal scroll, deferred 300ms single-click vs double-pinch Play/Pause, fist 1s hold Close (release to re-arm), open palm 2s hold pause/resume, hold progress values, `setPaused`, and conflict unit tests.
- `packages/protocol`: typed builders for `scroll`, `playPause`, `closeActive`, `controlPause`, `controlResume`, and `status`.
- `apps/desktop`: `WindowsForegroundWindowReader` + `decideCloseAction` (ignores desktop/taskbar/SuperHands, `Ctrl+W` in browsers, `Alt+F4` otherwise), dedicated-isolate `GlobalStopHotkey` (`Ctrl+Alt+S`), Win32 wheel/hwheel/media/shortcut input, desktop pause/resume button, and status push back to phone.
- `apps/mobile`: center hold progress ring (`_HoldProgressRing`), deferred click flush timer, remote pause sync, and expanded `ControlSettingsStore`.

## [0.4.0-phase3] - 2026-12-29

### Added
- Phase 3 cursor, click, and drag control.
- Pure Dart `packages/gesture_engine`: centralized `GestureConfig`, One Euro 1D/2D filter, dead zone, fist-before-pinch priority, pinch hysteresis & cursor freeze while forming, single non-thumb finger cursor movement, pinch click & drag (> 400 ms), safety release on hand loss, and recorded landmark unit tests.
- `packages/protocol`: typed builders for `cursorMove`, `click`, `dragStart`, `dragMove`, `dragEnd`, and `safetyRelease`.
- `apps/desktop`: `win32 6.4.0` + `ffi 2.2.0` `WindowsInputDispatcher` with multi-monitor virtual-desktop coordinate normalization (`MOUSEEVENTF_VIRTUALDESK`), `DesktopControlBridge` safety release on disconnect, live action & monitor summary card, and unit tests.
- `apps/mobile`: `ControlSettingsStore` (persisted sensitivity slider), live gesture label pill, gesture dispatch over authenticated WebSocket, and safety release on link drop, background pause, camera switch, or screen exit.
- Added `packages/gesture_engine` analyze and test step to `.github/workflows/ci.yml`.

## [0.3.0-phase2] - 2026-12-29

### Added
- Phase 2 camera and on-device hand tracking (Android).
- Bundled offline MediaPipe `hand_landmarker.task` float16 model (`7.8 MB`) in `apps/mobile/android/app/src/main/assets/` with `noCompress += "task"`.
- Added CameraX `1.7.0` and MediaPipe `tasks-vision:1.5.0` dependencies in `apps/mobile/android/app/build.gradle.kts`.
- Native Kotlin bridge (`HandLandmarkerEngine.kt`, `HandCameraController.kt`, `HandCameraPlatformView.kt`, `MainActivity.kt`): single-hand tracking, GPU-to-CPU delegate fallback, upright rotation + front-camera mirroring matched to `PreviewView`, low-light luma hint with hysteresis, smoothed FPS, `DisplayListener` rotation updates, and explicit `LifecycleRegistry` control.
- Flutter tracking UI (`HandTrackingPage`, `HandTrackingService`, `HandLandmarkFrame`, `HandLandmarkPainter`): camera permission denied & permanently-denied states (`permission_handler 13.1.1`), prominent front/back camera shifter (`Icons.flip_camera_android_rounded`), `FILL_CENTER` landmark overlay, `wakelock_plus 1.8.2`, background camera release, hand-not-found & low-light hints, and debug-only FPS badge.
- Added unit tests for landmark parsing and `FILL_CENTER` projection (`hand_tracking_test.dart`).

## [0.2.0-phase1] - 2026-12-29

### Added
- Phase 1 Wi-Fi pairing & WebSocket transport using Google Material Icons (`Icons.*_rounded`) throughout.
- `packages/protocol`: `TokenSecurity` (CSPRNG token generator + constant-time comparator) and typed `hello`, `welcome`, `ping`, `pong`, and `error` builders with unit tests.
- `packages/superhands_theme`: shared `NetworkHelpCard` for Windows Firewall and Wi-Fi AP/client isolation guidance.
- `apps/desktop`: `NetworkDiscovery`, `PairingStore`, single-client authenticated `DesktopWsServer` (heartbeat timeout, token rotation, `BUSY` rejection), OLED QR dashboard (`qr_flutter 4.1.0`), copyable manual backup, and loopback integration tests.
- `apps/mobile`: `PairedPcStore`, auto-reconnecting `PcConnectionService` (`web_socket_channel 3.0.3`, RTT ping, fatal-auth handling), `QrScannerPage` (`mobile_scanner 7.5.1`) with live front/back camera shifter, manual backup form, and loopback + widget tests.

## [0.1.0-phase0] - 2026-12-29

### Added
- Phase 0 product and engineering plan (`docs/PLAN.md`) and checklist (`ACCEPTANCE.md`).
- Monorepo scaffold: `apps/mobile`, `apps/desktop`, `packages/protocol`, `packages/superhands_theme`.
- Shared OLED design system (`#000000`, `#121212`, `#22D3EE`), bundled Inter v4.1 static fonts, spacing scale, and zero-stroke component theme.
- Initial pure Dart protocol envelope, message types, and pairing payload models with unit tests.
- Strict shared lint rules (`analysis_options.yaml`) and GitHub Actions CI workflow for debug APK and Windows builds.
