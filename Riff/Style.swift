import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(
            .sRGB, red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255,
            blue: Double(rgb & 255) / 255, opacity: 1)
    }
    static let base = Color(0x121215)
    static let panel = Color(0x1C1C20)
    static let raised = Color(0x2C2C31)
    static let ink = Color(0xF5F3F0)
    static let dim = Color(0xA7A7B0)
    static let peach = Color(0xFF895A)
    static let line = Color.white.opacity(0.085)
    static let mintTone = Color(0x81DBB0)
}

extension Font {
    static func label(_ size: CGFloat = 13, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
    static func digits(_ size: CGFloat = 12, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct Press: ButtonStyle {
    var radius: CGFloat = 8
    var hover: Double = 0.075
    var disabledOpacity: Double = 0.38
    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration, radius: radius, amount: hover, disabledOpacity: disabledOpacity)
    }
    private struct Content: View {
        var configuration: ButtonStyleConfiguration
        let radius: CGFloat
        let amount: Double
        let disabledOpacity: Double
        @State var over = false
        @Environment(\.isEnabled) var enabled
        var body: some View {
            configuration.label
                .contentShape(Rectangle())
                .background(.white.opacity(over && enabled ? amount : 0), in: RoundedRectangle(cornerRadius: radius))
                .opacity(!enabled ? disabledOpacity : configuration.isPressed ? 0.66 : 1)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .onHover { over = $0 }
        }
    }
}

struct ToolButton: View {
    var icon: String
    var text: String
    var on = false
    var size: CGFloat = 15
    var width: CGFloat = 34
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.label(size, .semibold))
                .frame(width: width, height: width)
                .foregroundStyle(on ? Color.peach : Color.ink)
                .background(on ? Color.peach.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(Press()).help(text).accessibilityLabel(text)
    }
}

extension View {
    func surface(_ radius: CGFloat = 16, color: Color = .panel) -> some View {
        self.background(color, in: RoundedRectangle(cornerRadius: radius))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(Color.line).allowsHitTesting(false) }
    }
    func actionLabel(primary: Bool = false) -> some View {
        self.font(.label(13, .semibold)).padding(.horizontal, 15).frame(height: 34)
            .foregroundStyle(primary ? Color.base : Color.ink)
            .background(primary ? Color.peach : Color.raised, in: RoundedRectangle(cornerRadius: 9))
    }
}

struct Brand: View {
    var body: some View {
        HStack(spacing: 5) {
            if let url = Bundle.main.url(forResource: "Mark", withExtension: "png"),
                let image = NSImage(contentsOf: url)
            {
                Image(nsImage: image).resizable().frame(width: 23, height: 23).accessibilityHidden(true)
            }
            Text("Riff").font(.system(size: 19, weight: .heavy, design: .rounded)).tracking(-0.4)
        }
    }
}

// Scalable print for the lesson banner, drawn once independently of the playhead.
struct Sunset: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let rect = Path(CGRect(origin: .zero, size: size))
            let sun = CGPoint(x: 0.73 * w, y: 0.55 * h)
            context.fill(
                rect,
                with: .radialGradient(
                    Gradient(colors: [
                        Color(0xC9534B), Color(0x643347),
                        Color(0x312138), Color(0x231E2B),
                    ]), center: sun, startRadius: 0, endRadius: w * 0.4))
            var seed: UInt64 = 521
            func random() -> CGFloat {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1
                return CGFloat(seed >> 40) / 16777216.0
            }
            for _ in 0..<240 {
                let x = w * random()
                let y = h * random()
                let s = random() * 1.65 + 0.4
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)),
                    with: .color(Color(0xFFEACD).opacity(random() * 0.85)))
            }
            let radius = h * 0.405
            let disc = Path(
                ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: 2 * radius, height: 2 * radius))
            context.fill(
                disc,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(0xFFE2A0), Color(0xFF9C5C),
                        Color(0xFF623F),
                    ]), startPoint: CGPoint(x: sun.x, y: sun.y - radius), endPoint: CGPoint(x: sun.x, y: h)))
            for (dx, dy, s) in [(0.56, 0.23, 4.0), (0.87, 0.18, 3.0), (0.817, 0.35, 2.0), (0.43, 0.38, 2.4)] {
                let x = w * dx
                let y = h * dy
                var star = Path()
                star.move(to: CGPoint(x: x - s, y: y))
                star.addQuadCurve(to: CGPoint(x: x, y: y - s * 1.5), control: CGPoint(x: x, y: y))
                star.addQuadCurve(to: CGPoint(x: x + s, y: y), control: CGPoint(x: x, y: y))
                star.addQuadCurve(to: CGPoint(x: x, y: y + s * 1.5), control: CGPoint(x: x, y: y))
                star.addQuadCurve(to: CGPoint(x: x - s, y: y), control: CGPoint(x: x, y: y))
                context.fill(star, with: .color(Color(0xFFE9CA)))
            }
            let palettes = [
                [0x542441, 0xF18D7B, 0xFF665A], [0x331B34, 0xCD5373, 0xFF9156],
                [0x251A2A, 0xAF629A, 0xF97867], [0x1D1726, 0x8A5998, 0xFF9459],
            ]
            for layer in 0...3 {
                let palette = palettes[layer]
                var lines = Path()
                for row in 0...46 {
                    let t = Double(row) / 46
                    var path = Path()
                    for i in 0...260 {
                        let x = 0.2 + 0.8 * Double(i) / 260
                        let u = (x - 0.73) * 10
                        let v = u + t * 1.3
                        var y: Double
                        switch layer {
                        case 0: y = 0.54 + 0.17 * cos(v * 1.75) + 0.13 * sin(v * 3.2 + t * 2.2)
                        case 1: y = 0.61 + 0.16 * sin(v * 2.3 + 0.8) - 0.19 * cos(v * 1.55 + 1.5)
                        case 2: y = 0.75 + 0.18 * cos(v * 1.12 + 0.7) - 0.09 * sin(v * 3 - t)
                        default: y = 0.91 + 0.13 * cos(v * 2.28 - 1.1) - 0.12 * sin(v * 1.25 + 0.22)
                        }
                        y += t * 0.93
                        let point = CGPoint(x: x * w, y: y * h)
                        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    if row == 0 {
                        var shape = path
                        shape.addLine(to: CGPoint(x: w, y: h))
                        shape.addLine(to: CGPoint(x: w * 0.2, y: h))
                        shape.closeSubpath()
                        context.fill(shape, with: .color(Color(palette[0])))
                    }
                    lines.addPath(path)
                }
                context.stroke(
                    lines,
                    with: .linearGradient(
                        Gradient(colors: [Color(palette[1]), Color(palette[2])]),
                        startPoint: CGPoint(x: 0.4 * w, y: h), endPoint: CGPoint(x: 0.95 * w, y: 0)), lineWidth: 0.83)
            }
            context.fill(
                rect,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(0x29212E), location: 0), .init(color: Color(0x29212E), location: 0.16),
                        .init(color: Color(0x29212E).opacity(0.86), location: 0.29),
                        .init(color: .clear, location: 0.59),
                    ]), startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
        }.drawingGroup().accessibilityHidden(true)
    }
}
