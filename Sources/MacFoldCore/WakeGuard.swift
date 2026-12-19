import Foundation

/// Keeps the display crisp immediately after waking from sleep until the lid moves past a deadzone or opens above threshold.
public struct WakeGuard: Sendable {
    public static let deadzoneDegrees: Double = 3.0

    public private(set) var anchorAngle: Double?

    public init(anchorAngle: Double? = nil) {
        self.anchorAngle = anchorAngle
    }

    public mutating func engage(angle: Double?, blurStartAngle: Double) {
        if let angle, angle < blurStartAngle {
            anchorAngle = angle
        } else {
            anchorAngle = nil
        }
    }

    public mutating func clear() {
        anchorAngle = nil
    }

    /// Returns `true` if privacy effects should remain suppressed for `rawAngle`.
    public mutating func shouldSuppressEffects(for rawAngle: Double, blurStartAngle: Double) -> Bool {
        guard let anchor = anchorAngle else {
            return false
        }
        if rawAngle >= blurStartAngle || abs(rawAngle - anchor) >= Self.deadzoneDegrees {
            anchorAngle = nil
            return false
        }
        return true
    }
}
