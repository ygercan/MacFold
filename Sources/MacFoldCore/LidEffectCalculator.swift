import Foundation

/// Computed blur, dimming, overlay, and cursor outputs for a given lid angle.
public struct LidEffectOutput: Equatable, Sendable {
    public let continuousBlurRadius: Double
    public let dimIntensity: Double
    public let shouldHideCursor: Bool
    public let roundedBlurRadius: Int
    public let dimPercent: Int
    public let isOverlayVisible: Bool
    public let overlayBlurRadius: Int
    public let overlayWindowAlpha: Double
    public let overlayBackgroundAlpha: Double

    public static let clear = LidEffectOutput(
        continuousBlurRadius: 0.0,
        dimIntensity: 0.0,
        shouldHideCursor: false,
        roundedBlurRadius: 0,
        dimPercent: 0,
        isOverlayVisible: false,
        overlayBlurRadius: 0,
        overlayWindowAlpha: 0.0,
        overlayBackgroundAlpha: 0.005
    )
}

/// Pure-Swift stage-1 Gaussian blur, stage-2 dimming, smoothstep entry fade, and cursor threshold math.
public enum LidEffectCalculator {
    public static let entryBlurThreshold: Double = 6.0
    public static let minOverlayBackgroundAlpha: Double = 0.005

    public static func evaluate(angle: Double, settings: MacFoldSettings) -> LidEffectOutput {
        guard settings.isEnabled else {
            return .clear
        }

        let blurSpan = max(1.0, settings.blurStartAngle - settings.blurEndAngle)
        let blurNorm = max(0.0, min(1.0, (settings.blurStartAngle - angle) / blurSpan))
        let blurEased = pow(blurNorm, settings.easingPower)
        let continuousBlurRadius = max(0.0, min(120.0, blurEased * settings.maxBlurRadius))

        let dimIntensity: Double
        if settings.fadeOutEnabled {
            let dimSpan = max(1.0, settings.dimStartAngle - settings.dimEndAngle)
            let dimNorm = max(0.0, min(1.0, (settings.dimStartAngle - angle) / dimSpan))
            dimIntensity = max(0.0, min(1.0, pow(dimNorm, settings.easingPower) * settings.maxDarkness))
        } else {
            dimIntensity = 0.0
        }

        let shouldHideCursor = blurEased >= 0.20 || dimIntensity >= 0.05

        guard continuousBlurRadius > 0.02 || dimIntensity > 0.005 else {
            return LidEffectOutput(
                continuousBlurRadius: continuousBlurRadius,
                dimIntensity: dimIntensity,
                shouldHideCursor: shouldHideCursor,
                roundedBlurRadius: Int(continuousBlurRadius.rounded()),
                dimPercent: Int((dimIntensity * 100.0).rounded()),
                isOverlayVisible: false,
                overlayBlurRadius: 0,
                overlayWindowAlpha: 0.0,
                overlayBackgroundAlpha: minOverlayBackgroundAlpha
            )
        }

        let targetBlurInt: Int
        let entryAlpha: Double
        if continuousBlurRadius < entryBlurThreshold {
            let t = continuousBlurRadius / entryBlurThreshold
            let smooth = t * t * (3.0 - 2.0 * t)
            targetBlurInt = Int(entryBlurThreshold)
            entryAlpha = smooth
        } else {
            targetBlurInt = Int(continuousBlurRadius.rounded())
            entryAlpha = 1.0
        }

        let overlayWindowAlpha = max(entryAlpha, dimIntensity)
        let overlayBackgroundAlpha = max(minOverlayBackgroundAlpha, dimIntensity)

        return LidEffectOutput(
            continuousBlurRadius: continuousBlurRadius,
            dimIntensity: dimIntensity,
            shouldHideCursor: shouldHideCursor,
            roundedBlurRadius: Int(continuousBlurRadius.rounded()),
            dimPercent: Int((dimIntensity * 100.0).rounded()),
            isOverlayVisible: true,
            overlayBlurRadius: targetBlurInt,
            overlayWindowAlpha: overlayWindowAlpha,
            overlayBackgroundAlpha: overlayBackgroundAlpha
        )
    }
}
