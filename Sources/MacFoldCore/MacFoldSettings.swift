import Foundation

/// User-configurable preferences for MacFold, preserving legacy v1.0.0 UserDefaults keys.
public struct MacFoldSettings: Codable, Equatable, Sendable {
    public static let blurStartRange: ClosedRange<Double> = 50.0...120.0
    public static let blurEndRange: ClosedRange<Double> = 15.0...85.0
    public static let maxBlurRadiusRange: ClosedRange<Double> = 15.0...100.0
    public static let dimStartRange: ClosedRange<Double> = 20.0...80.0
    public static let dimEndRange: ClosedRange<Double> = 10.0...65.0
    public static let maxDarknessRange: ClosedRange<Double> = 0.3...1.0
    public static let easingPowerRange: ClosedRange<Double> = 0.8...2.5
    public static let minimumAngleGap: Double = 5.0

    public var isEnabled: Bool
    public var blurStartAngle: Double
    public var blurEndAngle: Double
    public var maxBlurRadius: Double
    public var fadeOutEnabled: Bool
    public var hardwareDimEnabled: Bool
    public var dimStartAngle: Double
    public var dimEndAngle: Double
    public var maxDarkness: Double
    public var easingPower: Double
    public var showAngleInMenuBar: Bool
    public var autoCheckUpdatesWeekly: Bool

    public init(
        isEnabled: Bool = true,
        blurStartAngle: Double = 90.0,
        blurEndAngle: Double = 35.0,
        maxBlurRadius: Double = 64.0,
        fadeOutEnabled: Bool = true,
        hardwareDimEnabled: Bool = true,
        dimStartAngle: Double = 40.0,
        dimEndAngle: Double = 20.0,
        maxDarkness: Double = 1.0,
        easingPower: Double = 1.4,
        showAngleInMenuBar: Bool = true,
        autoCheckUpdatesWeekly: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.blurStartAngle = blurStartAngle
        self.blurEndAngle = blurEndAngle
        self.maxBlurRadius = maxBlurRadius
        self.fadeOutEnabled = fadeOutEnabled
        self.hardwareDimEnabled = hardwareDimEnabled
        self.dimStartAngle = dimStartAngle
        self.dimEndAngle = dimEndAngle
        self.maxDarkness = maxDarkness
        self.easingPower = easingPower
        self.showAngleInMenuBar = showAngleInMenuBar
        self.autoCheckUpdatesWeekly = autoCheckUpdatesWeekly
    }

    public static let `default` = MacFoldSettings()

    public mutating func sanitize() {
        blurStartAngle = Self.clamp(blurStartAngle, to: Self.blurStartRange)
        blurEndAngle = Self.clamp(blurEndAngle, to: Self.blurEndRange)
        if blurEndAngle > blurStartAngle - Self.minimumAngleGap {
            let adjustedEnd = blurStartAngle - Self.minimumAngleGap
            if adjustedEnd >= Self.blurEndRange.lowerBound {
                blurEndAngle = adjustedEnd
            } else {
                blurEndAngle = Self.blurEndRange.lowerBound
                blurStartAngle = Self.clamp(blurEndAngle + Self.minimumAngleGap, to: Self.blurStartRange)
            }
        }

        maxBlurRadius = Self.clamp(maxBlurRadius, to: Self.maxBlurRadiusRange)

        dimStartAngle = Self.clamp(dimStartAngle, to: Self.dimStartRange)
        dimEndAngle = Self.clamp(dimEndAngle, to: Self.dimEndRange)
        if dimEndAngle > dimStartAngle - Self.minimumAngleGap {
            let adjustedEnd = dimStartAngle - Self.minimumAngleGap
            if adjustedEnd >= Self.dimEndRange.lowerBound {
                dimEndAngle = adjustedEnd
            } else {
                dimEndAngle = Self.dimEndRange.lowerBound
                dimStartAngle = Self.clamp(dimEndAngle + Self.minimumAngleGap, to: Self.dimStartRange)
            }
        }

        maxDarkness = Self.clamp(maxDarkness, to: Self.maxDarknessRange)
        easingPower = Self.clamp(easingPower, to: Self.easingPowerRange)
    }

