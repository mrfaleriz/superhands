# SuperHands

Control a Windows 10/11 PC with your hand using an Android phone camera over local Wi-Fi or phone hotspot.

**Privacy first:** camera frames stay strictly on the phone. Only compact, authenticated JSON gesture commands travel over your local Wi-Fi network. No internet, account, telemetry, or cloud server.

## Requirements

- **Phone:** Android 7.0 (API 24) or newer with front or back camera
- **PC:** Windows 10 or Windows 11 (64-bit)
- **Network:** Same Wi-Fi network or your phone's hotspot

## Install

Download the latest files from the **GitHub Releases** page and verify them against `SHA256SUMS.txt`:

- **Android:** `SuperHands-Android-v<version>.apk`
  1. Copy/download the APK onto your phone and open it.
  2. Allow **Install unknown apps** for your browser or file manager if prompted.
  3. Open **SuperHands** — the quick Hinglish Gesture Guide launches automatically on first run (you can tap **Skip** anytime or reopen it from **`?`**).
- **Windows:** `SuperHands-Setup.exe`
  1. Double-click `SuperHands-Setup.exe` and follow the installer.
  2. Keep the **Allow SuperHands through Windows Firewall on Private networks (TCP port 48921)** option checked so your phone can connect immediately.
  3. Launch **SuperHands** from the Start Menu or Desktop shortcut.

> **Unsigned EXE warning (Windows SmartScreen):** `SuperHands-Setup.exe` is not yet signed with a paid EV code-signing certificate. Windows SmartScreen may show **"Windows protected your PC"** — click **More info** -> **Run anyway** only after verifying you downloaded it from this repository's official Releases page and that its SHA-256 matches `SHA256SUMS.txt`:
>
> ```powershell
> Get-FileHash .\SuperHands-Setup.exe -Algorithm SHA256
> ```

## Pair & Start Controlling

