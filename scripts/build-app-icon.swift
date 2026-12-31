#!/usr/bin/env swift
import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

struct Slot {
    let name: String
    let pixels: Int
}

let slots = [
    Slot(name: "icon_16.png", pixels: 16),
    Slot(name: "icon_16@2x.png", pixels: 32),
    Slot(name: "icon_32.png", pixels: 32),
    Slot(name: "icon_32@2x.png", pixels: 64),
    Slot(name: "icon_128.png", pixels: 128),
    Slot(name: "icon_128@2x.png", pixels: 256),
    Slot(name: "icon_256.png", pixels: 256),
    Slot(name: "icon_256@2x.png", pixels: 512),
    Slot(name: "icon_512.png", pixels: 512),
    Slot(name: "icon_512@2x.png", pixels: 1024),
]

func drawIcon(size: Int) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        let inset = CGFloat(size) * 0.08
        let squircle = NSBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset), xRadius: CGFloat(size) * 0.22, yRadius: CGFloat(size) * 0.22)
        NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.22, alpha: 1).setFill()
        squircle.fill()

        NSColor.white.setFill()
        let barWidth = CGFloat(size) * 0.10
        let gap = CGFloat(size) * 0.08
        let total = barWidth * 3 + gap * 2
        let startX = (CGFloat(size) - total) / 2
        let baseY = CGFloat(size) * 0.28
        let heights: [CGFloat] = [0.28, 0.46, 0.28]
        for (index, heightFactor) in heights.enumerated() {
            let height = CGFloat(size) * heightFactor
            let x = startX + CGFloat(index) * (barWidth + gap)
            let bar = NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: barWidth, height: height), xRadius: barWidth / 2, yRadius: barWidth / 2)
            bar.fill()
        }
        return true
    }
    return image
}

func writePNG(_ image: NSImage, to url: URL, pixels: Int) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "AgentBarIcon", code: 1)
    }
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "AgentBarIcon", code: 2)
    }
    try data.write(to: url)
}

for slot in slots {
    try writePNG(drawIcon(size: slot.pixels), to: iconset.appendingPathComponent(slot.name), pixels: slot.pixels)
}

let contents = """
{
  "images" : [
    { "filename" : "icon_16.png", "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "icon_16@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "icon_32.png", "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "icon_32@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "icon_128.png", "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "icon_128@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "icon_256.png", "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "icon_256@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "icon_512.png", "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "icon_512@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try contents.write(to: iconset.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Wrote \(iconset.path)")
