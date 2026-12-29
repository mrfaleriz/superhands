# SuperHands — Acceptance Checklist

Every item starts unchecked and is marked `[x]` only with proof (command output, test result, CI run URL, or screenshot). Items that require physical Android/Windows hardware are explicitly marked for user testing.

## Phase 0: Plan and Setup

- [x] `docs/PLAN.md` approved by user (screens, folder tree, protocol, risks, UI tokens, pinned versions)
- [x] `ACCEPTANCE.md` created with full phase criteria
- [x] Monorepo structure created (`apps/mobile`, `apps/desktop`, `packages/protocol`, `packages/superhands_theme`, `docs`, `.github/workflows`)
- [x] Shared OLED theme (`#000000` background, `#121212` cards, single accent `#22D3EE`, Inter bundled, zero strokes, filled rounded icons, 48dp targets, spacing scale)
- [x] Shared strict lint rules (`analysis_options.yaml`) applied to all packages and apps
- [x] Dependency versions pinned (verified against Flutter 3.50.4 / pub.dev / Google Maven)
- [x] `.github/workflows/ci.yml` configured to analyze, test, build debug APK (Ubuntu), and build Windows app (Windows)
- [ ] Both empty apps pass `flutter analyze` and unit/widget tests
- [ ] Debug APK builds cleanly
- [ ] Windows app builds cleanly

## Phase 1: Wi-Fi Connection

- [ ] PC displays QR code with local IP addresses, port, random secret token, and PC name (code written; awaiting build/test run)
- [ ] Phone scans QR code (with front/back camera shifter), pairs, remembers PC, and auto-reconnects (code written; awaiting build/test run)
- [ ] Manual IP, port, and token entry works as backup (code written; awaiting build/test run)
- [ ] PC rejects messages missing or mismatching the token (code + loopback test written; awaiting test run)
- [ ] PC accepts one phone at a time (code + loopback test written; awaiting test run)
- [ ] Heartbeat detects lost link promptly and updates both UIs (code + loopback test written; awaiting test run)
- [x] Help text explains Windows Firewall and AP/client-isolation Wi-Fi networks (shared `NetworkHelpCard` included in both apps)
- [ ] (Device) Reconnects cleanly after toggling phone Wi-Fi off and on

## Phase 2: Camera and Hand Tracking

- [ ] Camera permission flow with clear denied & permanently-denied states (code written; awaiting build/device check)
- [ ] Front and back camera switch button works live (code written; awaiting build/device check)
- [ ] Live camera preview renders with hand landmark overlay points (code written; awaiting build/device check)
- [ ] Mirroring and rotation match portrait and landscape for both cameras (code + projection unit test written; awaiting device check)
- [ ] Screen stays awake during active tracking (`wakelock_plus` wired; awaiting device check)
- [ ] Camera releases when app goes to background and resumes cleanly (lifecycle observer + unbind wired; awaiting device check)
- [ ] "Hand not found" and "Low light" hints appear appropriately (code written; awaiting device check)
- [ ] Debug build displays live FPS (`kDebugMode` FPS pill wired; awaiting build/device check)
- [ ] (Device) Tracking works on front and back cameras in portrait and landscape

## Phase 3: Cursor, Click and Drag

- [ ] One non-thumb finger moves cursor relatively (trackpad mode) with One Euro filter & dead zone (code + unit tests written; awaiting test run)
- [ ] Pinch once performs left click; cursor freezes while pinch is forming (code + unit tests written; awaiting test run)
- [ ] Pinch and hold performs drag, releasing drops cleanly (code + unit tests written; awaiting test run)
- [ ] Sensitivity slider adjusts cursor speed immediately (code written; awaiting device check)
- [ ] Multi-monitor virtual desktop coordinate bounds supported (code + negative-origin unit test written; awaiting Windows test)
- [ ] Live label shows detected gesture (code written; awaiting device check)
- [ ] Link loss or hand loss immediately releases any held mouse button (code + unit tests written; awaiting device check)
- [ ] (Device) Open a folder's menu item and drag a window using only hand; target < 150 ms delay on good Wi-Fi

## Phase 4: Scroll, Double Pinch, Close, Pause

