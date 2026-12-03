import Cocoa
import Darwin
import IOKit.hid
import SwiftUI

// MARK: - WindowServer Native Backdrop Blur (True Gaussian Blur)
@_silgen_name("CGSMainConnectionID")
private func CGSMainConnectionID() -> UInt32

@_silgen_name("CGSSetWindowBackgroundBlurRadius")
private func CGSSetWindowBackgroundBlurRadius(_ cid: UInt32, _ wid: Int, _ radius: Int) -> Int32

@_silgen_name("CGSSetConnectionProperty")
private func CGSSetConnectionProperty(_ cid: UInt32, _ targetCID: UInt32, _ key: CFString, _ value: CFTypeRef) -> Int32

// MARK: - Built-in Display Detection
extension NSScreen {
    var displayID: CGDirectDisplayID? {
        guard let screenNumber = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return CGDirectDisplayID(screenNumber.uint32Value)
    }

    var isBuiltIn: Bool {
        guard let id = displayID else { return false }
        return CGDisplayIsBuiltin(id) != 0
    }
}

// MARK: - Native Hardware Backlight Controller (Apple Silicon DisplayServices)
final class DisplayBrightnessController {
    private typealias GetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (UInt32, Float) -> Int32

    private let getFn: GetBrightnessFn?
    private let setFn: SetBrightnessFn?
    private var baselineBrightness: Float?
    private var lastAppliedBrightness: Float?
    private var isActivelyDimming = false

    var isAvailable: Bool { getFn != nil && setFn != nil }

    init() {
        if let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) {
            if let g = dlsym(handle, "DisplayServicesGetBrightness") {
                getFn = unsafeBitCast(g, to: GetBrightnessFn.self)
            } else {
                getFn = nil
            }
            if let s = dlsym(handle, "DisplayServicesSetBrightness") {
                setFn = unsafeBitCast(s, to: SetBrightnessFn.self)
            } else {
                setFn = nil
            }
        } else {
            getFn = nil
            setFn = nil
        }
    }

    private func builtInDisplayID() -> UInt32 {
        if let builtIn = NSScreen.screens.first(where: { $0.isBuiltIn })?.displayID {
            return builtIn
        }
        return CGMainDisplayID()
    }

    func currentBrightness() -> Float? {
        guard let getFn = getFn else { return nil }
        var value: Float = 0
        let res = getFn(builtInDisplayID(), &value)
        return res == 0 ? value : nil
    }

    /// dimFraction: 0.0 (kullanıcının normal parlaklığı) .. 1.0 (tam kısık)
    func applyDim(fraction: Double) {
        guard let setFn = setFn else { return }
        let clamped = Float(max(0.0, min(1.0, fraction)))

        if clamped <= 0.005 {
            if isActivelyDimming {
                if let base = baselineBrightness {
                    _ = setFn(builtInDisplayID(), base)
                }
                isActivelyDimming = false
                lastAppliedBrightness = nil
            }
            return
        }

        let displayID = builtInDisplayID()
        if !isActivelyDimming {
            baselineBrightness = currentBrightness() ?? baselineBrightness ?? 0.5
            isActivelyDimming = true
        } else if let lastApplied = lastAppliedBrightness,
                  let actual = currentBrightness(),
                  abs(actual - lastApplied) >= 0.03 {
            // Karartma aktifken kullanıcı klavyeden parlaklığı değiştirdiyse yeni referansı koru
            let scale = max(Float(0.05), 1.0 - clamped)
            baselineBrightness = min(1.0, max(0.0, actual / scale))
        }

        let base = baselineBrightness ?? 0.5
        let target = max(0.0, base * (1.0 - clamped))

        if lastAppliedBrightness == nil || abs(target - (lastAppliedBrightness ?? -1)) >= 0.004 {
            _ = setFn(displayID, target)
            lastAppliedBrightness = target
        }
    }

    func restoreIfNeeded() {
        guard isActivelyDimming, let setFn = setFn else { return }
        if let base = baselineBrightness {
            _ = setFn(builtInDisplayID(), base)
        }
        isActivelyDimming = false
        lastAppliedBrightness = nil
    }
}

