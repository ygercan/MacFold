import AppKit
import Combine
import Foundation
import MacFoldCore
import QuartzCore

/// Central `@MainActor` coordinator connecting `MacFoldCore` math/state, Apple Silicon HID lid angle reader,
/// WindowServer Gaussian blur overlays, hardware backlight controller, adaptive polling, and SwiftUI windows.
@MainActor
final class MacFoldCoordinator: ObservableObject {
    static let onboardingCompletedKey = "com.ygercan.macfold.hasCompletedOnboarding"

    @Published var settings: MacFoldSettings {
        didSet {
            let sanitized = settings.sanitized()
            if sanitized != settings {
                settings = sanitized
                return
            }
            settingsStore.save(sanitized)
            if !sanitized.isEnabled {
                clearAllEffects()
            }
        }
    }

    @Published private(set) var displayedMenuBarAngle: Int?
    @Published private(set) var currentAngle: Double?
    @Published private(set) var currentBlurRadius: Int = 0
    @Published private(set) var currentDimPercent: Int = 0
    @Published private(set) var sensorConnected: Bool = false
    @Published private(set) var isBacklightControlAvailable: Bool = false

    let updateChecker = GitHubUpdateChecker()
    let launchAtLogin = LaunchAtLoginService()

    var onRequestSettingsWindow: (() -> Void)?

    private enum PollingMode: Equatable {
        case stopped
        case idle    // 4 Hz + timer coalescing (~0% CPU)
        case active  // 120 Hz (60 Hz in Low Power Mode)
    }

    private let settingsStore: MacFoldSettingsStore
    private let userDefaults: UserDefaults
    private let angleReader = LidAngleReader()
    private let brightnessController = DisplayBrightnessController()
    private let cursorHider = CursorHider()
    private let lifecycleObserver = SystemLifecycleObserver()

    private var overlayWindows: [BlurOverlayWindow] = []
    private var timer: Timer?
    private var angleFilter = LidAngleFilter()
    private var wakeGuard = WakeGuard()
    private var pollingMode: PollingMode = .stopped
    private var isScreenAsleep = false
    private var lastRawAngle: Double?
    private var lastMovementTime: TimeInterval = 0
    private var consecutiveReadFailures = 0
    private var lastReconnectAttempt: TimeInterval = 0
    private var detailViewerCount = 0
    private var started = false

    init(
        settingsStore: MacFoldSettingsStore = MacFoldSettingsStore(),
        userDefaults: UserDefaults = .standard
    ) {
        self.settingsStore = settingsStore
        self.userDefaults = userDefaults
        self.settings = settingsStore.load()
        self.isBacklightControlAvailable = brightnessController.isAvailable
    }

    var shouldShowOnboarding: Bool {
        !userDefaults.bool(forKey: Self.onboardingCompletedKey)
    }

    func markOnboardingCompleted() {
        userDefaults.set(true, forKey: Self.onboardingCompletedKey)
    }

    func start() {
        guard !started else { return }
        started = true

        cursorHider.enableBackgroundCursorControl()
        sensorConnected = angleReader.isConnected
        isBacklightControlAvailable = brightnessController.isAvailable
        rebuildOverlayWindows()

        lifecycleObserver.onSleep = { [weak self] in
            Task { @MainActor in
                self?.handleSleep()
            }
        }
        lifecycleObserver.onWake = { [weak self] in
            Task { @MainActor in
                self?.handleWake()
            }
        }
        lifecycleObserver.onScreensChanged = { [weak self] in
            Task { @MainActor in
                self?.rebuildOverlayWindows()
            }
        }
        lifecycleObserver.onTerminateSignal = { [weak self] in
            Task { @MainActor in
                self?.emergencyCleanup()
                NSApp.terminate(nil)
            }
        }
        lifecycleObserver.start()

        setPollingMode(.idle)
        tick()
    }

    func beginDetailViewing() {
        detailViewerCount += 1
        if let angle = angleReader.getCurrentAngle() {
            currentAngle = angle
            displayedMenuBarAngle = Int(angle)
        }
    }

    func endDetailViewing() {
        detailViewerCount = max(0, detailViewerCount - 1)
    }

    func toggleEnabled() {
        settings.isEnabled.toggle()
    }

    func reconnectSensor() {
        angleReader.reconnect()
        sensorConnected = angleReader.isConnected
        consecutiveReadFailures = 0
        if let angle = angleReader.getCurrentAngle() {
            currentAngle = angle
            displayedMenuBarAngle = Int(angle)
        }
        tick()
    }

    func resetSettingsToDefaults() {
        settings = settingsStore.reset()
    }

    func runAutomaticUpdateCheckIfNeeded() {
        updateChecker.performAutomaticCheckIfNeeded(isEnabled: settings.autoCheckUpdatesWeekly)
    }

