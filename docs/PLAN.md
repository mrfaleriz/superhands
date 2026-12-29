# SuperHands — Product & Engineering Plan

**Date:** 29 December 2026
**Phase:** 0 (Plan and Setup)
**Status:** Ready for user approval

## 1. Overview

- **Product type:** Paired companion app suite — Flutter Android APK (`apps/mobile`) + Flutter Windows desktop app with installer (`apps/desktop`).
- **Target user:** Anyone on Windows 10/11 who wants touchless, local-network hand control (presentations, couch YouTube watching, desk-free navigation) without buying extra hardware or creating a cloud account.
- **Core job:** Watch one hand through the Android phone camera, recognize gestures strictly on-device, and send low-latency control commands over local Wi-Fi or phone hotspot to move, click, drag, scroll, control media, close tabs/windows, and control YouTube on Windows.
- **Privacy promise:** Camera frames never leave the phone. Only compact, versioned JSON gesture commands travel over the local network, authenticated by a per-session random pairing token. No internet, account, telemetry, or cloud servers.

## 2. Tech Choices & Verified Pinned Versions

Verified on 29 December 2026 against the Flutter release manifest, `pub.dev` API, and Google Maven.

### Core Toolchains

| Component | Version | Reason |
| --- | --- | --- |
| Flutter SDK | `3.50.4` (Dart `3.14.4`) | Single UI codebase across Android and Windows with native plugin & FFI support. |
| Android Gradle Plugin | `9.3.1` | Default template version bundled with Flutter 3.50.4. |
| Gradle | `9.5.0` | Default template version bundled with Flutter 3.50.4. |
| Kotlin Gradle Plugin | `2.4.20` | Default template version bundled with Flutter 3.50.4. |
| Java | `17` | Required by Flutter 3.50.4 Android template and AGP 9.x. |
| Android minSdk | `24` (Android 7.0) | Matches product requirement and CameraX / MediaPipe support. |
| Inno Setup | `7.1.1` (Phase 8) | Produces `SuperHands-Setup.exe` bundling runtime DLLs cleanly. |

### Active Phase 0 Dependencies

| Package | Pinned Version | Where | Reason |
| --- | --- | --- | --- |
| `flutter_lints` | `6.0.0` | `apps/mobile`, `apps/desktop`, `packages/superhands_theme` | Official Flutter recommended lint set as baseline. |
| `lints` | `6.1.0` | `packages/protocol` | Official pure-Dart lint set as baseline. |
| `meta` | `1.19.0` | `packages/protocol` | `@immutable` annotations for immutable protocol models. |
| `test` | `1.34.0` | `packages/protocol` | Unit testing pure Dart models and codecs. |

### Planned Dependencies (Added Only in Their Phase)

| Phase | Package / Artifact | Verified Version | Reason |
| --- | --- | --- | --- |
| 1 | `web_socket_channel` | `3.0.3` | WebSocket client for Android (`apps/mobile`). |
| 1 | `qr_flutter` | `4.1.0` | Generates pairing QR code on desktop (`apps/desktop`). |
| 1 | `mobile_scanner` | `7.5.1` | Camera QR code scanner on Android pairing screen. |
| 1 | `shared_preferences` | `2.5.6` | Persists paired PC record and app settings locally. |
| 1 | `crypto` | `3.0.8` | Constant-time token comparison and HMAC/SHA helpers. |
| 1 | `network_info_plus` | `8.2.2` | Assists local IP discovery alongside `dart:io` `NetworkInterface`. |
| 2 | `androidx.camera:camera-*` | `1.7.0` (verified in Phase 2) | Native Kotlin CameraX capture pipeline (front/back, lifecycle-bound). |
| 2 | `com.google.mediapipe:tasks-vision` | `1.2.3` | Newest MediaPipe release supporting `minSdk 24` (Android 7.0+) on-device tracking. |
| 2 | `permission_handler` | `13.1.1` | Explicit camera permission flow and denied/permanently-denied states. |
| 2 | `wakelock_plus` | `1.8.2` | Keeps phone screen awake during active tracking. |
| 3 | `win32` | `6.4.0` | Win32 `SendInput`, virtual-screen metrics, foreground window APIs. |
| 3 | `ffi` | `2.2.0` | Native struct allocation for Dart FFI `SendInput` calls. |
| 6 | `package_info_plus` | `10.2.2` | Reads real app version for Settings screen. |

> **Note:** Desktop WebSocket server uses `dart:io` `HttpServer` + `WebSocketTransformer` directly — zero extra server packages needed.

## 3. Monorepo Folder Tree