// MARK: - Settings Store
final class MacFoldSettings: ObservableObject {
    static let shared = MacFoldSettings()

    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "isEnabled") }
    }
    // Aşama 1: Gerçek Bulanıklık (Blur)
    @Published var blurStartAngle: Double {
        didSet { UserDefaults.standard.set(blurStartAngle, forKey: "blurStartAngle") }
    }
    @Published var blurEndAngle: Double {
        didSet { UserDefaults.standard.set(blurEndAngle, forKey: "blurEndAngle") }
    }
    @Published var maxBlurRadius: Double {
        didSet { UserDefaults.standard.set(maxBlurRadius, forKey: "maxBlurRadius") }
    }
    // Aşama 2: Belli Açıdan Sonra Kararma & Parlaklık Kısma
    @Published var fadeOutEnabled: Bool {
        didSet { UserDefaults.standard.set(fadeOutEnabled, forKey: "fadeOutEnabled") }
    }
    @Published var hardwareDimEnabled: Bool {
        didSet { UserDefaults.standard.set(hardwareDimEnabled, forKey: "hardwareDimEnabled") }
    }
    @Published var dimStartAngle: Double {
        didSet { UserDefaults.standard.set(dimStartAngle, forKey: "dimStartAngle") }
    }
    @Published var dimEndAngle: Double {
        didSet { UserDefaults.standard.set(dimEndAngle, forKey: "dimEndAngle") }
    }
    @Published var maxDarkness: Double {
        didSet { UserDefaults.standard.set(maxDarkness, forKey: "maxDarkness") }
    }
    @Published var easingPower: Double {
        didSet { UserDefaults.standard.set(easingPower, forKey: "easingPower") }
    }
    @Published var showAngleInMenuBar: Bool {
        didSet { UserDefaults.standard.set(showAngleInMenuBar, forKey: "showAngleInMenuBar") }
    }

    // Canlı durum (kalıcı değil)
    @Published var currentAngle: Double? = nil
    @Published var currentBlurRadius: Int = 0
    @Published var currentDimPercent: Int = 0
    @Published var sensorConnected: Bool = false

    private init() {
        let d = UserDefaults.standard
        self.isEnabled = d.object(forKey: "isEnabled") as? Bool ?? true
        self.blurStartAngle = d.object(forKey: "blurStartAngle") as? Double ?? 90.0
        self.blurEndAngle = d.object(forKey: "blurEndAngle") as? Double ?? 35.0
        self.maxBlurRadius = d.object(forKey: "maxBlurRadius") as? Double ?? 64.0
        self.fadeOutEnabled = d.object(forKey: "fadeOutEnabled") as? Bool ?? true
        self.hardwareDimEnabled = d.object(forKey: "hardwareDimEnabled") as? Bool ?? true
        self.dimStartAngle = d.object(forKey: "dimStartAngle") as? Double ?? 40.0
        self.dimEndAngle = d.object(forKey: "dimEndAngle") as? Double ?? 20.0
        self.maxDarkness = d.object(forKey: "maxDarkness") as? Double ?? 1.0
        self.easingPower = d.object(forKey: "easingPower") as? Double ?? 1.4
        self.showAngleInMenuBar = d.object(forKey: "showAngleInMenuBar") as? Bool ?? true
    }

    func resetDefaults() {
        isEnabled = true
        blurStartAngle = 90.0
        blurEndAngle = 35.0
        maxBlurRadius = 64.0
        fadeOutEnabled = true
        hardwareDimEnabled = true
        dimStartAngle = 40.0
        dimEndAngle = 20.0
        maxDarkness = 1.0
        easingPower = 1.4
        showAngleInMenuBar = true
    }
}

