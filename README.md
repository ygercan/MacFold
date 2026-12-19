# MacFold

A lightweight, native macOS menu bar utility that smoothly applies real-time **Gaussian Blur** and gradual display dimming driven by your MacBook's lid hinge angle.

> Brings the fold-angle privacy transition experience to Apple Silicon MacBooks.

## Features

- **True Pixel Blur (`90° → 35°`):** Renders genuine WindowServer Gaussian blur without washing out colors, featuring a smoothstep entry fade from `0 → 6 px`.
- **Stage-2 Dimming & Hardware Backlight (`40° → 20°`):** Gradually fades to black and lowers the built-in display backlight via `DisplayServices.framework` while respecting manual brightness adjustments.
- **Auto Cursor Hiding:** Hides the cursor once blur reaches 20% (or dim reaches 5%) and restores it immediately when opening the lid.
- **Sleep / Wake Friendly:** Always wakes crisp and clear; privacy resumes once you move the lid by `3°+` or open past the start angle.
- **Ultra-Low Power:** Adaptive polling — `120 Hz` while moving (`60 Hz` in Low Power Mode) and `4 Hz` with timer coalescing when idle.
- **Built-in Display Only:** Leaves external monitors untouched.
- **Liquid Glass UI:** Compiled with the macOS 26 SDK for native Liquid Glass and concentric continuous corners on macOS 26+, with a clean `.continuous` fallback on macOS 15 Sequoia.
- **Launch at Login:** Optional native `SMAppService` integration (off by default; offered during onboarding and in Settings).
- **Privacy First:** Zero telemetry, zero screen recording, and zero background network activity by default. Check for updates manually anytime, or opt in to weekly automatic update checks in Settings.
- **Safety Fail-Safes:** Restores hardware backlight brightness and cursor visibility on quit, sleep, `SIGINT`/`SIGTERM`, and abrupt termination (`atexit`).

## Requirements

- **Apple Silicon MacBook** (with internal lid angle HID sensor)
- **macOS 15.0 (Sequoia) or later**
- No Accessibility permission required

## Installation

### Option 1: Homebrew (Recommended)

```bash
brew install --cask ygercan/tap/macfold
```

To upgrade later:

```bash
brew upgrade --cask macfold
```

The tap verifies the release SHA-256 checksum and automatically clears `com.apple.quarantine` via `postflight_steps` (since Homebrew 6+ removed `--no-quarantine`), so ad-hoc signed builds launch cleanly without Gatekeeper warnings.

### Option 2: Direct Download (DMG / ZIP)

1. Download the latest `MacFold-v*.dmg` (or `.zip`) from [GitHub Releases](https://github.com/ygercan/MacFold/releases/latest).
2. Drag `MacFold.app` into `/Applications`.
3. **First launch on macOS 15+ (ad-hoc signed build):** Click **Done** on the Gatekeeper dialog, then open **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```bash
   xattr -cr /Applications/MacFold.app
   ```

## Why Not on the Mac App Store?

MacFold uses low-level WindowServer blur, dynamic hardware backlight control, and direct lid-angle HID sensor access outside the App Sandbox. See [ARCHITECTURE.md](ARCHITECTURE.md) for technical details.

## Building from Source

```bash
git clone https://github.com/ygercan/MacFold.git
cd MacFold

# Run pure-Swift domain unit tests
swift test

# Build MacFold.app (arm64)
./scripts/build.sh

# Build App + ZIP + DMG + SHA-256 checksums
CREATE_ZIP=1 CREATE_DMG=1 ./scripts/build.sh
```

Release artifacts are written to `build/`.

## Architecture

MacFold follows a three-layer Swift Package Manager architecture:

- **`MacFoldCore`** — Pure Swift domain layer (zero AppKit/IOKit/CoreGraphics dependencies, tested in `MacFoldCoreTests`): `MacFoldSettings`, `MacFoldSettingsStore` (preserving v1.0.0 `UserDefaults` keys), `LidAngleFilter`, `LidEffectCalculator`, `WakeGuard`, `SemanticVersion`, `GitHubReleaseURLParser`, `UpdateCheckScheduler`.
- **System Adapters (`Sources/MacFold/System`)** — `LidAngleReader`, `DisplayBrightnessController`, `BlurOverlayWindow`, `CursorHider`, `CGSPrivateAPI`, `NSScreen+DisplayID`, `LaunchAtLoginService`, `SystemLifecycleObserver`, `GitHubUpdateChecker`.
- **Coordinator & UI (`Sources/MacFold/Coordinator`, `UI`)** — `MacFoldCoordinator`, `LiquidGlassStyles`, `MenuBarView`, `SettingsView`, `OnboardingView`, `AppWindowController`.

## License

MIT License — see [LICENSE](LICENSE).
