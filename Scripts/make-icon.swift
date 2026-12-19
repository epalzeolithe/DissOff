// Génère DissOff/Assets.xcassets/AppIcon.appiconset. Usage : swift Scripts/make-icon.swift
import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: s, y: s)

    // Corps de l'icône (grille macOS : 824 px dans 1024, coins continus)
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let path = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill(); path.fill()
    ctx.restoreGState()
    path.addClip()
    NSGradient(colors: [NSColor(red: 0.42, green: 0.36, blue: 1.0, alpha: 1), NSColor(red: 0.08, green: 0.45, blue: 0.98, alpha: 1), NSColor(red: 0.04, green: 0.20, blue: 0.62, alpha: 1)],
               atLocations: [0, 0.55, 1], colorSpace: .deviceRGB)!.draw(in: body, angle: -60)
    // Reflet
    NSGradient(starting: NSColor.white.withAlphaComponent(0.28), ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: NSRect(x: 100, y: 520, width: 824, height: 404), angle: -90)

    // Écran
    let screen = NSRect(x: 232, y: 400, width: 560, height: 360)
    let bezel = NSBezierPath(roundedRect: screen, xRadius: 44, yRadius: 44)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 24, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.white.withAlphaComponent(0.96).setFill(); bezel.fill()
    ctx.restoreGState()
    let inner = NSBezierPath(roundedRect: screen.insetBy(dx: 26, dy: 26), xRadius: 24, yRadius: 24)
    NSGradient(colors: [NSColor(red: 0.09, green: 0.10, blue: 0.24, alpha: 1), NSColor(red: 0.03, green: 0.04, blue: 0.12, alpha: 1)])!.draw(in: inner, angle: -90)
    // Pied
    NSColor.white.withAlphaComponent(0.92).setFill()
    NSBezierPath(roundedRect: NSRect(x: 472, y: 330, width: 80, height: 72), xRadius: 8, yRadius: 8).fill()
    NSBezierPath(roundedRect: NSRect(x: 372, y: 290, width: 280, height: 44), xRadius: 22, yRadius: 22).fill()

    // Symbole « power » au centre de l'écran
    let c = CGPoint(x: screen.midX, y: screen.midY)
    let ring = NSBezierPath()
    ring.appendArc(withCenter: c, radius: 92, startAngle: 120, endAngle: 60, clockwise: false)
    ring.lineWidth = 28; ring.lineCapStyle = .round
    let bar = NSBezierPath(); bar.move(to: CGPoint(x: c.x, y: c.y + 20)); bar.line(to: CGPoint(x: c.x, y: c.y + 108))
    bar.lineWidth = 28; bar.lineCapStyle = .round
    NSColor(red: 0.45, green: 0.82, blue: 1.0, alpha: 1).setStroke()
    ring.stroke(); bar.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let dir = "DissOff/Assets.xcassets/AppIcon.appiconset"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
var images: [String] = []
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"
        try! render(base * scale).write(to: URL(fileURLWithPath: "\(dir)/\(name)"))
        images.append("{\"filename\":\"\(name)\",\"idiom\":\"mac\",\"scale\":\"\(scale)x\",\"size\":\"\(base)x\(base)\"}")
    }
}
try! "{\"images\":[\(images.joined(separator: ","))],\"info\":{\"author\":\"xcode\",\"version\":1}}".write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
