import SwiftUI

extension GraphicsContext {
    fileprivate func line(
        _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ color: Color, _ weight: Double = 1,
        dash: [CGFloat] = []
    ) {
        var path = Path()
        path.move(to: CGPoint(x: x1, y: y1))
        path.addLine(to: CGPoint(x: x2, y: y2))
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round, dash: dash))
    }

    fileprivate func label(_ value: String, _ x: Double, _ y: Double, _ font: Font, _ color: Color) {
        draw(Text(value).font(font).foregroundColor(color), at: CGPoint(x: x, y: y))
    }
    func dot(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
    }
}

struct TabViewScore: View {
    let model: Session
    @State private var hovered: Int?
    var body: some View {
        let data = model.riff
        let current = model.hit
        let bars = model.visibleBars
        let total = data.ticksPerBar
        let beat = data.ticksPerBeat
        let unit = 1
        let half = Double(unit) * 0.5
        let ticks = (bars.lowerBound * total)..<(bars.upperBound * total)
        let notes = data.hits.filter { ticks.contains($0.tick) }
        let tick = model.tick
        let bar = model.bar
        let hidden = model.hidden
        let active = model.mode == .follow ? Color.mintTone : Color.peach
        let resting = model.resting
        let visible = !resting && (!model.playing || model.countBeat != nil || model.passage.hit(at: tick) != nil)
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let x0 = 34.0
            let step = (w - x0 - 4) / Double(ticks.count)
            let column = step * Double(unit)
            let dy = (h - 48) / 5
            let y0 = 31.0
            let end = Double(model.passage.range.upperBound)
            let cursor = x0 + (min(tick + half, (tick + end) / 2) - Double(ticks.lowerBound)) * step
            ZStack(alignment: .topLeading) {
                Canvas { g, _ in
                    for i in stride(from: ticks.lowerBound, through: ticks.upperBound, by: unit) {
                        let x = x0 + Double(i - ticks.lowerBound) * step
                        if i % total == 0 {
                            g.line(x, y0 - 7, x, h - 10, Color(0x696970), 1.25)
                        } else if i % beat == 0 {
                            g.line(x, y0 - 3, x, h - 14, Color.white.opacity(0.13), 1, dash: [2, 4])
                        }
                        if i < ticks.upperBound {
                            let selected = bar == nil || bar == i / total
                            let on = Int(tick) / beat == i / beat
                            let color = on && i % beat == 0 ? active : Color.dim.opacity(selected ? 0.95 : 0.4)
                            let px = x + column / 2
                            if i % beat == 0 {
                                g.label("\(i % total / beat + 1)", px, 8, .digits(12, .bold), color)
                            } else if beat / unit == 3 || i % (beat / 2) == 0 {
                                g.dot(px, 8, 1.3, color.opacity(0.6))
                            }
                        }
                    }
                    for string in 0..<6 {
                        let y = y0 + Double(string) * dy
                        let on = !hidden && !resting && current.strings.contains { $0.string == string }
                        g.label(data.tuning.labels[string], 9, y, .digits(13, .semibold), on ? active : .dim)
                        g.line(x0, y, w - 4, y, on ? active.opacity(0.56) : Color(0x515158), string >= 4 ? 1.25 : 0.9)
                    }
                    if cursor < w - 3 {
                        let width = min(column - 2, 31)
                        let glow = CGRect(x: cursor - width / 2, y: 21, width: width, height: h - 24)
                        g.fill(Path(roundedRect: glow, cornerRadius: 7), with: .color(active.opacity(0.10)))
                        g.line(cursor, 24, cursor, h - 6, active, 1.55)
                        var caret = Path()
                        caret.move(to: CGPoint(x: cursor - 5, y: 19))
                        caret.addLine(to: CGPoint(x: cursor + 5, y: 19))
                        caret.addLine(to: CGPoint(x: cursor, y: 25))
                        caret.closeSubpath()
                        g.fill(caret, with: .color(active))
                    }
                    if data.isSong {
                        for i in stride(from: ticks.lowerBound, to: ticks.upperBound, by: unit)
                        where data.isRest(at: Double(i)) {
                            let rect = CGRect(
                                x: x0 + Double(i - ticks.lowerBound) * step, y: y0 - 5,
                                width: column, height: dy * 5 + 10)
                            g.fill(Path(rect), with: .color(Color.black.opacity(0.21)))
                        }
                    }
                    for (i, note) in notes.enumerated() {
                        let x = x0 + (Double(note.tick - ticks.lowerBound) + half) * step
                        let y = y0 + Double(note.tone.string) * dy
                        let selected = bar == nil || bar == note.bar
                        let on = current.id == note.id && visible
                        if data.hasChords {
                            let changed =
                                i == 0 || notes[i - 1].tone != note.tone || notes[i - 1].technique != note.technique
                            if g.chordColumn(
                                note, x: x, y: y0, dy: dy, step: step, active: active,
                                on: on, selected: selected, hover: hovered == note.id, hidden: hidden,
                                chordChange: changed)
                            {
                                continue
                            }
                        }
                        if !hidden && note.slide && i > 0 && (bar == nil || notes[i - 1].bar == note.bar) {
                            let last = notes[i - 1]
                            let down = last.tone.fret > note.tone.fret
                            let startX = x0 + (Double(last.tick - ticks.lowerBound) + half) * step
                            let space = min((x - startX) / 2 - 5, 15)
                            if note.tick % total == 0 { g.dot((startX + x) / 2, y, 7, .panel) }
                            g.line(
                                startX + space, y + (down ? -5 : 5), x - space, y + (down ? 5 : -5),
                                active.opacity(selected ? 0.95 : 0.37), 1.8)
                        }
                        if let duration = note.duration, duration > unit, !hidden {
                            g.line(
                                x + 7, y, x + Double(duration - unit) * step + column * 0.32, y,
                                active.opacity(selected ? (on ? 0.9 : 0.45) : 0.18), 2.8)
                        }
                        let r = min(15.5, (column - 1) / 2)
                        let ink: Color = selected ? .ink : .dim.opacity(0.5)
                        if !hidden {
                            let width = note.tone.fret > 9 ? 25.0 : 19.0
                            g.fill(
                                Path(CGRect(x: x - width / 2, y: y - 8, width: width, height: 16)), with: .color(.panel)
                            )
                        }
                        if on { g.dot(x, y, r, active) } else if hovered == note.id { g.dot(x, y, r, Color.raised) }
                        if !hidden {
                            let font = Font.system(size: note.tone.fret > 9 ? 16 : 19, weight: .bold, design: .rounded)
                            g.label(String(note.tone.fret), x, y, font, on ? .base : ink)
                        } else {
                            g.dot(x, y, 3, on ? .base : ink)
                        }
                    }
                }
                ForEach(notes) { note in
                    let label = hidden ? "Temps \(note.tick % total / beat + 1)" : note.caption
                    Button {
                        model.seek(note)
                    } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label)
                    .help(label)
                    .frame(width: column, height: h)
                    .onHover { if $0 { hovered = note.id } else if hovered == note.id { hovered = nil } }
                    .offset(x: x0 + Double(note.tick - ticks.lowerBound) * step)
                }
                if let count = model.countBeat {
                    HStack(spacing: 12) {
                        Text("Départ").font(.label(14, .bold))
                        ForEach(1...4, id: \.self) { i in
                            Text(String(i)).font(.digits(18, .bold))
                                .foregroundStyle(i == count ? Color.base : .dim)
                                .frame(width: 34, height: 34).background(
                                    i == count ? Color.peach : .raised, in: Circle())
                        }
                    }.padding(12).surface(24, color: .base)
                        .position(x: w / 2, y: h / 2)
                }
            }
        }
    }
}

