import CoreFoundation
import Foundation

// MARK: - WindowServer Native Backdrop Blur & Cursor Permissions (Private CoreGraphics/SkyLight)
@_silgen_name("CGSMainConnectionID")
func CGSMainConnectionID() -> UInt32

@_silgen_name("CGSSetWindowBackgroundBlurRadius")
func CGSSetWindowBackgroundBlurRadius(_ cid: UInt32, _ wid: Int, _ radius: Int) -> Int32

@_silgen_name("CGSSetConnectionProperty")
func CGSSetConnectionProperty(_ cid: UInt32, _ targetCID: UInt32, _ key: CFString, _ value: CFTypeRef) -> Int32
