// Draws the Back2Back app icon and writes App/AppIcon.icns.
// Run from the repo root: swift scripts/make-icon.swift
import AppKit

let canvas: CGFloat = 1024
let inset: CGFloat = 100            // macOS icons leave a margin around the shape
let body = canvas - inset * 2
let unit = body / 84                // the icon is designed on an 84 point grid

func drawIcon() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    func rounded(_ x: CGFloat, _ yFromTop: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ color: NSColor) {
        let rect = NSRect(
            x: inset + x * unit, y: canvas - inset - (yFromTop + h) * unit,
            width: w * unit, height: h * unit)
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius * unit, yRadius: radius * unit).fill()
    }

    // Charcoal body with a slate blue lift at the top, to match the app.
    let bodyRect = NSRect(x: inset, y: inset, width: body, height: body)
    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: 19 * unit, yRadius: 19 * unit)
    NSGradient(
        starting: NSColor(red: 0.07, green: 0.075, blue: 0.09, alpha: 1),
        ending: NSColor(red: 0.2, green: 0.24, blue: 0.32, alpha: 1))!.draw(in: bodyPath, angle: 90)
    NSColor(white: 1, alpha: 0.14).setStroke()
    let edge = NSBezierPath(roundedRect: bodyRect.insetBy(dx: unit / 2, dy: unit / 2), xRadius: 18.5 * unit, yRadius: 18.5 * unit)
    edge.lineWidth = unit
    edge.stroke()
    rounded(18, 17, 48, 24, 6, NSColor(red: 0.62, green: 0.74, blue: 0.96, alpha: 1))
    rounded(18, 43, 48, 24, 6, .white)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: "build/AppIcon.iconset")
try? fm.removeItem(at: iconset)
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)

let master = iconset.appendingPathComponent("master.png")
try drawIcon().representation(using: .png, properties: [:])!.write(to: master)

func run(_ tool: String, _ args: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = args
    process.standardOutput = FileHandle.nullDevice
    try! process.run()
    process.waitUntilExit()
}

for (name, pixels) in [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
] {
    run("/usr/bin/sips", ["-z", "\(pixels)", "\(pixels)", master.path, "--out", iconset.appendingPathComponent("\(name).png").path])
}
try fm.removeItem(at: master)
run("/usr/bin/iconutil", ["-c", "icns", iconset.path, "-o", "App/AppIcon.icns"])
print("Wrote App/AppIcon.icns")