- [ ] Two-finger scroll works vertically and horizontally (code + unit tests written; awaiting test run)
- [ ] Double pinch within 300 ms sends Play / Pause media key (code + unit tests written; awaiting test run)
- [ ] Fist held 1 second shows progress ring and sends Close once (needs release to re-arm) (code + unit tests written; awaiting test run)
- [ ] Close sends `Ctrl+W` in browsers and `Alt+F4` in standard apps (code + unit tests written; awaiting Windows test)
- [ ] Close is ignored on desktop, taskbar, and SuperHands itself (code + unit tests written; awaiting Windows test)
- [ ] Open palm (5 fingers) held 2 seconds shows progress ring and pauses/resumes gesture control (code + unit tests written; awaiting test run)
- [ ] PC hotkey `Ctrl+Alt+S` stops gesture control instantly (global Win32 hotkey isolate + status sync written; awaiting Windows test)
- [ ] Pure Dart unit tests cover every gesture, threshold, hysteresis, and conflict (including fist-before-pinch) (written; awaiting test run)
- [ ] (Device) Casual hand motion never triggers Close

## Phase 5: YouTube Mode

- [ ] YouTube detection works in Chrome, Edge, and Firefox window titles (code + unit tests written; awaiting Windows test)
- [ ] Three fingers up/down adjusts volume (code + unit tests written; awaiting device check)
- [ ] Three fingers right/left seeks forward/back 10 seconds (`L` / `J`) (code + unit tests written; awaiting device check)
- [ ] Thumbs up held 1 second toggles fullscreen (`F`) with progress ring (code + unit tests written; awaiting device check)
- [ ] "YouTube mode" badge appears on the phone when active (code written; awaiting device check)
- [ ] Letter keys (`L`, `J`, `F`) are suppressed when pointer was last used to focus a text box (e.g., search) (I-beam click guard + unit test written; awaiting Windows test)
- [ ] (Device) Every YouTube gesture works in normal and fullscreen view

## Phase 6: Gesture Guide and Practice

- [ ] Gesture guide opens on first launch with Skip and reopens from `?` button (code + widget test written; awaiting build/device check)
- [ ] One card per gesture with simple hand animation in easy Hinglish (all 10 cards + animated painter written; awaiting device check)
- [ ] Practice mode shows a check tick when gesture is performed correctly and sends nothing to PC (offline screen + matcher test written; awaiting device check)
- [ ] Settings include sensitivity, scroll speed, default camera, forget PC, and real app version (code + store test written; awaiting device check)
- [ ] (Device) A new user can learn every gesture from the guide + practice without external help

## Phase 7: Polish and Testing

- [x] Every screen audited statically against UI rules (OLED `#000000`, `#121212` cards, single `#22D3EE` accent, bundled Inter font, zero borders/strokes, 100% Google Material Icons filled rounded, `48 dp` minimum touch targets via theme defaults)
- [x] Admin/UAC Windows input restriction clearly shown in help text (both `NetworkHelpCard` on PC/phone and Mobile `SettingsPage`)
- [x] Custom transparent, tightly cropped gesture PNG assets (`10/10`) added to `apps/mobile/assets/images/gestures/`, credited in `CREDITS.md`, and wired into the Hinglish Gesture Guide
- [ ] (Device) Visual polish check on real Android and Windows screens (spacing, text scale, dark OLED contrast)
- [ ] (Device) Low light behavior verified
- [ ] (Device) Two hands in view behavior verified (single-hand tracking stays stable)
- [ ] (Device) Sudden disconnect releases held buttons and updates status
- [ ] (Device) Phone lock and unlock behavior verified (camera releases & resumes cleanly)
- [ ] (Device) Incoming call interruption verified (camera releases on `inactive`/`paused` & held buttons drop)
- [ ] (Device) PC sleep and wake behavior verified (heartbeat detects loss & phone auto-reconnects)
- [ ] (Device) 30-minute continuous session heat & battery check completed

## Phase 8: GitHub Release Builds

- [x] Version tag (`v*.*.*`) workflow configured in `.github/workflows/release.yml` (tests -> signed release APK + Windows build -> GitHub Releases)
- [x] Inno Setup script (`installer/superhands.iss`) created to package `SuperHands-Setup.exe` with staged MSVC runtime DLLs and Private-network firewall rule
- [x] Android keystore loaded strictly from GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) with exact setup steps in `README.md`
- [x] Release workflow generates `SHA256SUMS.txt` and attaches APK, `SuperHands-Setup.exe`, and checksums to GitHub Releases
- [x] `README.md` covers install, pairing, gestures, troubleshooting, unsigned EXE SmartScreen warning, and keystore setup
- [x] `CHANGELOG.md` updated for Phases 0–8
- [ ] (Release) User approves GitHub push, adds the 4 Android keystore secrets, and pushes tag `v1.0.0`
- [ ] (Device) Fresh phone and PC install from the published release and pair end-to-end
