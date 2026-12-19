// Draws the WiShot disk image background: an arrow from the app to Applications.
// Usage: swift scripts/make-dmg-background.swift <output-dir>
// Writes background.png (600x400) and background@2x.png (1200x800).
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1] : ".")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// Must match the window size and icon positions in make-dmg.sh (Finder uses top-left origin).
let size = NSSize(width: 600, height: 400)
let iconY: CGFloat = 190
let appX: CGFloat = 150, applicationsX: CGFloat = 450

func render(scale: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                              pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                              isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!

    NSColor(calibratedWhite: 0.96, alpha: 1).setFill()
    NSRect(origin: .zero, size: size).fill()

    // Arrow between the two icons (128 pt wide, centred on their positions).
    let y = size.height - iconY
    let start = appX + 64 + 24, end = applicationsX - 64 - 24
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: start, y: y))
    arrow.line(to: NSPoint(x: end - 14, y: y))
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    let color = NSColor(calibratedWhite: 0.55, alpha: 1)
    color.setStroke()
    arrow.stroke()
    let head = NSBezierPath()
    head.move(to: NSPoint(x: end, y: y))
    head.line(to: NSPoint(x: end - 22, y: y + 16))
    head.line(to: NSPoint(x: end - 22, y: y - 16))
    head.close()
    color.setFill()
    head.fill()

    let caption = "Drag WiShot to Applications to install" as NSString
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 15, weight: .medium),
        .foregroundColor: NSColor(calibratedWhite: 0.35, alpha: 1),
    ]
    let textSize = caption.size(withAttributes: attrs)
    caption.draw(at: NSPoint(x: (size.width - textSize.width) / 2, y: 60), withAttributes: attrs)

    return rep.representation(using: .png, properties: [:])!
}

try render(scale: 1).write(to: outDir.appendingPathComponent("background.png"))
try render(scale: 2).write(to: outDir.appendingPathComponent("background@2x.png"))
