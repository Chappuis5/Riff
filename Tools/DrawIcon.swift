import AppKit

func paint(size: Int, mark: Bool) {
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    let ctx = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    if !mark {
        let base = NSBezierPath(
            roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
        ctx.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = CGFloat(size) * 0.024
        shadow.shadowOffset = .init(width: 0, height: -CGFloat(size) * 0.018)
        shadow.shadowColor = .black.withAlphaComponent(0.4)
        shadow.set()
        NSColor.black.setFill()
        base.fill()
        ctx.restoreGraphicsState()
        NSGradient(
            starting: NSColor(srgbRed: 0.29, green: 0.21, blue: 0.31, alpha: 1),
            ending: NSColor(srgbRed: 0.09, green: 0.065, blue: 0.115, alpha: 1))!.draw(in: base, angle: -92)
        NSColor.white.withAlphaComponent(0.19).setStroke()
        base.lineWidth = 5
        base.stroke()
    } else {
        ctx.cgContext.translateBy(x: -277, y: -277)
        ctx.cgContext.scaleBy(x: 1.54, y: 1.54)
    }
    let p = NSBezierPath()
    p.move(to: .init(x: 512, y: 195))
    p.curve(to: .init(x: 211, y: 623), controlPoint1: .init(x: 417, y: 195), controlPoint2: .init(x: 211, y: 471))
    p.curve(to: .init(x: 813, y: 623), controlPoint1: .init(x: 211, y: 849), controlPoint2: .init(x: 813, y: 849))
    p.curve(to: .init(x: 512, y: 195), controlPoint1: .init(x: 813, y: 471), controlPoint2: .init(x: 607, y: 195))
    p.close()
    NSGradient(colors: [
        .init(srgbRed: 1, green: 0.77, blue: 0.44, alpha: 1),
        .init(srgbRed: 1, green: 0.48, blue: 0.27, alpha: 1),
        .init(srgbRed: 0.95, green: 0.26, blue: 0.32, alpha: 1),
    ])!.draw(in: p, angle: -72)
    p.addClip()
    ctx.cgContext.setBlendMode(mark ? .clear : .normal)
    NSColor(srgbRed: 0.176, green: 0.126, blue: 0.19, alpha: 1).setStroke()
    for i in 0...2 {
        let y = CGFloat(363 + i * 93)
        let curve = NSBezierPath()
        curve.move(to: .init(x: 188, y: y))
        curve.curve(
            to: .init(x: 847, y: y + 92), controlPoint1: .init(x: 495, y: y + 243),
            controlPoint2: .init(x: 550, y: y - 136))
        curve.lineWidth = 41
        curve.stroke()
    }
    ctx.flushGraphics()
    let file = mark ? "Riff/Assets/Mark.png" : ".build/Riff.iconset/icon_\(size)x\(size).png"
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}
for s in [16, 32, 64, 128, 256, 512, 1024] { paint(size: s, mark: false) }
paint(size: 128, mark: true)
