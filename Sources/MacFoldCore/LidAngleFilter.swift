import Foundation

/// Adaptive low-pass filter eliminating micro-jitter during slow lid closes while staying responsive on fast motion.
public struct LidAngleFilter: Sendable {
    public private(set) var smoothedAngle: Double?

    public init(initialAngle: Double? = nil) {
        self.smoothedAngle = initialAngle
    }

    public mutating func update(rawAngle: Double) -> Double {
        if let prev = smoothedAngle {
            let delta = abs(rawAngle - prev)
            let alpha = delta > 3.0 ? 0.35 : 0.14
            let next = prev * (1.0 - alpha) + rawAngle * alpha
            smoothedAngle = next
            return next
        } else {
            smoothedAngle = rawAngle
            return rawAngle
        }
    }

    public func isSettling(towards rawAngle: Double) -> Bool {
        guard let smoothedAngle else { return false }
        return abs(smoothedAngle - rawAngle) >= 0.05
    }

    public mutating func reset(to angle: Double? = nil) {
        smoothedAngle = angle
    }
}