// MARK: - 1. Lid Angle Sensor Reader (Apple Silicon)
final class LidAngleReader {
    private var hidManager: IOHIDManager?
    private var hidDevice: IOHIDDevice?

    var isConnected: Bool { hidDevice != nil }

    init() {
        setupDevice()
    }

    deinit {
        if let dev = hidDevice {
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let mgr = hidManager {
            IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        }
    }

    func setupDevice() {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.hidManager = manager

        let matchingDict: [String: Any] = [
            kIOHIDVendorIDKey: 0x05AC,
            kIOHIDProductIDKey: 0x8104,
            kIOHIDDeviceUsagePageKey: 0x0020,
            kIOHIDDeviceUsageKey: 0x008A
        ]

        IOHIDManagerSetDeviceMatching(manager, matchingDict as CFDictionary)
        let managerResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard managerResult == kIOReturnSuccess else {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            self.hidManager = nil
            return
        }

        if let deviceSet = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
           let device = deviceSet.first {
            let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
            if result == kIOReturnSuccess {
                self.hidDevice = device
            }
        }
    }

    func reconnect() {
        if let dev = hidDevice {
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            hidDevice = nil
        }
        if let mgr = hidManager {
            IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
            hidManager = nil
        }
        setupDevice()
    }

    func getCurrentAngle() -> Double? {
        guard let device = hidDevice else { return nil }
        var report = [UInt8](repeating: 0, count: 8)
        var reportLength = report.count

        let result = IOHIDDeviceGetReport(
            device,
            kIOHIDReportTypeFeature,
            1,
            &report,
            &reportLength
        )

        guard result == kIOReturnSuccess, reportLength >= 3 else { return nil }
        let rawValue = UInt16(report[1]) | (UInt16(report[2]) << 8)
        return Double(rawValue)
    }
}

// MARK: - 2. Full-Screen True Gaussian Blur + Black Fade Overlay
final class BlurOverlayWindow: NSWindow {
    private let cgsConnection = CGSMainConnectionID()
    private var lastAppliedBlurRadius: Int = -1
    private var lastAppliedBgAlpha: CGFloat = -1
    private var lastAppliedWindowAlpha: CGFloat = -1

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        self.level = .screenSaver
        self.backgroundColor = NSColor(white: 0.0, alpha: 0.005)
        self.alphaValue = 0.0
        self.isOpaque = false
        self.hasShadow = false
        self.ignoresMouseEvents = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
    }

    func updateEffect(continuousBlurRadius: Double, dimIntensity: CGFloat) {
        let clampedRadius = max(0.0, min(120.0, continuousBlurRadius))
        let clampedDim = max(0.0, min(1.0, dimIntensity))

        if clampedRadius <= 0.02 && clampedDim <= 0.005 {
            if lastAppliedWindowAlpha != 0.0 {
                self.alphaValue = 0.0
                lastAppliedWindowAlpha = 0.0
            }
            if lastAppliedBlurRadius != 0 {
                _ = CGSSetWindowBackgroundBlurRadius(cgsConnection, self.windowNumber, 0)
                lastAppliedBlurRadius = 0
            }
            if lastAppliedBgAlpha != 0.005 {
                self.backgroundColor = NSColor(white: 0.0, alpha: 0.005)
                lastAppliedBgAlpha = 0.005
            }
            if self.isVisible {
                self.orderOut(nil)
            }
            return
        }

        if !self.isVisible {
            self.alphaValue = 0.0
            lastAppliedWindowAlpha = 0.0
            self.orderFrontRegardless()
        }

        // İlk girişte (0 -> 6 px arası) tam sayı blur atlamasını önlemek için
        // taban 6 px blur'u pencere opaklığı (alphaValue) ile ipeksi şekilde içeri erit
        let entryThreshold = 6.0
        let targetBlurInt: Int
        let entryAlpha: CGFloat

        if clampedRadius < entryThreshold {
            let t = clampedRadius / entryThreshold
            // Smoothstep eğrisi: başlangıçta sıfır eğimle son derece yumuşak giriş
            let smooth = t * t * (3.0 - 2.0 * t)
            targetBlurInt = Int(entryThreshold)
            entryAlpha = CGFloat(smooth)
        } else {
            targetBlurInt = Int(clampedRadius.rounded())
            entryAlpha = 1.0
        }

        let targetWindowAlpha = max(entryAlpha, clampedDim)

        if targetBlurInt != lastAppliedBlurRadius {
            _ = CGSSetWindowBackgroundBlurRadius(cgsConnection, self.windowNumber, targetBlurInt)
            lastAppliedBlurRadius = targetBlurInt
        }

        if abs(targetWindowAlpha - lastAppliedWindowAlpha) >= 0.002 {
            self.alphaValue = targetWindowAlpha
            lastAppliedWindowAlpha = targetWindowAlpha
        }

        // WindowServer arka plan rengi üzerinden kararma uygula (en az 0.005 ile blur aktif kalır)
        let targetBgAlpha = max(0.005, clampedDim)
        if abs(targetBgAlpha - lastAppliedBgAlpha) >= 0.003 {
            self.backgroundColor = NSColor(white: 0.0, alpha: targetBgAlpha)
            lastAppliedBgAlpha = targetBgAlpha
        }
    }
}

