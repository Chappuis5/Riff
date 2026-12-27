import AppKit
import SwiftUI

struct StringMotion: Equatable {
    let tone: Tone
    var slide = false
}

extension NeckGeometry {
    // NSTouch uses a bottom-left origin. Give the open strings a full zone, even on a small pad.
    func contact(_ p: CGPoint) -> CGPoint {
        let x = min(12.999, max(0, p.x * 13))
        let fret = Int(x)
        let left = fret == 0 ? inset - 12 : self.fret(fret - 1)
        return CGPoint(
            x: left + (self.fret(fret) - left) * (x - CGFloat(fret)),
            y: y(0) + max(0, min(5, (1 - p.y) * 6 - 0.5)) * spacing)
    }
}

// One stroke per finger. Interpolate every crossed string, even when a fast sweep
// arrives as a single event. A small dead band avoids oscillation at a boundary.
struct FretStroke {
    private var last: (tone: Tone, point: CGPoint)?

    mutating func move(to point: CGPoint, on neck: NeckGeometry, tuning: GuitarTuning)
        -> [StringMotion]
    {
        guard neck.spacing > 0 else { return [] }
        var p = point
        if last != nil {
            p.y = max(neck.y(0), min(neck.y(5), point.y))
            p.x = max(neck.inset - 12, min(neck.size.width - 1, point.x))
        }
        guard let hit = neck.note(at: p) else { return [] }
        var next = tuning.tone(hit.string, hit.fret)
        guard let prior = last else {
            last = (next, p)
            return [StringMotion(tone: next)]
        }
        let s = prior.tone.string
        if abs(p.y - neck.y(s)) < neck.spacing * 0.62 { next.string = s }
        if next.string == s {
            let f = prior.tone.fret
            if (next.fret > f && p.x < neck.fret(f) + 4)
                || (next.fret < f && p.x > neck.fret(f - 1) - 4)
            {
                next.fret = f
            }
            last = (next, p)
            return next.fret == f ? [] : [StringMotion(tone: next, slide: true)]
        }
        let direction = next.string > s ? 1 : -1
        var hits = [StringMotion]()
        for row in stride(from: s + direction, through: next.string, by: direction) {
            let dy = p.y - prior.point.y
            let t = dy == 0 ? 1 : max(0, min(1, (neck.y(row) - prior.point.y) / dy))
            let x = prior.point.x + (p.x - prior.point.x) * t
            let at = CGPoint(x: x, y: neck.y(row))
            let fret = row == next.string ? next.fret : (neck.note(at: at)?.fret ?? next.fret)
            hits.append(StringMotion(tone: tuning.tone(row, fret)))
        }
        last = (next, p)
        return hits
    }
}

struct TrackpadSurface: NSViewRepresentable {
    let guitar: LiveGuitar
    let tuning: GuitarTuning
    let direct: Bool
    let enabled: Bool

    func makeNSView(context: Context) -> PadView { PadView() }
    func updateNSView(_ view: PadView, context: Context) {
        // Keep all strokes alive while the other hand changes chords.
        if view.direct != direct || view.tuning != tuning || view.keys != enabled {
            view.clearStrokes()
        }
        view.guitar = guitar
        view.keys = enabled
        view.tuning = tuning
        view.direct = direct
    }
    static func dismantleNSView(_ view: PadView, coordinator: ()) {
        view.detach()
    }

    final class PadView: NSView {
        weak var guitar: LiveGuitar?
        var tuning = GuitarTuning.standard
        var keys = false
        var direct = false {
            didSet {
                if oldValue != direct {
                    allowedTouchTypes = direct ? [.indirect] : []
                    wantsRestingTouches = false
                }
            }
        }
        private var keyMonitor: Any?
        private var mouse: FretStroke?
        private var fingers = [NSObject: FretStroke]()
        private var lastTouch = -1.0
        private var neck: NeckGeometry { NeckGeometry(size: bounds.size) }
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            detach()
            guard let window else { return }
            NotificationCenter.default.addObserver(
                self, selector: #selector(lostFocus),
                name: NSWindow.didResignKeyNotification, object: window)
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.keys, let window = self.window, window.isKeyWindow,
                    window.attachedSheet == nil, event.window == window,
                    !(window.firstResponder is NSTextView),
                    event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
                    let key = LiveKey.decode(
                        code: event.keyCode, letters: event.charactersIgnoringModifiers ?? "")
                else { return event }
                if !event.isARepeat {
                    self.guitar?.perform(key, silent: event.modifierFlags.contains(.shift))
                }
                return nil
            }
        }

        func clearStrokes() {
            mouse = nil
            fingers.removeAll()
            lastTouch = -1
        }
        @objc private func lostFocus() {
            clearStrokes()
            guitar?.mute()
        }
        func detach() {
            clearStrokes()
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.didResignKeyNotification, object: nil)
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            keyMonitor = nil
        }

        override func mouseDown(with event: NSEvent) {
            // macOS may send a synthesized click after tap-to-click. Don't pick the note twice.
            if direct && (!fingers.isEmpty || event.timestamp - lastTouch < 0.14) { return }
            mouse = FretStroke()
            mouseDragged(with: event)
        }
        override func mouseDragged(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard let motions = mouse?.move(to: point, on: neck, tuning: tuning) else { return }
            guitar?.play(motions)
        }
        override func mouseUp(with event: NSEvent) { mouse = nil }

        private func track(_ event: NSEvent, phase: NSTouch.Phase) {
            guard direct, window?.isKeyWindow == true else { return }
            for touch in event.touches(matching: phase, in: self) {
                guard let id = touch.identity as? NSObject, touch.type == .indirect else { continue }
                lastTouch = event.timestamp
                contact(id, phase: phase, position: touch.normalizedPosition)
            }
        }

        func contact(_ id: NSObject, phase: NSTouch.Phase, position: CGPoint) {
            guard direct else { return }
            if phase == .ended || phase == .cancelled {
                fingers[id] = nil
                return
            }
            if phase == .began { fingers[id] = FretStroke() }
            let point = neck.contact(position)
            if let motions = fingers[id]?.move(to: point, on: neck, tuning: tuning) {
                guitar?.play(motions)
            }
        }
        override func touchesBegan(with event: NSEvent) { track(event, phase: .began) }
        override func touchesMoved(with event: NSEvent) { track(event, phase: .moved) }
        override func touchesEnded(with event: NSEvent) { track(event, phase: .ended) }
        override func touchesCancelled(with event: NSEvent) {
            fingers.removeAll()
            lastTouch = event.timestamp
            guitar?.mute()
        }
    }
}