```text
superhands/
├── .github/
│   └── workflows/
│       └── ci.yml                       # Phase 0: analyze, test, debug APK & Windows builds
├── .gitignore
├── ACCEPTANCE.md                        # Phase-by-phase & release acceptance checklist
├── CHANGELOG.md
├── README.md
├── analysis_options.yaml                # Shared strict lint rules for all Dart/Flutter packages
├── docs/
│   └── PLAN.md                          # This document
├── packages/
│   ├── protocol/                        # Pure Dart versioned JSON message models & tests
│   │   ├── lib/
│   │   │   ├── protocol.dart
│   │   │   └── src/
│   │   │       ├── protocol_constants.dart
│   │   │       ├── protocol_exception.dart
│   │   │       ├── protocol_message.dart
│   │   │       └── pairing_payload.dart
│   │   ├── test/
│   │   │   └── protocol_test.dart
│   │   ├── analysis_options.yaml
│   │   └── pubspec.yaml
│   └── superhands_theme/                # Shared OLED theme, tokens, Inter fonts & UI state widgets
│       ├── lib/
│       │   ├── superhands_theme.dart
│       │   ├── fonts/
│       │   │   ├── Inter-Regular.ttf
│       │   │   ├── Inter-Medium.ttf
│       │   │   ├── Inter-SemiBold.ttf
│       │   │   ├── Inter-Bold.ttf
│       │   │   └── OFL.txt
│       │   └── src/
│       │       ├── superhands_colors.dart
│       │       ├── superhands_spacing.dart
│       │       ├── superhands_typography.dart
│       │       ├── superhands_theme_data.dart
│       │       └── state_panel.dart
│       ├── test/
│       │   └── superhands_theme_test.dart
│       ├── analysis_options.yaml
│       └── pubspec.yaml
├── apps/
│   ├── mobile/                          # Flutter Android app (API 24+)
│   │   ├── android/                     # Flutter 3.50.4 Kotlin Gradle runner (minSdk 24)
│   │   ├── lib/
│   │   │   └── main.dart                # Phase 0 shell wired to shared theme & protocol
│   │   ├── test/
│   │   │   └── widget_test.dart
│   │   ├── analysis_options.yaml
│   │   └── pubspec.yaml
│   └── desktop/                         # Flutter Windows app (Windows 10/11)
│       ├── windows/                     # Flutter 3.50.4 CMake/Win32 runner
│       ├── lib/
│       │   └── main.dart                # Phase 0 shell wired to shared theme & protocol
│       ├── test/
│       │   └── widget_test.dart
│       ├── analysis_options.yaml
│       └── pubspec.yaml
```

Planned additions in later phases (not created empty in Phase 0):
- `packages/gesture_engine/` (Phase 3–4): pure Dart landmark classifier, One Euro filter, dead zone, pinch hysteresis, conflict rules, hold state machine, config constants, recorded landmark fixture tests.
- `apps/mobile/android/app/src/main/kotlin/com/superhands/mobile/` (Phase 2): CameraX + MediaPipe `HandLandmarker` bridge via `MethodChannel` and `EventChannel`.
- `apps/desktop/lib/src/server/`, `input/`, `window/` (Phases 1, 3–5): WebSocket server, Win32 FFI `SendInput` dispatcher, foreground window watcher & YouTube mode detector, global hotkey `Ctrl+Alt+S`.
- `installer/superhands.iss` (Phase 8): Inno Setup script packaging `SuperHands-Setup.exe`.

## 4. UI Design System (Strictly Applied Across Both Apps)

| Token | Value | Rule |
| --- | --- | --- |
| Background | `#000000` | Pure OLED black canvas. |
| Card surface | `#121212` | Primary container surface. |
| Elevated / subtle surface | `#1E1E1E` | Nested pills, inputs, pressed states, tonal separation. |
| Brand accent (single) | `#22D3EE` | Electric cyan — active toggles, progress rings, primary CTA, success badge. |
| Text primary | `#FFFFFF` | Headings, body, key labels. |
| Text secondary | `#B3B3B3` | Subtitles, helper copy. |
| Text muted | `#7A7A7A` | Inactive/hint labels (kept >= 4.5:1 on `#000000`). |
| Destructive / error state | `#F87171` | Reserved strictly for errors & disconnected alerts. |
| Warning state | `#FBBF24` | Reserved strictly for low-light / UAC / firewall warnings. |
| Font | `Inter` (bundled TTF: 400, 500, 600, 700) | OFL licensed, shared from `packages/superhands_theme/lib/fonts/`. |
| Type scale | Display `28sp` bold, Headline `22sp` bold, Title `18sp` semibold, Body & Buttons `16sp`, Caption `14sp` | No tiny body text under 14sp. |
| Spacing scale | `4, 8, 12, 16, 24, 32, 48` | Single scale via `SuperHandsSpacing`. |
| Corner radii | Small `12`, Medium `16`, Large `24`, Pill `999` | Consistent rounded feel everywhere. |
| Borders / strokes | **None (`0px`)** | No `BorderSide`, `OutlineInputBorder`, or `Divider`. Separate purely by shade and spacing. |
| Icons | Google Material Icons — filled rounded (`Icons.*_rounded`) | Bundled via `uses-material-design: true`; no outlined icons. |
| Touch targets | Minimum `48 x 48 dp` | All buttons, toggles, icon actions, list rows. |
| Screen states | Loading, error, disconnected, success | Every screen implements explicit state views with actionable copy. |

