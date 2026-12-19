#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: generate-icon.swift <output-AppIcon.icns>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let fileManager = FileManager.default
let tempDir = fileManager.temporaryDirectory.appendingPathComponent("MacFoldIcon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")

do {
    try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
} catch {
    fputs("Failed to create iconset directory: \(error)\n", stderr)
    exit(1)
}

defer {
    try? fileManager.removeItem(at: tempDir)
}

func renderIcon(size: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    guard let nsContext = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }
    NSGraphicsContext.current = nsContext
    let ctx = nsContext.cgContext
    let s = CGFloat(size)

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.088
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.2237
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow matching Mac* utility family
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.04,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
    )
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Background obsidian gradient clipped to squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.051, green: 0.067, blue: 0.102, alpha: 1.0), // #0D111A
        CGColor(red: 0.106, green: 0.137, blue: 0.212, alpha: 1.0)  // #1B2336
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: rect.midX, y: rect.minY),
            end: CGPoint(x: rect.midX, y: rect.maxY),
            options: []
        )
    }

    // Soft ice-cyan ambient glow
    let glowColors = [
        CGColor(red: 0.22, green: 0.78, blue: 0.96, alpha: 0.28),
        CGColor(red: 0.22, green: 0.78, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let glowGradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: s * 0.50, y: s * 0.48)
        ctx.drawRadialGradient(
            glowGradient,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: s * 0.38,
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp inner rim border
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 0.55, green: 0.80, blue: 0.95, alpha: 0.24))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Frosted fold-angle arc behind hinge
    ctx.saveGState()
    let hinge = CGPoint(x: s * 0.34, y: s * 0.33)
    let arcPath = CGMutablePath()
    arcPath.addArc(
        center: hinge,
        radius: s * 0.26,
        startAngle: 0.08,
        endAngle: 1.15,
        clockwise: false
    )
    ctx.addPath(arcPath)
    ctx.setStrokeColor(CGColor(red: 0.56, green: 0.90, blue: 1.0, alpha: 0.35))
    ctx.setLineWidth(max(1.5, s * 0.022))
    ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [s * 0.04, s * 0.032])
    ctx.strokePath()
    ctx.restoreGState()

    // Laptop base (sleek horizontal bar)
    let basePath = CGMutablePath()
    let baseRect = CGRect(x: s * 0.26, y: s * 0.27, width: s * 0.48, height: s * 0.056)
    basePath.addRoundedRect(in: baseRect, cornerWidth: s * 0.028, cornerHeight: s * 0.028)
    ctx.saveGState()
    ctx.addPath(basePath)
    ctx.clip()
    let baseColors = [
        CGColor(red: 0.72, green: 0.92, blue: 1.0, alpha: 0.96),
        CGColor(red: 0.24, green: 0.76, blue: 0.95, alpha: 0.96)
    ] as CFArray
    if let baseGrad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            baseGrad,
            start: CGPoint(x: baseRect.minX, y: baseRect.midY),
            end: CGPoint(x: baseRect.maxX, y: baseRect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    // Folding MacBook lid tilted at ~62° with translucent frosted blur panel
    ctx.saveGState()
    ctx.translateBy(x: hinge.x, y: hinge.y)
    ctx.rotate(by: 0.46) // angled partially closed
    let lidW = s * 0.42
    let lidH = s * 0.27
    let lidRect = CGRect(x: 0, y: 0, width: lidW, height: lidH)
    let lidPath = CGPath(roundedRect: lidRect, cornerWidth: s * 0.048, cornerHeight: s * 0.048, transform: nil)

    ctx.saveGState()
    ctx.addPath(lidPath)
    ctx.clip()
    let lidColors = [
        CGColor(red: 0.80, green: 0.96, blue: 1.0, alpha: 0.92),
        CGColor(red: 0.18, green: 0.72, blue: 0.96, alpha: 0.78)
    ] as CFArray
    if let lidGrad = CGGradient(colorsSpace: colorSpace, colors: lidColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            lidGrad,
            start: CGPoint(x: lidRect.midX, y: lidRect.maxY),
            end: CGPoint(x: lidRect.midX, y: lidRect.minY),
            options: []
        )
    }

    // Subtle frosted blur bands across the folding display
    for i in 0..<3 {
        let bandY = lidRect.minY + lidRect.height * (0.24 + CGFloat(i) * 0.23)
        let bandW = lidRect.width * (i == 1 ? 0.62 : 0.46)
        let bandRect = CGRect(x: lidRect.minX + s * 0.055, y: bandY, width: bandW, height: s * 0.032)
        let bandPath = CGPath(roundedRect: bandRect, cornerWidth: s * 0.016, cornerHeight: s * 0.016, transform: nil)
        ctx.addPath(bandPath)
        ctx.setFillColor(CGColor(red: 0.06, green: 0.10, blue: 0.16, alpha: 0.28))
        ctx.fillPath()
    }
    ctx.restoreGState()

    ctx.addPath(lidPath)
    ctx.setStrokeColor(CGColor(red: 0.90, green: 0.98, blue: 1.0, alpha: 0.60))
    ctx.setLineWidth(max(1.0, s * 0.014))
    ctx.strokePath()
    ctx.restoreGState()

    // Hinge glow dot
    ctx.saveGState()
    let dotR = s * 0.042
    ctx.setFillColor(CGColor(red: 0.92, green: 0.99, blue: 1.0, alpha: 0.98))
    ctx.fillEllipse(in: CGRect(x: hinge.x - dotR, y: hinge.y - dotR, width: dotR * 2, height: dotR * 2))
    ctx.setFillColor(CGColor(red: 0.18, green: 0.72, blue: 0.96, alpha: 1.0))
    let innerR = s * 0.02
    ctx.fillEllipse(in: CGRect(x: hinge.x - innerR, y: hinge.y - innerR, width: innerR * 2, height: innerR * 2))
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, size) in entries {
    guard let pngData = renderIcon(size: size) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    do {
        try pngData.write(to: iconsetDir.appendingPathComponent(filename))
    } catch {
        fputs("Failed to write \(filename): \(error)\n", stderr)
        exit(1)
    }
}

let parentDir = outputICNS.deletingLastPathComponent()
try? fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]

do {
    try process.run()
    process.waitUntilExit()
} catch {
    fputs("Failed to invoke iconutil: \(error)\n", stderr)
    exit(1)
}

if process.terminationStatus != 0 {
    fputs("iconutil exited with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

print("Generated icon: \(outputICNS.path)")