// MARK: - 3. Settings View (SwiftUI)
struct SettingsView: View {
    @ObservedObject var settings = MacFoldSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacFold")
                        .font(.title2.bold())
                    Text(settings.sensorConnected ? "Menteşe sensörü bağlı" : "Sensör bulunamadı")
                        .font(.caption)
                        .foregroundColor(settings.sensorConnected ? .green : .red)
                }
                Spacer()
                if let angle = settings.currentAngle {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Int(angle))°")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("Blur: \(settings.currentBlurRadius)px  •  Kararma: %\(settings.currentDimPercent)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Divider()

            Toggle("Efekti Etkinleştir", isOn: $settings.isEnabled)
            Toggle("Menü Çubuğunda Açıyı Göster", isOn: $settings.showAngleInMenuBar)

            Divider()

            // Aşama 1: Bulanıklık
            VStack(alignment: .leading, spacing: 6) {
                Text("1. Aşama — Bulanıklık (Gaussian Blur)")
                    .font(.headline)

                HStack {
                    Text("Başlangıç Açısı")
                    Spacer()
                    Text("\(Int(settings.blurStartAngle))°")
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
                Slider(value: $settings.blurStartAngle, in: 50...120, step: 1)
                    .onChange(of: settings.blurStartAngle) { _, newVal in
                        if newVal <= settings.blurEndAngle + 5 {
                            settings.blurEndAngle = max(15, newVal - 5)
                        }
                    }

                HStack {
                    Text("Tam Bulanık Açısı")
                    Spacer()
                    Text("\(Int(settings.blurEndAngle))°")
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
                Slider(value: $settings.blurEndAngle, in: 15...85, step: 1)
                    .onChange(of: settings.blurEndAngle) { _, newVal in
                        if newVal >= settings.blurStartAngle - 5 {
                            settings.blurStartAngle = min(120, newVal + 5)
                        }
                    }

                HStack {
                    Text("Maksimum Bulanıklık")
                    Spacer()
                    Text("\(Int(settings.maxBlurRadius)) px")
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
                Slider(value: $settings.maxBlurRadius, in: 15...100, step: 1)
            }

            Divider()

            // Aşama 2: Kararma & Ekran Işığı
            VStack(alignment: .leading, spacing: 6) {
                Toggle("2. Aşama — Belli Açıdan Sonra Karart", isOn: $settings.fadeOutEnabled)
                    .font(.headline)

                if settings.fadeOutEnabled {
                    Toggle("Gerçek Ekran Işığını da Kıs (Backlight)", isOn: $settings.hardwareDimEnabled)
                        .font(.subheadline)

                    HStack {
                        Text("Kararma Başlangıç Açısı")
                        Spacer()
                        Text("\(Int(settings.dimStartAngle))°")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $settings.dimStartAngle, in: 20...80, step: 1)
                        .onChange(of: settings.dimStartAngle) { _, newVal in
                            if newVal <= settings.dimEndAngle + 5 {
                                settings.dimEndAngle = max(10, newVal - 5)
                            }
                        }

                    HStack {
                        Text("Tam Kararma Açısı")
                        Spacer()
                        Text("\(Int(settings.dimEndAngle))°")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $settings.dimEndAngle, in: 10...65, step: 1)
                        .onChange(of: settings.dimEndAngle) { _, newVal in
                            if newVal >= settings.dimStartAngle - 5 {
                                settings.dimStartAngle = min(80, newVal + 5)
                            }
                        }

                    HStack {
                        Text("Maksimum Kararma")
                        Spacer()
                        Text("%\(Int(settings.maxDarkness * 100))")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $settings.maxDarkness, in: 0.3...1.0, step: 0.05)
                }
            }

            Divider()

            HStack {
                Text("Geçiş Yumuşaklığı")
                Spacer()
                Text(String(format: "%.1f", settings.easingPower))
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }
            Slider(value: $settings.easingPower, in: 0.8...2.5, step: 0.1)

            Divider()

            HStack {
                Button("Varsayılanlara Dön") {
                    settings.resetDefaults()
                }
                Spacer()
                Button("Kapat") {
                    NSApp.keyWindow?.close()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 390)
    }
}

// MARK: - 4. App Delegate
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let angleReader = LidAngleReader()
    private let brightnessController = DisplayBrightnessController()
    private let settings = MacFoldSettings.shared
    private var overlayWindows: [BlurOverlayWindow] = []
    private var timer: Timer?
    private var statusItem: NSStatusItem?
    private var toggleMenuItem: NSMenuItem?
    private var settingsWindow: NSWindow?
    private var smoothedAngle: Double?
    private enum PollingMode: Equatable {
        case stopped
        case idle    // 4 Hz (boşta sıfıra yakın enerji)
        case active  // 120 Hz (Düşük Güç Modunda 60 Hz)
    }

    private var cursorHidden = false
    private var isScreenAsleep = false
    private var wakeClearAnchorAngle: Double? = nil
    private var pollingMode: PollingMode = .stopped
    private var lastRawAngle: Double? = nil
    private var lastMovementTime: TimeInterval = 0
    private var lastMenuBarTitle: String = ""
    private var lastToggleTitle: String = ""
    private var consecutiveReadFailures: Int = 0
    private var lastReconnectAttempt: TimeInterval = 0
    private let cgsConnection = CGSMainConnectionID()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Arka planda çalışan uygulama olarak imleci gizleyebilmek için izin özelliği
        _ = CGSSetConnectionProperty(
            cgsConnection,
            cgsConnection,
            "SetsCursorInBackground" as CFString,
            kCFBooleanTrue
        )
        settings.sensorConnected = angleReader.isConnected
        setupMenuBar()
        rebuildOverlayWindows()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleSleep),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        startTracking()
    }

    @objc private func handleSleep() {
        isScreenAsleep = true
        wakeClearAnchorAngle = nil
        setPollingMode(.stopped)
        clearAllEffects()
    }

    @objc private func handleWake() {
        isScreenAsleep = false
        smoothedAngle = nil

        // Derin uyku sonrası HID bağlantısı düştüyse yeniden bağlan
        if angleReader.getCurrentAngle() == nil {
            angleReader.reconnect()
            settings.sensorConnected = angleReader.isConnected
        }

        // Uyandığında ekranı hemen net aç; kapak kısık olsa bile kullanıcı kapağı tekrar oynatana kadar net kalsın
        clearAllEffects()
        if let angle = angleReader.getCurrentAngle(), angle < settings.blurStartAngle {
            wakeClearAnchorAngle = angle
        } else {
            wakeClearAnchorAngle = nil
        }
        setPollingMode(.idle)
        tick()
    }

    private func clearAllEffects() {
        brightnessController.restoreIfNeeded()
        setCursorHidden(false)
        for window in overlayWindows {
            window.updateEffect(continuousBlurRadius: 0, dimIntensity: 0)
        }
        if settingsWindow?.isVisible == true {
            if settings.currentBlurRadius != 0 { settings.currentBlurRadius = 0 }
            if settings.currentDimPercent != 0 { settings.currentDimPercent = 0 }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        brightnessController.restoreIfNeeded()
        setCursorHidden(false)
    }

    private func setCursorHidden(_ hidden: Bool) {
        guard hidden != cursorHidden else { return }
        let displayID = NSScreen.screens.first(where: { $0.isBuiltIn })?.displayID ?? CGMainDisplayID()
        if hidden {
            CGDisplayHideCursor(displayID)
        } else {
            CGDisplayShowCursor(displayID)
        }
        cursorHidden = hidden
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.title = "◐"

        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: settings.isEnabled ? "Duraklat" : "Etkinleştir",
            action: #selector(toggleEnabled),
            keyEquivalent: "p"
        )
        toggleItem.target = self
        menu.addItem(toggleItem)
        self.toggleMenuItem = toggleItem

        let settingsItem = NSMenuItem(
            title: "Ayarlar...",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: "Çıkış",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
        toggleMenuItem?.title = settings.isEnabled ? "Duraklat" : "Etkinleştir"
        if !settings.isEnabled {
            brightnessController.restoreIfNeeded()
            setCursorHidden(false)
            for window in overlayWindows {
                window.updateEffect(continuousBlurRadius: 0, dimIntensity: 0)
            }
        }
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let hostingController = NSHostingController(rootView: SettingsView())
            let window = NSWindow(contentViewController: hostingController)
            window.title = "MacFold Ayarları"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.settingsWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        if let angle = angleReader.getCurrentAngle() {
            settings.currentAngle = angle
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func handleScreenChange() {
        rebuildOverlayWindows()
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

    private func startTracking() {
        setPollingMode(.idle)
        tick()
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
            // Boşta 4 Hz + tolerans ile macOS timer coalescing'i devreye girer (enerji tüketimi ~%0)
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.tick()
            }
            t.tolerance = 0.08
            RunLoop.main.add(t, forMode: .common)
            self.timer = t
        case .active:
            let hz: Double = ProcessInfo.processInfo.isLowPowerModeEnabled ? 60.0 : 120.0
            let t = Timer(timeInterval: 1.0 / hz, repeats: true) { [weak self] _ in
                self?.tick()
            }
            t.tolerance = 0.002
            RunLoop.main.add(t, forMode: .common)
            self.timer = t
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
                settings.sensorConnected = angleReader.isConnected
                if settings.sensorConnected {
                    consecutiveReadFailures = 0
                }
            }
            setPollingMode(.idle)
            return
        }
        consecutiveReadFailures = 0
        if let prevRaw = lastRawAngle {
            if abs(rawAngle - prevRaw) >= 0.5 {
                lastMovementTime = now
            }
        } else {
            lastMovementTime = now
        }
        lastRawAngle = rawAngle

        let newToggleTitle = settings.isEnabled ? "Duraklat" : "Etkinleştir"
        if newToggleTitle != lastToggleTitle {
            toggleMenuItem?.title = newToggleTitle
            lastToggleTitle = newToggleTitle
        }

        let newMenuTitle: String
        if settings.showAngleInMenuBar {
            newMenuTitle = settings.isEnabled ? "◐ \(Int(rawAngle))°" : "◯ \(Int(rawAngle))°"
        } else {
            newMenuTitle = settings.isEnabled ? "◐" : "◯"
        }
        if newMenuTitle != lastMenuBarTitle {
            statusItem?.button?.title = newMenuTitle
            lastMenuBarTitle = newMenuTitle
        }

        let settingsVisible = settingsWindow?.isVisible == true
        if settingsVisible && settings.currentAngle != rawAngle {
            settings.currentAngle = rawAngle
        }

        // Uyandırma sonrası ekran net kalır; kapak 3°+ hareket ettirildiğinde veya eşik üstüne açıldığında normal takip devreye girer
        if let anchor = wakeClearAnchorAngle {
            if rawAngle >= settings.blurStartAngle || abs(rawAngle - anchor) >= 3.0 {
                wakeClearAnchorAngle = nil
                smoothedAngle = rawAngle
            } else {
                clearAllEffects()
                setPollingMode(.idle)
                return
            }
        }

        // Adaptif polling: yalnızca kapak hareket halindeyken veya yumuşatma hedefe otururken yüksek FPS
        let recentlyMoved = (now - lastMovementTime) < 1.2

        if !settings.isEnabled {
            clearAllEffects()
            setPollingMode(.idle)
            return
        }

        // Yumuşak low-pass filtre: ağır kapatmada mikro atlamaları yok eder, hızlı kapatmada anında tepki verir
        if let prev = smoothedAngle {
            let delta = abs(rawAngle - prev)
            let alpha = delta > 3.0 ? 0.35 : 0.14
            smoothedAngle = prev * (1.0 - alpha) + rawAngle * alpha
        } else {
            smoothedAngle = rawAngle
        }
        let angle = smoothedAngle ?? rawAngle

        // Aşama 1: Gerçek Gaussian Blur yarıçapı (kesintisiz Double: 0.0 .. maxBlurRadius)
        let blurSpan = max(1.0, settings.blurStartAngle - settings.blurEndAngle)
        let blurNorm = max(0.0, min(1.0, (settings.blurStartAngle - angle) / blurSpan))
        let blurEased = pow(blurNorm, settings.easingPower)
        let continuousBlurRadius = blurEased * settings.maxBlurRadius

        // Aşama 2: Kararma & Donanımsal Parlaklık Kısma (yalnızca dimStartAngle altında)
        let dimIntensity: Double
        if settings.fadeOutEnabled {
            let dimSpan = max(1.0, settings.dimStartAngle - settings.dimEndAngle)
            let dimNorm = max(0.0, min(1.0, (settings.dimStartAngle - angle) / dimSpan))
            dimIntensity = pow(dimNorm, settings.easingPower) * settings.maxDarkness
        } else {
            dimIntensity = 0.0
        }

        // Gerçek ekran ışığını (backlight) kademeli kıs / geri aç
        if settings.fadeOutEnabled && settings.hardwareDimEnabled {
            brightnessController.applyDim(fraction: dimIntensity)
        } else {
            brightnessController.restoreIfNeeded()
        }

        if settingsVisible {
            let rInt = Int(continuousBlurRadius.rounded())
            let dInt = Int((dimIntensity * 100).rounded())
            if settings.currentBlurRadius != rInt { settings.currentBlurRadius = rInt }
            if settings.currentDimPercent != dInt { settings.currentDimPercent = dInt }
        }

        // Bulanıklık belirginleştiğinde (≥ %20) imleci gizle, açılırken hemen geri göster
        let shouldHideCursor = blurEased >= 0.20 || dimIntensity >= 0.05
        setCursorHidden(shouldHideCursor)

        for window in overlayWindows {
            window.updateEffect(
                continuousBlurRadius: continuousBlurRadius,
                dimIntensity: CGFloat(dimIntensity)
            )
        }

        // Yumuşatma filtresi hedef açıya tam oturduysa ve kapak 1.2 sn'dir sabit ise (blur aktif olsa bile) 4 Hz'e düş
        let stillSettling = abs(angle - rawAngle) >= 0.05
        setPollingMode((recentlyMoved || stillSettling) ? .active : .idle)
    }
}

// MARK: - Launch
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
