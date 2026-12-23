import AppKit

let outDir = CommandLine.arguments[1]
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

func cgColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, alpha])!
}

func renderIcon(px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS squircle rounded rect
    let pad = s * 0.082
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let corner = s * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // 1. Solid flat Deep Charcoal (#1E2221) base — no gradient, no glow
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setFillColor(cgColor(0x1E2221))
    ctx.fillPath()

    ctx.addPath(squircle)
    ctx.clip()

    // Coordinates (CoreGraphics y=0 is bottom, y=s is top)
    let leftCenter = CGPoint(x: s * 0.29, y: s * 0.49)
    let rightCenter = CGPoint(x: s * 0.71, y: s * 0.49)
    let ringRadius = s * 0.084
    let ringStroke = s * 0.040

    // 2. Lower dotted return arc (flat subtle bone white)
    let lowerPath = CGMutablePath()
    lowerPath.move(to: leftCenter)
    lowerPath.addCurve(
        to: rightCenter,
        control1: CGPoint(x: s * 0.39, y: s * 0.28),
        control2: CGPoint(x: s * 0.61, y: s * 0.28)
    )
    ctx.saveGState()
    ctx.addPath(lowerPath)
    ctx.setStrokeColor(cgColor(0xF8F6F0, alpha: 0.22))
    ctx.setLineWidth(s * 0.030)
    ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [s * 0.003, s * 0.068])
    ctx.strokePath()
    ctx.restoreGState()

    // 3. Upper Dual-Port Bridge Arc (pure flat Warm Bone White #F8F6F0)
    let upperPath = CGMutablePath()
    upperPath.move(to: leftCenter)
    upperPath.addCurve(
        to: rightCenter,
        control1: CGPoint(x: s * 0.38, y: s * 0.75),
        control2: CGPoint(x: s * 0.62, y: s * 0.75)
    )
    ctx.addPath(upperPath)
    ctx.setStrokeColor(cgColor(0xF8F6F0))
    ctx.setLineWidth(s * 0.052)
    ctx.setLineCap(.round)
    ctx.strokePath()

    // 4. Left Port Node (Local — pure Warm Bone White #F8F6F0 ring on #1E2221)
    let leftRect = CGRect(
        x: leftCenter.x - ringRadius,
        y: leftCenter.y - ringRadius,
        width: ringRadius * 2,
        height: ringRadius * 2
    )
    ctx.setFillColor(cgColor(0x1E2221))
    ctx.fillEllipse(in: leftRect)
    ctx.setStrokeColor(cgColor(0xF8F6F0))
    ctx.setLineWidth(ringStroke)
    ctx.strokeEllipse(in: leftRect)

    // 5. Right Port Node (Remote — solid Living Moss #2A5A43 fill with clean bone dot or solid moss ring)
    let rightRect = CGRect(
        x: rightCenter.x - ringRadius,
        y: rightCenter.y - ringRadius,
        width: ringRadius * 2,
        height: ringRadius * 2
    )
    ctx.setFillColor(cgColor(0x1E2221))
    ctx.fillEllipse(in: rightRect)
    ctx.setStrokeColor(cgColor(0x2A5A43))
    ctx.setLineWidth(ringStroke)
    ctx.strokeEllipse(in: rightRect)

    // Subtle crisp inner hairline around squircle
    let insetRect = rect.insetBy(dx: s * 0.006, dy: s * 0.006)
    let innerBorder = CGPath(roundedRect: insetRect, cornerWidth: corner - s * 0.006, cornerHeight: corner - s * 0.006, transform: nil)
    ctx.addPath(innerBorder)
    ctx.setStrokeColor(cgColor(0xF8F6F0, alpha: 0.10))
    ctx.setLineWidth(max(1.0, s * 0.010))
    ctx.strokePath()

    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, px) in sizes {
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try! renderIcon(px: px).write(to: url)
}
