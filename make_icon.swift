import AppKit

let outDir = CommandLine.arguments[1]
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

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

    let pad = s * 0.08
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let path = CGPath(roundedRect: rect, cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)
    ctx.addPath(path)
    ctx.clip()

    let colors = [
        CGColor(red: 0.04, green: 0.62, blue: 0.56, alpha: 1),
        CGColor(red: 0.03, green: 0.30, blue: 0.42, alpha: 1),
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

    // Tunnel arch + glowing nodes
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
    ctx.setLineWidth(s * 0.075)
    ctx.setLineCap(.round)

    let cx = s * 0.5
    let cy = s * 0.46
    let r = s * 0.23
    ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: .pi, clockwise: false)
    ctx.strokePath()

    ctx.move(to: CGPoint(x: cx - r, y: cy))
    ctx.addLine(to: CGPoint(x: cx - r, y: s * 0.24))
    ctx.move(to: CGPoint(x: cx + r, y: cy))
    ctx.addLine(to: CGPoint(x: cx + r, y: s * 0.24))
    ctx.strokePath()

    // Base bridge line
    ctx.setStrokeColor(CGColor(red: 0.55, green: 0.98, blue: 0.88, alpha: 0.95))
    ctx.setLineWidth(s * 0.055)
    ctx.move(to: CGPoint(x: s * 0.20, y: s * 0.24))
    ctx.addLine(to: CGPoint(x: s * 0.80, y: s * 0.24))
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, px) in sizes {
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try! renderIcon(px: px).write(to: url)
}
