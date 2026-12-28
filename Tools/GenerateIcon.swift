#!/usr/bin/env swift
import AppKit
import Foundation

// Draws the app icon at every size macOS asks for. Same socket mark as the
// status item, on the standard Big Sur squircle.
//
//   swift Tools/GenerateIcon.swift <output.iconset>

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Ports.iconset"
let outputURL = URL(fileURLWithPath: outputPath)
try? FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

func draw(size: CGFloat) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = size / 1024

    // Squircle body with the margins Apple uses for macOS app icons.
    let body = NSBezierPath(
        roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s),
        xRadius: 185 * s,
        yRadius: 185 * s
    )
    NSGradient(
        colors: [
            NSColor(srgbRed: 0.475, green: 0.514, blue: 1.0, alpha: 1),
            NSColor(srgbRed: 0.216, green: 0.208, blue: 0.729, alpha: 1),
        ]
    )?.draw(in: body, angle: -90)

    // A soft top highlight keeps the gradient from looking flat.
    body.addClip()
    NSGradient(
        colors: [NSColor(white: 1, alpha: 0.18), NSColor(white: 1, alpha: 0)]
    )?.draw(in: NSRect(x: 100 * s, y: 620 * s, width: 824 * s, height: 304 * s), angle: -90)

    // The socket.
    NSColor.white.setStroke()
    NSColor.white.setFill()
    let socket = NSBezierPath(
        roundedRect: NSRect(x: 282 * s, y: 332 * s, width: 460 * s, height: 360 * s),
        xRadius: 118 * s,
        yRadius: 118 * s
    )
    socket.lineWidth = 50 * s
    socket.stroke()

    for x in [409.0, 565.0] as [CGFloat] {
        NSBezierPath(
            roundedRect: NSRect(x: x * s, y: 432 * s, width: 50 * s, height: 160 * s),
            xRadius: 25 * s,
            yRadius: 25 * s
        ).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let variants: [(name: String, size: CGFloat)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

for variant in variants {
    guard let data = draw(size: variant.size) else {
        FileHandle.standardError.write(Data("failed to render \(variant.name)\n".utf8))
        exit(1)
    }
    try data.write(to: outputURL.appendingPathComponent("\(variant.name).png"))
}