1. Connect both your PC and Android phone to the same Wi-Fi network (or turn on your phone's hotspot and connect your PC to it).
2. Open **SuperHands** on Windows — a QR code appears with your local IP(s), port, and random secret pairing code.
3. Open **SuperHands** on Android and tap **Scan QR code** (use the top-right camera flip icon to switch between front and back cameras).
   - If the camera can't scan the code, type the **IP address**, **Port**, and **Pairing code** under **Manual entry backup**.
4. Once both apps show **Connected**, tap **Camera** on your phone.
5. Want to learn safely first? Tap **Practice** — it shows a check tick (`Sahi kiya!`) for each gesture and sends **nothing** to your PC.

## Gestures

| Gesture | Action |
| --- | --- |
| Any 1 finger (except thumb) moving | Move cursor (trackpad relative + One Euro smoothing) |
| 2 fingers moving | Scroll vertically or horizontally |
| Thumb + index pinch once | Click (left click; cursor freezes while pinch forms) |
| Pinch and hold (> 400 ms) | Drag, release to drop |
| Pinch twice quickly (<= 300 ms) | Play / Pause media key |
| Fist held 1 second | Close (`Ctrl+W` in browsers, `Alt+F4` in apps; ignored on Desktop, Taskbar, and SuperHands) |
| Open palm (5 fingers) held 2 seconds | Pause or resume gesture control |
| 3 fingers up / down *(YouTube mode)* | Volume up / down |
| 3 fingers right / left *(YouTube mode)* | Seek forward / back 10 seconds (`L` / `J`) |
| Thumbs up held 1 second *(YouTube mode)* | Fullscreen toggle (`F`) |

- **Emergency stop:** press **`Ctrl+Alt+S`** on Windows anytime to stop control and release any held mouse button immediately.
- **YouTube text-box guard:** when a pointer click targets a text input (I-beam cursor, e.g. YouTube search), letter shortcuts (`L`, `J`, `F`) are paused automatically while media volume keys keep working. Click the video area or tap the desktop chip to re-enable.

## Troubleshooting

- **Phone cannot reach PC (Windows Firewall):** Open Windows Security -> Network -> set Wi-Fi profile to **Private**, and allow `SuperHands` inbound TCP port `48921` on Private networks.
- **Wi-Fi blocks phone-to-PC traffic (AP / Client isolation):** Hostel, college, office, and guest Wi-Fi routers often isolate devices. Switch to your phone hotspot and connect the PC to it.
- **Cursor/clicks ignored on an app (Admin/UAC):** Windows UIPI blocks simulated input to elevated (Administrator) apps like Task Manager or Admin terminals. Use your regular mouse/keyboard on those windows.
- **Hand not tracking well / low light:** Add light in front of your hand, keep one hand clearly visible in frame, or switch between **Front** and **Back** camera.
- **Reconnect after Wi-Fi toggle or PC sleep:** Wait a few seconds — the phone reconnects automatically; you can also tap **Reconnect** on the phone or **Refresh IPs** on the PC.

## Android Release Keystore Setup (GitHub Secrets)

Keep **one** permanent keystore across all releases so users can install updates without uninstalling. **Never commit `.jks`, `.keystore`, or `key.properties` files to Git.**

1. Generate a keystore locally (requires JDK 17 `keytool`):

   ```powershell
   keytool -genkey -v -keystore upload-keystore.jks -storetype JKS `
     -keyalg RSA -keysize 2048 -validity 10000 -alias superhands
   ```

2. Back up `upload-keystore.jks` and your passwords in a safe password manager / offline backup. If lost, future APKs cannot update existing installs.

3. Base64-encode the keystore file into your clipboard:

   - **Windows PowerShell:**
     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes(".\upload-keystore.jks")) | Set-Clipboard
     ```
   - **macOS / Linux:**
     ```bash
     base64 -w 0 upload-keystore.jks
     ```

4. In your GitHub repo go to **Settings -> Secrets and variables -> Actions -> New repository secret** and add these 4 exact secrets:

   | Secret name | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | Base64 string of `upload-keystore.jks` |
   | `ANDROID_KEYSTORE_PASSWORD` | Store password you chose in step 1 |
   | `ANDROID_KEY_ALIAS` | `superhands` (or your chosen alias) |
   | `ANDROID_KEY_PASSWORD` | Key password you chose in step 1 |

5. Create and push a semantic version tag to trigger `.github/workflows/release.yml`:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

   GitHub Actions runs all tests, builds the signed release APK (Ubuntu runner), builds `SuperHands-Setup.exe` with Inno Setup and MSVC runtime DLLs (Windows runner), generates `SHA256SUMS.txt`, and publishes all files to GitHub Releases.

## Repository Layout

- `apps/mobile` — Flutter Android app (API 24+, CameraX + MediaPipe Hand Landmarker offline model)
- `apps/desktop` — Flutter Windows app (WebSocket server + Win32 FFI `SendInput` + `Ctrl+Alt+S` hotkey)
- `packages/protocol` — Pure Dart versioned JSON protocol v1 models and token security
- `packages/gesture_engine` — Pure Dart gesture engine, One Euro filter, thresholds, and fixture tests
- `packages/superhands_theme` — Shared OLED `#000000` / `#121212` / `#22D3EE` design system, bundled Inter v4.1 font, and reusable widgets
- `installer/superhands.iss` — Inno Setup installer script producing `SuperHands-Setup.exe`
- `.github/workflows/ci.yml` & `release.yml` — Automated CI and tag-triggered release pipelines
- `docs/PLAN.md` & `ACCEPTANCE.md` — Architecture plan and tracked acceptance checklist

## Credits & Licenses

- **Inter font v4.1** — SIL Open Font License 1.1 (`packages/superhands_theme/lib/fonts/OFL.txt`)
- **Gesture guide illustrations** — Custom transparent artwork (`apps/mobile/assets/images/CREDITS.md`)
- **MediaPipe Hand Landmarker (`hand_landmarker.task`)** — Apache License 2.0 (Google AI Edge / MediaPipe)
- **Icons** — Google Material Icons Rounded (bundled with Flutter Material design)
