import AppKit
import CoreGraphics

/// Manages background cursor hiding on the built-in display with balanced show/hide calls
/// and `atexit` fail-safe recovery.
final class CursorHider {
    private nonisolated(unsafe) static var sharedIsHidden = false
    private nonisolated(unsafe) static var sharedDisplayID: CGDirectDisplayID = 0

    private let cgsConnection = CGSMainConnectionID()
    private(set) var isHidden = false

    func enableBackgroundCursorControl() {
        _ = CGSSetConnectionProperty(
            cgsConnection,
            cgsConnection,
            "SetsCursorInBackground" as CFString,
            kCFBooleanTrue
        )
    }

    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        let displayID = NSScreen.screens.first(where: { $0.isBuiltIn })?.displayID ?? CGMainDisplayID()
        if hidden {
            CGDisplayHideCursor(displayID)
            Self.sharedDisplayID = displayID
            Self.sharedIsHidden = true
        } else {
            CGDisplayShowCursor(displayID)
            Self.sharedIsHidden = false
        }
        isHidden = hidden
    }

    static func emergencyRestore() {
        guard sharedIsHidden else { return }
        let displayID = sharedDisplayID != 0 ? sharedDisplayID : CGMainDisplayID()
        CGDisplayShowCursor(displayID)
        sharedIsHidden = false
    }
}
