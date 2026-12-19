import Foundation
import IOKit.hid

/// Reads Apple Silicon MacBook hinge angle from the internal HID lid angle sensor.
final class LidAngleReader {
    private var hidManager: IOHIDManager?
    private var hidDevice: IOHIDDevice?

    var isConnected: Bool { hidDevice != nil }

    init() {
        setupDevice()
    }

    deinit {
        closeHandles()
    }

    func setupDevice() {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        hidManager = manager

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
            hidManager = nil
            return
        }

        if let deviceSet = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
           let device = deviceSet.first {
            let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
            if result == kIOReturnSuccess {
                hidDevice = device
            }
        }
    }

    func reconnect() {
        closeHandles()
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

    private func closeHandles() {
        if let dev = hidDevice {
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            hidDevice = nil
        }
        if let mgr = hidManager {
            IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
            hidManager = nil
        }
    }
}
