import AppKit
import CoreGraphics
import MacFoldCore

/// Full-screen borderless overlay applying true WindowServer Gaussian blur and gradual dimming
/// strictly on the built-in display.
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

        level = .screenSaver
        backgroundColor = NSColor(white: 0.0, alpha: LidEffectCalculator.minOverlayBackgroundAlpha)
        alphaValue = 0.0
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
    }

    func apply(_ output: LidEffectOutput) {
        if !output.isOverlayVisible {
            if lastAppliedWindowAlpha != 0.0 {
                alphaValue = 0.0
                lastAppliedWindowAlpha = 0.0
            }
            if lastAppliedBlurRadius != 0 {
                _ = CGSSetWindowBackgroundBlurRadius(cgsConnection, windowNumber, 0)
                lastAppliedBlurRadius = 0
            }
            let minBg = CGFloat(LidEffectCalculator.minOverlayBackgroundAlpha)
            if lastAppliedBgAlpha != minBg {
                backgroundColor = NSColor(white: 0.0, alpha: minBg)
                lastAppliedBgAlpha = minBg
            }
            if isVisible {
                orderOut(nil)
            }
            return
        }

        if !isVisible {
            alphaValue = 0.0
            lastAppliedWindowAlpha = 0.0
            orderFrontRegardless()
        }

        if output.overlayBlurRadius != lastAppliedBlurRadius {
            _ = CGSSetWindowBackgroundBlurRadius(cgsConnection, windowNumber, output.overlayBlurRadius)
            lastAppliedBlurRadius = output.overlayBlurRadius
        }

        let targetWindowAlpha = CGFloat(output.overlayWindowAlpha)
        if abs(targetWindowAlpha - lastAppliedWindowAlpha) >= 0.002 {
            alphaValue = targetWindowAlpha
            lastAppliedWindowAlpha = targetWindowAlpha
        }

        let targetBgAlpha = CGFloat(output.overlayBackgroundAlpha)
        if abs(targetBgAlpha - lastAppliedBgAlpha) >= 0.003 {
            backgroundColor = NSColor(white: 0.0, alpha: targetBgAlpha)
            lastAppliedBgAlpha = targetBgAlpha
        }
    }
}