    public func sanitized() -> MacFoldSettings {
        var copy = self
        copy.sanitize()
        return copy
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        guard value.isFinite else { return range.lowerBound }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

/// Persists `MacFoldSettings` using the exact v1.0.0 `UserDefaults` keys so upgrading users keep their tuning.
public final class MacFoldSettingsStore {
    public enum Keys {
        public static let isEnabled = "isEnabled"
        public static let blurStartAngle = "blurStartAngle"
        public static let blurEndAngle = "blurEndAngle"
        public static let maxBlurRadius = "maxBlurRadius"
        public static let fadeOutEnabled = "fadeOutEnabled"
        public static let hardwareDimEnabled = "hardwareDimEnabled"
        public static let dimStartAngle = "dimStartAngle"
        public static let dimEndAngle = "dimEndAngle"
        public static let maxDarkness = "maxDarkness"
        public static let easingPower = "easingPower"
        public static let showAngleInMenuBar = "showAngleInMenuBar"
        public static let autoCheckUpdatesWeekly = "autoCheckUpdatesWeekly"
    }

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func load() -> MacFoldSettings {
        let d = MacFoldSettings.default
        let loaded = MacFoldSettings(
            isEnabled: userDefaults.object(forKey: Keys.isEnabled) as? Bool ?? d.isEnabled,
            blurStartAngle: userDefaults.object(forKey: Keys.blurStartAngle) as? Double ?? d.blurStartAngle,
            blurEndAngle: userDefaults.object(forKey: Keys.blurEndAngle) as? Double ?? d.blurEndAngle,
            maxBlurRadius: userDefaults.object(forKey: Keys.maxBlurRadius) as? Double ?? d.maxBlurRadius,
            fadeOutEnabled: userDefaults.object(forKey: Keys.fadeOutEnabled) as? Bool ?? d.fadeOutEnabled,
            hardwareDimEnabled: userDefaults.object(forKey: Keys.hardwareDimEnabled) as? Bool ?? d.hardwareDimEnabled,
            dimStartAngle: userDefaults.object(forKey: Keys.dimStartAngle) as? Double ?? d.dimStartAngle,
            dimEndAngle: userDefaults.object(forKey: Keys.dimEndAngle) as? Double ?? d.dimEndAngle,
            maxDarkness: userDefaults.object(forKey: Keys.maxDarkness) as? Double ?? d.maxDarkness,
            easingPower: userDefaults.object(forKey: Keys.easingPower) as? Double ?? d.easingPower,
            showAngleInMenuBar: userDefaults.object(forKey: Keys.showAngleInMenuBar) as? Bool ?? d.showAngleInMenuBar,
            autoCheckUpdatesWeekly: userDefaults.object(forKey: Keys.autoCheckUpdatesWeekly) as? Bool ?? d.autoCheckUpdatesWeekly
        )
        return loaded.sanitized()
    }

    public func save(_ settings: MacFoldSettings) {
        let s = settings.sanitized()
        userDefaults.set(s.isEnabled, forKey: Keys.isEnabled)
        userDefaults.set(s.blurStartAngle, forKey: Keys.blurStartAngle)
        userDefaults.set(s.blurEndAngle, forKey: Keys.blurEndAngle)
        userDefaults.set(s.maxBlurRadius, forKey: Keys.maxBlurRadius)
        userDefaults.set(s.fadeOutEnabled, forKey: Keys.fadeOutEnabled)
        userDefaults.set(s.hardwareDimEnabled, forKey: Keys.hardwareDimEnabled)
        userDefaults.set(s.dimStartAngle, forKey: Keys.dimStartAngle)
        userDefaults.set(s.dimEndAngle, forKey: Keys.dimEndAngle)
        userDefaults.set(s.maxDarkness, forKey: Keys.maxDarkness)
        userDefaults.set(s.easingPower, forKey: Keys.easingPower)
        userDefaults.set(s.showAngleInMenuBar, forKey: Keys.showAngleInMenuBar)
        userDefaults.set(s.autoCheckUpdatesWeekly, forKey: Keys.autoCheckUpdatesWeekly)
    }

    public func reset() -> MacFoldSettings {
        let keys = [
            Keys.isEnabled,
            Keys.blurStartAngle,
            Keys.blurEndAngle,
            Keys.maxBlurRadius,
            Keys.fadeOutEnabled,
            Keys.hardwareDimEnabled,
            Keys.dimStartAngle,
            Keys.dimEndAngle,
            Keys.maxDarkness,
            Keys.easingPower,
            Keys.showAngleInMenuBar,
            Keys.autoCheckUpdatesWeekly
        ]
        for key in keys {
            userDefaults.removeObject(forKey: key)
        }
        return .default
    }
}