struct NeckGeometry {
    let size: CGSize
    let inset: CGFloat = 38
    var spacing: CGFloat { (size.height - 56) / 5 }
    var nut: CGFloat { inset + 19 }
    func y(_ string: Int) -> CGFloat { 16 + spacing * Double(string) }
    func fret(_ n: Int) -> CGFloat {
        nut + (size.width - nut - 2) * 2 * (1 - exp2(-Double(n) / 12))
    }
    func center(_ n: Int) -> CGFloat { n == 0 ? nut - 17 : (fret(n - 1) + fret(n)) / 2 }
    func note(at point: CGPoint) -> Tone? {
        guard point.x >= inset - 13, point.y < size.height - 24 else { return nil }
        let string = min(5, max(0, Int(((point.y - 16) / spacing).rounded())))
        let n = (0...12).first { point.x < fret($0) } ?? 12
        return Tone(string: string, fret: n)
    }
}

struct Fretboard: View {
    let tone: Tone?
    var upcoming: Tone?
    var additional: [Tone] = []
    var tuning: GuitarTuning = .standard
    var targetColor: Color = .peach
    var pick: ((Tone) -> Void)?
    var live: LiveGuitar?
    @State private var over: Tone?

    var body: some View {
        GeometryReader { geo in
            let layout = NeckGeometry(size: geo.size)
            let targets = tone.map { [$0] + additional } ?? []
            let ringing = live?.ringing ?? []
            let direct = live?.direct == true
            let chord = live?.chord
            let w = geo.size.width
            let h = geo.size.height - 24
            Canvas { g, _ in
                let base = CGRect(x: layout.nut, y: 1, width: w - layout.nut, height: h - 2)
                let neck = Path(roundedRect: base, cornerRadius: 5)
                g.fill(
                    neck,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(0x322A2B), Color(0x55403A), Color(0x3D302F),
                            Color(0x493733), Color(0x332929),
                        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                g.drawLayer { layer in
                    layer.clip(to: neck)
                    for i in 0..<200 {
                        let y = h * Double(i) / 200
                        let a = sin(Double(i) * 4.123)
                        let x = layout.nut + w * 0.42 * (a + 1)
                        layer.line(x - 195, y, x + 378, y + a * 1.6, (a > 0 ? Color.white : .black).opacity(0.042), 0.7)
                    }
                    for n in 1...12 {
                        let x = layout.fret(n)
                        layer.line(x - 2, 0, x - 2, h, Color.black.opacity(0.42), 3)
                        layer.line(x, 0, x, h, Color(0x9B8B80), 3.7)
                        layer.line(x - 0.8, 0, x - 0.8, h, Color(0xD5C9B8), 1)
                        if [3, 5, 7, 9, 12].contains(n) {
                            for y in (n == 12 ? [h / 2 - layout.spacing, h / 2 + layout.spacing] : [h / 2]) {
                                layer.dot(layout.center(n), y, 5, Color(0xD2C2AE).opacity(0.63))
                            }
                        }
                    }
                }
                g.stroke(neck, with: .color(Color.white.opacity(0.12)), lineWidth: 1)
                g.line(layout.nut, 3, layout.nut, h - 3, Color(0xD7CCB7), 5)
                for n in 0...12 {
                    let isCurrent = targets.contains { $0.fret == n }
                    g.label(
                        "\(n)", layout.center(n), h + 15, .digits(12, isCurrent ? .bold : .medium),
                        isCurrent ? targetColor : .dim)
                }
                for i in 0..<6 {
                    let y = layout.y(i)
                    let thickness = 0.85 + Double(i) * 0.43
                    let active = targets.contains { $0.string == i }
                    let sounding = ringing.contains { $0.string == i }
                    let tint: Color = sounding ? .mintTone : active ? targetColor : .dim
                    let muted = chord.map { $0.frets[5 - i] < 0 } ?? false
                    g.label(tuning.labels[i], 9, y, .digits(13, .semibold), tint)
                    g.line(29, y + 1.6, w - 2, y + 1.6, Color.black.opacity(0.72), thickness + 0.9)
                    g.line(29, y, w - 2, y, active || sounding ? tint : Color(0xA29C97), thickness)
                    g.line(
                        29, y - thickness * 0.28, w - 2, y - thickness * 0.28,
                        sounding ? .mintTone : active ? Color(0xFFDEB5) : Color(0xF5EFE7).opacity(muted ? 0.19 : 0.85), 0.72)
                    if muted {
                        g.line(29, y, w - 2, y, Color.black.opacity(0.52), thickness + 1)
                    }
                }
                if let hover = over, !direct, !targets.contains(hover), hover != upcoming && !ringing.contains(hover) {
                    g.dot(layout.center(hover.fret), layout.y(hover.string), 12, Color.white.opacity(0.25))
                }
                if let next = upcoming {
                    let x = layout.center(next.fret)
                    let y = layout.y(next.string)
                    g.dot(x, y, 13.4, Color(0x292327))
                    g.stroke(
                        Path(ellipseIn: CGRect(x: x - 13, y: y - 13, width: 26, height: 26)), with: .color(.ink),
                        lineWidth: 1.55)
                    g.label(String(next.fret), x, y, .label(14, .bold), .ink)
                }
                for note in targets.filter({ !ringing.contains($0) }) + ringing {
                    let targetColor: Color = ringing.contains(note) ? .mintTone : self.targetColor
                    let radius = additional.isEmpty && ringing.count <= 1 ? 15 : min(15, layout.spacing * 0.47)
                    let x = layout.center(note.fret)
                    let y = layout.y(note.string)
                    g.dot(x, y, radius + 3.5, targetColor.opacity(0.24))
                    g.dot(x, y, radius, targetColor)
                    g.label(String(note.fret), x, y, .label(min(16, radius * 1.35), .heavy), .base)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let p) = phase, (pick != nil || live != nil), let t = layout.note(at: p) {
                    let tone = tuning.tone(t.string, t.fret)
                    over = chord == nil ? tone : chord?.apply(tone)
                } else { over = nil }
            }
            .onTapGesture { location in
                if let note = layout.note(at: location) { pick?(tuning.tone(note.string, note.fret)) }
            }
            .overlay {
                if let live {
                    TrackpadSurface(guitar: live, tuning: tuning, direct: direct, enabled: live.enabled)
                }
            }
            .accessibilityLabel(tone?.description ?? "Manche · \(tuning.rawValue)")
        }
    }
}

extension GraphicsContext {
    // The top two strings stay free on every three-string chord.
    fileprivate func chordColumn(
        _ h: Hit, x: Double, y: Double, dy: Double, step: Double, active: Color, on: Bool, selected: Bool, hover: Bool,
        hidden: Bool, chordChange: Bool
    ) -> Bool {
        let opacity = selected ? 1.0 : 0.36
        if h.technique == .hold && h.duration == 4 {
            let py = y + Double(h.tone.string) * dy
            if !hidden {
                line(x - step * 0.45, py, x + step * 3.4, py, active.opacity(opacity * 0.58), 2.6, dash: [4, 3])
            }
            return true
        }
        if h.technique == .hold || h.technique == .rest {
            let pause = h.technique == .rest
            let cx = x + step * 7.5
            let cy = y + 2.5 * dy
            let area = CGRect(x: cx - 96, y: cy - 13, width: 192, height: 26)
            fill(Path(roundedRect: area, cornerRadius: 9), with: .color(.panel))
            let text = pause ? "Silence guitare  ·  \(h.bar-103)/8" : "Laisse sonner"
            label(text, cx, cy, .label(13, .semibold), (pause ? Color.mintTone : active).opacity(opacity))
            return true
        }
        if h.technique == .bend && !hidden {
            label("↗ 1 ton", x + 14, y, .label(12, .bold), active.opacity(opacity))
        }
        guard h.strings.count > 1 else { return false }
        let muted = h.technique == .mute
        let color = (muted ? Color.mintTone : .ink).opacity(opacity)
        let r = min(11, step * 0.45, dy * 0.49)
        if !hidden {
            dot(x, y, r, .panel)
            label(h.stroke, x, y, .label(min(16, dy), .heavy), on ? active : color)
            if (h.technique == .power || h.technique == .openC) && chordChange {
                let box = CGRect(x: x - step * 0.48, y: y + dy - 7, width: step * 0.96, height: 14)
                fill(Path(roundedRect: box, cornerRadius: 3), with: .color(.panel))
                label(h.chord, x, y + dy, .label(min(12, step * 0.43), .bold), active.opacity(opacity))
            }
        }
        let top = y + Double(h.tone.string - 2) * dy
        let rect = CGRect(x: x - r - 1, y: top - r, width: 2 * r + 2, height: 2 * dy + 2 * r)
        fill(Path(roundedRect: rect, cornerRadius: r), with: .color(on ? active : hover ? .raised : .panel))
        for t in h.strings {
            let py = y + Double(t.string) * dy
            if hidden {
                dot(x, py, 2.4, on ? .base : color)
            } else {
                label(muted ? "×" : String(t.fret), x, py, .label(min(17, dy * 0.95), .bold), on ? .base : color)
            }
        }
        return true
    }
}
