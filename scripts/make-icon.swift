// Draws the app icon. Usage: swift scripts/make-icon.swift
// Writes assets/logo.png and assets/AppIcon.icns.
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func gradient(_ context: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
    context.drawLinearGradient(gradient, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

let micCenter: CGFloat = 476

/// Microphone, on a 1024-point canvas.
func microphone() -> CGPath {
    let path = CGMutablePath()
    path.addPath(CGPath(roundedRect: CGRect(x: micCenter - 92, y: 432, width: 184, height: 356), cornerWidth: 92, cornerHeight: 92, transform: nil))
    let cradle = CGMutablePath()
    cradle.move(to: CGPoint(x: micCenter - 172, y: 544))
    cradle.addLine(to: CGPoint(x: micCenter - 172, y: 518))
    cradle.addArc(center: CGPoint(x: micCenter, y: 518), radius: 172, startAngle: .pi, endAngle: 0, clockwise: false)
    cradle.addLine(to: CGPoint(x: micCenter + 172, y: 544))
    cradle.move(to: CGPoint(x: micCenter, y: 346))
    cradle.addLine(to: CGPoint(x: micCenter, y: 252))
    cradle.move(to: CGPoint(x: micCenter - 92, y: 252))
    cradle.addLine(to: CGPoint(x: micCenter + 92, y: 252))
    path.addPath(cradle.copy(strokingWithWidth: 48, lineCap: .round, lineJoin: .round, miterLimit: 1))
    return path
}

/// The earbud is drawn upright around the origin, then turned 45 degrees.
let earbudPlace = CGAffineTransform(translationX: 690, y: 724).rotated(by: -.pi / 4)

/// Earbud that crosses out the microphone: the stem is the mute slash.
func earbud() -> CGPath {
    let stem = CGPath(roundedRect: CGRect(x: -38, y: -640, width: 76, height: 660), cornerWidth: 38, cornerHeight: 38, transform: nil)
    var headTurn = CGAffineTransform(translationX: 58, y: 14).rotated(by: -0.35)
    let head = CGPath(ellipseIn: CGRect(x: -112, y: -92, width: 224, height: 184), transform: &headTurn)
    var tipTurn = CGAffineTransform(translationX: 150, y: -34).rotated(by: -0.45)
    let tip = CGPath(roundedRect: CGRect(x: -60, y: -58, width: 120, height: 116), cornerWidth: 48, cornerHeight: 48, transform: &tipTurn)
    // Grow, then shrink by the same amount: this rounds the inner corners where the parts meet.
    let shape = stem.union(head).union(tip)
    let grown = shape.union(shape.copy(strokingWithWidth: 100, lineCap: .round, lineJoin: .round, miterLimit: 1))
    let smooth = grown.subtracting(grown.copy(strokingWithWidth: 100, lineCap: .round, lineJoin: .round, miterLimit: 1))
    var place = earbudPlace
    return smooth.copy(using: &place)!
}

/// Speaker vent on the earbud.
func vent() -> CGPath {
    var place = CGAffineTransform(translationX: 40, y: 30).rotated(by: -0.35).concatenating(earbudPlace)
    return CGPath(roundedRect: CGRect(x: -46, y: -15, width: 92, height: 30), cornerWidth: 15, cornerHeight: 15, transform: &place)
}

func render(_ pixels: Int) -> Data {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    // Tile, on Apple's 824-point icon grid.
    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tile = CGPath(roundedRect: tileRect, cornerWidth: 186, cornerHeight: 186, transform: nil)
    let shadowScale = CGFloat(pixels) / 1024
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12 * shadowScale), blur: 28 * shadowScale, color: color(0x000000, 0.35))
    context.addPath(tile); context.setFillColor(color(0x14181F)); context.fillPath()
    context.restoreGState()
    context.saveGState()
    context.addPath(tile); context.clip()
    gradient(context, [color(0x2C3442), color(0x0D1016)], from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 100))
    context.addPath(tile); context.setStrokeColor(color(0xFFFFFF, 0.14)); context.setLineWidth(6); context.strokePath()
    context.restoreGState()

    // Microphone, with a gap cut out around the earbud.
    let earbud = earbud()
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    context.saveGState()
    context.addPath(microphone()); context.clip()
    gradient(context, [color(0xFFFFFF), color(0xC9D2E0)], from: CGPoint(x: 512, y: 800), to: CGPoint(x: 512, y: 220))
    context.restoreGState()
    context.setBlendMode(.clear)
    context.setLineJoin(.round); context.setLineWidth(64)
    context.addPath(earbud); context.drawPath(using: .fillStroke)
    context.setBlendMode(.normal)
    context.endTransparencyLayer()

    context.saveGState()
    context.addPath(earbud); context.clip()
    gradient(context, [color(0xFF8A4C), color(0xFF2D55)], from: CGPoint(x: 800, y: 800), to: CGPoint(x: 300, y: 300))
    context.restoreGState()
    context.addPath(vent()); context.setFillColor(color(0x14181F, 0.85)); context.fillPath()

    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let assets = root.appendingPathComponent("assets")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AirPodMute-\(getpid()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try render(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try render(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try render(512).write(to: assets.appendingPathComponent("logo.png"))
let iconutil = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", iconset.path, "-o", assets.appendingPathComponent("AppIcon.icns").path])
iconutil.waitUntilExit()
try FileManager.default.removeItem(at: iconset)
exit(iconutil.terminationStatus)