    func emergencyCleanup() {
        setPollingMode(.stopped)
        clearAllEffects()
        DisplayBrightnessController.emergencyRestore()
        CursorHider.emergencyRestore()
    }

    private func handleSleep() {
        isScreenAsleep = true
        wakeGuard.clear()
        setPollingMode(.stopped)
        clearAllEffects()
    }

    private func handleWake() {
        isScreenAsleep = false
        angleFilter.reset()

        if angleReader.getCurrentAngle() == nil {
            angleReader.reconnect()
            sensorConnected = angleReader.isConnected
        }

        // Keep display crisp immediately on wake until the lid moves >= 3° or opens above blurStartAngle.
        clearAllEffects()
        wakeGuard.engage(angle: angleReader.getCurrentAngle(), blurStartAngle: settings.blurStartAngle)
        setPollingMode(.idle)
        tick()
    }

    private func rebuildOverlayWindows() {
        for window in overlayWindows {
            window.orderOut(nil)
        }
        overlayWindows.removeAll()

        let builtInScreens = NSScreen.screens.filter { $0.isBuiltIn }
        let targets = builtInScreens.isEmpty ? (NSScreen.main.map { [$0] } ?? []) : builtInScreens

        for screen in targets {
            overlayWindows.append(BlurOverlayWindow(screen: screen))
        }
    }

    private func clearAllEffects() {
        brightnessController.restoreIfNeeded()
        cursorHider.setHidden(false)
        for window in overlayWindows {
            window.apply(.clear)
        }
        if detailViewerCount > 0 {
            if currentBlurRadius != 0 { currentBlurRadius = 0 }
            if currentDimPercent != 0 { currentDimPercent = 0 }
        }
    }

    private func setPollingMode(_ mode: PollingMode) {
        guard mode != pollingMode else { return }
        timer?.invalidate()
        timer = nil
        pollingMode = mode

        switch mode {
        case .stopped:
            return
        case .idle:
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.tick()
                }
            }
            t.tolerance = 0.08
            RunLoop.main.add(t, forMode: .common)
            timer = t
        case .active:
            let hz: Double = ProcessInfo.processInfo.isLowPowerModeEnabled ? 60.0 : 120.0
            let t = Timer(timeInterval: 1.0 / hz, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.tick()
                }
            }
            t.tolerance = 0.002
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    private func tick() {
        if isScreenAsleep { return }

        let now = CACurrentMediaTime()
        guard let rawAngle = angleReader.getCurrentAngle() else {
            consecutiveReadFailures += 1
            if consecutiveReadFailures >= 10 && (now - lastReconnectAttempt) >= 5.0 {
                lastReconnectAttempt = now
                angleReader.reconnect()
                sensorConnected = angleReader.isConnected
                if sensorConnected {
                    consecutiveReadFailures = 0
                }
            }
            setPollingMode(.idle)
            return
        }

        consecutiveReadFailures = 0
        if !sensorConnected {
            sensorConnected = true
        }

        if let prevRaw = lastRawAngle {
            if abs(rawAngle - prevRaw) >= 0.5 {
                lastMovementTime = now
            }
        } else {
            lastMovementTime = now
        }
        lastRawAngle = rawAngle

        let intAngle = Int(rawAngle)
        if displayedMenuBarAngle != intAngle {
            displayedMenuBarAngle = intAngle
        }

        if detailViewerCount > 0 && currentAngle != rawAngle {
            currentAngle = rawAngle
        }

        if wakeGuard.shouldSuppressEffects(for: rawAngle, blurStartAngle: settings.blurStartAngle) {
            clearAllEffects()
            setPollingMode(.idle)
            return
        }

        let recentlyMoved = (now - lastMovementTime) < 1.2

        if !settings.isEnabled {
            clearAllEffects()
            setPollingMode(.idle)
            return
        }

        let smoothedAngle = angleFilter.update(rawAngle: rawAngle)
        let output = LidEffectCalculator.evaluate(angle: smoothedAngle, settings: settings)

        if settings.fadeOutEnabled && settings.hardwareDimEnabled {
            brightnessController.applyDim(fraction: output.dimIntensity)
        } else {
            brightnessController.restoreIfNeeded()
        }

        if detailViewerCount > 0 {
            if currentBlurRadius != output.roundedBlurRadius {
                currentBlurRadius = output.roundedBlurRadius
            }
            if currentDimPercent != output.dimPercent {
                currentDimPercent = output.dimPercent
            }
        }

        cursorHider.setHidden(output.shouldHideCursor)

        for window in overlayWindows {
            window.apply(output)
        }

        let stillSettling = angleFilter.isSettling(towards: rawAngle)
        setPollingMode((recentlyMoved || stillSettling) ? .active : .idle)
    }
}
