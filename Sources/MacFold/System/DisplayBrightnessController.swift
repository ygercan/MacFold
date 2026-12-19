import AppKit
import CoreGraphics
import Darwin
import Foundation

/// Controls the built-in display hardware backlight dynamically via `DisplayServices.framework`
/// and tracks baseline brightness so exits, crashes, or sleep never leave the screen dark.
final class DisplayBrightnessController {
    private typealias GetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (UInt32, Float) -> Int32

    private nonisolated(unsafe) static var sharedSetFn: SetBrightnessFn?
    private nonisolated(unsafe) static var sharedBaselineBrightness: Float?
    private nonisolated(unsafe) static var sharedDisplayID: UInt32 = 0
    private nonisolated(unsafe) static var sharedIsActivelyDimming = false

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
        Self.sharedSetFn = setFn
    }

    private func builtInDisplayID() -> UInt32 {
        if let builtIn = NSScreen.screens.first(where: { $0.isBuiltIn })?.displayID {
            return builtIn
        }
        return CGMainDisplayID()
    }

    func currentBrightness() -> Float? {
        guard let getFn else { return nil }
        var value: Float = 0
        let res = getFn(builtInDisplayID(), &value)
        return res == 0 ? value : nil
    }

    /// Applies dimming fraction `0.0` (user baseline brightness) through `1.0` (fully dimmed).
    func applyDim(fraction: Double) {
        guard let setFn else { return }
        let clamped = Float(max(0.0, min(1.0, fraction)))
        let displayID = builtInDisplayID()

        if clamped <= 0.005 {
            if isActivelyDimming {
                if let base = baselineBrightness {
                    _ = setFn(displayID, base)
                }
                isActivelyDimming = false
                lastAppliedBrightness = nil
                Self.sharedIsActivelyDimming = false
            }
            return
        }

        if !isActivelyDimming {
            baselineBrightness = currentBrightness() ?? baselineBrightness ?? 0.5
            isActivelyDimming = true
        } else if let lastApplied = lastAppliedBrightness,
                  let actual = currentBrightness(),
                  abs(actual - lastApplied) >= 0.03 {
            // Preserve the user's manual brightness adjustments made while dimmed.
            let scale = max(Float(0.05), 1.0 - clamped)
            baselineBrightness = min(1.0, max(0.0, actual / scale))
        }

        Self.sharedDisplayID = displayID
        Self.sharedBaselineBrightness = baselineBrightness
        Self.sharedIsActivelyDimming = true

        let base = baselineBrightness ?? 0.5
        let target = max(0.0, base * (1.0 - clamped))

        if lastAppliedBrightness == nil || abs(target - (lastAppliedBrightness ?? -1)) >= 0.004 {
            _ = setFn(displayID, target)
            lastAppliedBrightness = target
        }
    }

    func restoreIfNeeded() {
        guard isActivelyDimming, let setFn else { return }
        if let base = baselineBrightness {
            _ = setFn(builtInDisplayID(), base)
        }
        isActivelyDimming = false
        lastAppliedBrightness = nil
        Self.sharedIsActivelyDimming = false
    }

    /// Safe to invoke from `atexit` to restore the built-in display backlight on abrupt termination.
    static func emergencyRestore() {
        guard sharedIsActivelyDimming, let setFn = sharedSetFn else { return }
        if let base = sharedBaselineBrightness {
            let targetID = sharedDisplayID != 0 ? sharedDisplayID : CGMainDisplayID()
            _ = setFn(targetID, base)
        }
        sharedIsActivelyDimming = false
    }
}