## 5. Planned Screens

### Android App (`apps/mobile`)

1. **First-launch Gesture Guide (Phase 6):** Hinglish card carousel with simple hand animation per gesture, Skip button, reopened anytime from `?`.
2. **Pair / Connect Screen (Phase 1 — implemented):** QR scanner view (`mobile_scanner`) with live **front/back camera shifter** (`Icons.flip_camera_android_rounded`), manual IP + port + token entry card, remembered PC auto-reconnect status, clear loading / disconnected / error / success banners, Wi-Fi AP isolation & Firewall troubleshooting card.
3. **Track / Control Screen (Phase 2–5):** Full-bleed CameraX preview with hand landmark overlay, prominent **front/back camera shifter** button (`48dp`, Google Material Icon `Icons.flip_camera_android_rounded`), live gesture label pill, hold-gesture progress ring, "YouTube mode" badge (Phase 5), pause/resume indicator, low-light / hand-not-found / camera-permission-denied states, debug-only FPS badge, shortcut buttons to Guide (`?`), Practice, and Settings.
4. **Practice Mode Screen (Phase 6):** Same camera tracker, sends zero commands to PC, lights up a check tick per gesture as the user performs it correctly.
5. **Settings Screen (Phase 6):** Sensitivity slider, scroll speed slider, default camera selector (front/back), Forget PC (with confirmation), app version, troubleshooting help (including Windows admin/UAC notice).

### Windows App (`apps/desktop`)

1. **Dashboard / Pair Screen (Phase 1–5):** Pairing QR code card (local IP list, port, random session token, regenerate code button), connection status panel (waiting / phone connected / disconnected / error / paused), active foreground app & YouTube mode indicator, emergency stop banner (`Ctrl+Alt+S`), quick Firewall & AP-isolation help expandable panel.
2. **Control Settings & Help Screen (Phase 5–7):** Multi-monitor selection/virtual-screen status, sensitivity override or status readout, UAC/admin-window limitation note, Windows Firewall setup steps, startup/minimize options, app version.

## 6. Versioned JSON Protocol (`v1`)

Transport: WebSocket (`ws://<pc-ip>:<port>/ws`), PC hosts server, one authenticated phone client at a time.

### Pairing QR Payload

```json
{
  "v": 1,
  "ips": ["192.168.1.42", "192.168.137.1"],
  "port": 48921,
  "token": "<32-byte base64url random secret>",
  "pcName": "DESKTOP-HOME"
}
```

### Message Envelope

Every WebSocket text frame is UTF-8 JSON:

```json
{
  "v": 1,
  "type": "<message_type>",
  "seq": 42,
  "ts": 1767018200123,
  "token": "<pairing token>",
  "payload": {}
}
```

- `v`: integer protocol version (currently `1`). Unsupported versions return an `error` message (`UNSUPPORTED_VERSION`) and close if incompatible.
- `type`: string enum defined in `packages/protocol`:
  - Session: `hello`, `welcome`, `ping`, `pong`, `error`, `status`
  - Pointer & buttons: `cursor_move` (`dx`, `dy`), `click` (`button`: `left`), `drag_start`, `drag_move` (`dx`, `dy`), `drag_end`
  - Scrolling: `scroll` (`dx`, `dy`)
  - Media & window: `play_pause`, `close_active`
  - Control state: `control_pause`, `control_resume`, `safety_release`
  - YouTube actions: `yt_volume` (`delta`), `yt_seek` (`seconds`: `+10`/`-10`), `yt_fullscreen`
