# MacFold — Technical Architecture & System Dependencies

This document records the public and private macOS APIs, three-layer SwiftPM architecture, hardware requirements, and distribution model used by MacFold.

## 1. Module Architecture

MacFold uses Swift Package Manager (`swift-tools-version: 6.0`, Swift 5 language mode, `macOS 15.0+`):

- **`Sources/MacFoldCore/`** — Pure Swift domain logic with zero AppKit, IOKit, or CoreGraphics dependencies:
  - `MacFoldSettings` / `MacFoldSettingsStore` (preserves v1.0.0 `UserDefaults` keys for seamless upgrades)
  - `LidAngleFilter` (adaptive low-pass smoothing: `alpha = 0.35` fast / `0.14` slow)
  - `LidEffectCalculator` (stage-1 Gaussian blur, stage-2 dimming, `0 → 6 px` smoothstep entry fade, cursor threshold)
  - `WakeGuard` (`3.0°` post-wake deadzone)
  - `SemanticVersion`, `GitHubReleaseURLParser`, `UpdateCheckScheduler`
- **`Tests/MacFoldCoreTests/`** — Unit test suite executed on every PR via `swift test`.
- **`Sources/MacFold/System/`** — Hardware & macOS adapters (`LidAngleReader`, `DisplayBrightnessController`, `BlurOverlayWindow`, `CursorHider`, `CGSPrivateAPI`, `LaunchAtLoginService`, `SystemLifecycleObserver`, `GitHubUpdateChecker`).
- **`Sources/MacFold/Coordinator/`** — `@MainActor` `MacFoldCoordinator` orchestrating adaptive polling, sleep/wake/reconnect recovery, live metric throttling, and fail-safe cleanup.
- **`Sources/MacFold/UI/`** — Native SwiftUI Liquid Glass (`macOS 26+` SDK) views with `macOS 15` `.continuous` fallbacks (`MenuBarView`, `SettingsView`, `OnboardingView`, `AppWindowController`, `LiquidGlassStyles`).

## 2. System API Inventory

| Feature | Method / Symbol | API Type | Description |
|---|---|---|---|
| **True Gaussian Blur** | `CGSMainConnectionID`, `CGSSetWindowBackgroundBlurRadius` | Private API (SkyLight / CoreGraphics) | Applies real WindowServer pixel blur behind the overlay window instead of washed-out `NSVisualEffectView` translucency. |
| **Hardware Backlight** | `DisplayServicesGetBrightness`, `DisplayServicesSetBrightness` | Private Framework (`DisplayServices.framework`) | Loaded dynamically via `dlopen` / `dlsym`; dims the built-in display backlight below `dimStartAngle` while respecting user adjustments. |
| **Lid Angle Sensor** | `IOHIDManagerCreate`, `IOHIDDeviceOpen`, `IOHIDDeviceGetReport` | Public IOKit (`IOKit.hid`) | Reads the Apple Lid Angle Sensor (`VendorID: 0x05AC`, `ProductID: 0x8104`, `UsagePage: 0x0020`, `Usage: 0x008A`, report ID `1`). |
| **Background Cursor Control** | `CGSSetConnectionProperty(..., "SetsCursorInBackground", true)` + `CGDisplayHideCursor` | Private API + Public CoreGraphics | Hides the cursor once blur reaches 20% or dim reaches 5% and restores it reliably on open/exit. |

## 3. Compatibility & Requirements

- **Architecture:** Apple Silicon (`arm64`) MacBooks (M1 / M2 / M3 / M4 and later with lid angle HID sensor).
- **OS:** `macOS 15.0 (Sequoia)` or later, compiled on `macos-26` (Xcode 26 SDK) for native Liquid Glass chrome on macOS 26+.
- **App Sandbox:** Must remain disabled because `IOKit.hid` sensor reads and WindowServer background properties are blocked under App Sandbox.
- **Multi-Display:** Targets only the built-in display (`CGDisplayIsBuiltin`); external monitors remain unaffected.

## 4. Power Management & Safety

- **Adaptive Polling:** `120 Hz` while moving or settling (`60 Hz` in Low Power Mode), `4 Hz` with `0.08s` tolerance (timer coalescing) when idle, and `0 Hz` while asleep.
- **Live UI Throttling:** High-precision angle, blur, and dim readouts publish only while the popover, Settings, or Onboarding window is visible; the menu bar integer angle publishes only when the whole degree changes.
- **Fail-Safe Recovery:** Restores baseline backlight brightness and cursor visibility on `applicationWillTerminate`, `atexit` (`emergencyRestore()`), `SIGINT`/`SIGTERM`, and sleep notifications.

## 5. Distribution & Signing

- **Mac App Store:** Not suitable due to private WindowServer/`DisplayServices` APIs and lack of App Sandbox.
- **Channels:** Direct GitHub Releases (`.dmg`, `.zip`, `.sha256`) and `ygercan/homebrew-tap` (`Casks/macfold.rb`) with Homebrew 6/7 `postflight_steps` quarantine removal.
- **Update Checks:** Rate-limit-free `HEAD /releases/latest` redirect parser; manual by default with an opt-in weekly automatic check toggle (off by default).