- `seq`: monotonically increasing sender sequence integer (drops stale/out-of-order cursor frames cleanly).
- `ts`: sender Unix epoch milliseconds (used to measure link latency & drop expired motion packets).
- `token`: required on client->server messages; PC validates with constant-time comparison and rejects unauthorized messages (`UNAUTHORIZED`) immediately.
- **Safety invariant:** On socket disconnect, heartbeat timeout, control pause, or hand loss (`safety_release`), desktop immediately synthesizes `MOUSEEVENTF_LEFTUP` if any button is held.

## 7. Gesture Engine Rules (Phases 3–5)

All thresholds live in a single immutable config class (`GestureConfig`):
- Stability debounce: pose must remain consistent for `N` consecutive frames before firing.
- Cursor: relative trackpad movement from 1 extended non-thumb finger, smoothed with a **One Euro filter**, plus a small radial dead zone.
- Pinch freeze: freeze cursor velocity while pinch distance is entering the pinch-forming band so clicks land accurately.
- Pinch hysteresis: measured relative to palm/hand size (`wrist -> middle_mcp`), separate `pinchStartRatio` and `pinchReleaseRatio`.
- Pinch disambiguation:
  - Second pinch within `300 ms` -> `play_pause`.
  - Pinch held over `400 ms` -> `drag_start` / `drag_move` / `drag_end`.
  - Single short pinch -> `click` (delayed up to `300 ms` to avoid firing click before double-pinch is ruled out).
- Priority order: evaluate **fist** before **pinch** so curled fingers never trigger false clicks.
- Hold gestures (fist `1.0 s`, open palm `2.0 s`, thumbs up `1.0 s`): emit continuous progress (`0.0..1.0`) for UI progress ring, fire once, and require hand release before re-arming.
- Close safety rules (desktop-enforced):
  - Title contains `"YouTube"` -> YouTube mode active.
  - Browser window (Chrome, Edge, Firefox) -> `Ctrl+W` (current tab only).
  - Other standard apps -> `Alt+F4`.
  - Desktop (`Progman`/`WorkerW`), Taskbar (`Shell_TrayWnd`), or SuperHands window -> ignored (no-op).
- YouTube text-box guard: track whether the last click targeted an input region / paused typing mode; suppress letter keys (`L`, `J`, `F`) after a pointer click into YouTube search or comment inputs until cleared by a non-text interaction or explicit resume.

## 8. Key Risks & Mitigations

| Risk | Impact | Mitigation |
| --- | --- | --- |
| Local machine lacks Flutter/Android/VS C++ build tools | Cannot compile APK/EXE locally yet | GitHub Actions CI builds debug APK (Ubuntu) and Windows EXE (Windows) on approved push; user can optionally install local toolchain. |
| Wi-Fi router AP/client isolation blocks phone->PC traffic | Pairing fails even on same SSID | Display explicit IP fallback, Windows Firewall note, and phone hotspot guidance directly on pairing screen. |
| Windows Firewall blocks incoming WebSocket port | Timeout during pairing | Help text with exact Private-network firewall steps (and later installer firewall rule prompt in Phase 8). |
| Windows UIPI blocks `SendInput` to elevated (Admin) windows | Cursor/clicks silently fail over Task Manager / Admin terminals | Show explicit note in Desktop Help and Mobile Settings explaining Windows restriction. |
| False `Close` from casual fist motion | Closes user's tab or app unexpectedly | Fist-before-pinch check, 1s hold + progress ring, hand-release re-arm, desktop/taskbar/self exclusion, `Ctrl+W` in browsers, `Ctrl+Alt+S` instant kill hotkey. |
| YouTube letter keys (`L`/`J`/`F`) typed into search box | Garbage text in search bar | Disable letter shortcuts when pointer was last used to click a text box or editable focus element (best-effort UI Automation check + click guard, documented and tested in Phase 5). |
| Low light / two hands in frame | Jittery landmarks or wrong hand tracked | Track `numHands = 1`, compute luma hint for "low light", show clear hints, apply One Euro filter + dead zone. |
| Phone heat & battery drain over 30 min | Thermal throttling / lower FPS | Moderate CameraX analysis resolution, GPU/CPU delegate fallback, drop stale frames (`STRATEGY_KEEP_ONLY_LATEST`), release camera on lifecycle pause. |
| Unsigned Windows EXE triggers SmartScreen | User hesitation during install | Document clearly in README and Phase 8 release notes; verify via SHA-256 checksums in release assets. |

## 9. Later (Out of Scope for v1)

Ideas intentionally excluded so v1 stays focused and reliable:
- iOS / macOS / Linux support
- Multi-hand gestures or two-user control
- Custom user-remapped gesture macros
- Cloud relay / remote internet control
- Code-signing certificate purchase / Microsoft Store submission
