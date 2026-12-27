import AVFoundation
import SwiftUI
import XCTest

@testable import Riff

final class LiveGuitarTests: XCTestCase {
    let neck = NeckGeometry(size: CGSize(width: 940, height: 194))
    func point(_ string: Int, _ fret: Int) -> CGPoint {
        CGPoint(x: neck.center(fret), y: neck.y(string))
    }

    func testSweepCatchesSkippedStringsAndReturns() {
        var finger = FretStroke()
        let start = finger.move(to: point(5, 3), on: neck, tuning: .standard)
        let down = finger.move(to: point(0, 3), on: neck, tuning: .standard)
        let up = finger.move(to: point(5, 3), on: neck, tuning: .standard)
        XCTAssertEqual((start + down + up).map(\.tone.string), [5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5])
        XCTAssertTrue((start + down + up).allSatisfy { $0.tone.fret == 3 && !$0.slide })
        XCTAssertTrue(finger.move(to: point(5, 3), on: neck, tuning: .standard).isEmpty)
    }

    func testSeparateTrackpadContactsAndSlides() {
        for string in 0...5 {
            for fret in 0...12 {
                let p = CGPoint(x: (Double(fret) + 0.5) / 13, y: 1 - (Double(string) + 0.5) / 6)
                var stroke = FretStroke()
                let notes = stroke.move(to: neck.contact(p), on: neck, tuning: .dropC)
                XCTAssertEqual(notes, [StringMotion(tone: GuitarTuning.dropC.tone(string, fret))])
            }
        }
        var a = FretStroke()
        var b = FretStroke()
        let t = GuitarTuning.standard
        _ = a.move(to: point(1, 6), on: neck, tuning: t)
        _ = b.move(to: point(5, 0), on: neck, tuning: t)
        let jitter = CGPoint(x: neck.fret(6) + 2, y: neck.y(1) + neck.spacing * 0.53)
        XCTAssertTrue(a.move(to: jitter, on: neck, tuning: t).isEmpty)
        XCTAssertEqual(
            a.move(to: point(1, 7), on: neck, tuning: t), [StringMotion(tone: t.tone(1, 7), slide: true)])
        XCTAssertEqual(b.move(to: point(4, 0), on: neck, tuning: t), [StringMotion(tone: t.tone(4, 0))])
        XCTAssertEqual(
            a.move(to: point(1, 3), on: neck, tuning: t), [StringMotion(tone: t.tone(1, 3), slide: true)])
    }

    func testChordsAndKeyboard() {
        for (i, key) in [18, 19, 20, 21, 23, 22, 26, 28].enumerated() {
            XCTAssertEqual(LiveKey.decode(code: UInt16(key), letters: "&"), .select(i))
        }
        XCTAssertEqual(LiveKey.decode(code: 29, letters: "à"), .free)
        XCTAssertEqual(LiveKey.decode(code: 125, letters: ""), .down)
        XCTAssertEqual(LiveKey.decode(code: 126, letters: ""), .up)
        XCTAssertNil(LiveKey.decode(code: 49, letters: " "))
        for (i, key) in LiveKey.letters.enumerated() {
            XCTAssertEqual(LiveKey.decode(code: 0, letters: key.lowercased()), .string(5 - i))
        }
        let t = GuitarTuning.standard
        XCTAssertEqual(ChordShape.open[0].notes(t).map(\.midi), [40, 47, 52, 55, 59, 64])
        XCTAssertEqual(ChordShape.open[2].notes(t).map(\.midi), [50, 57, 62, 66])
        XCTAssertEqual(Set(ChordShape.power.map(\.name)).count, 8)
        for (tuning, chords) in [(t, ChordShape.power), (.dropC, ChordShape.drop)] {
            for chord in chords {
                let notes = chord.notes(tuning)
                XCTAssertEqual(notes.map { $0.midi - notes[0].midi }, [0, 7, 12])
                XCTAssertEqual((0...5).reversed().compactMap { chord.apply(tuning.tone($0, 8)) }, notes)
            }
        }
    }

    private func render(_ mixer: LiveMixer, _ count: Int) -> [Float] {
        var pcm = [Float](repeating: 0, count: count)
        pcm.withUnsafeMutableBufferPointer { mixer.render($0) }
        return pcm
    }

    func testPitchAfterSlidingAndRelease() {
        let mixer = LiveMixer()
        let tuning = GuitarTuning.standard
        mixer.pick(tuning.tone(1, 6))
        for fret in [6, 7, 3, 11] {
            if fret != 6 { mixer.slide(tuning.tone(1, fret)) }
            let samples = render(mixer, 16000)
            var detector = PitchDetector()
            var r = Reading.silence
            for i in stride(from: 6000, to: 14700, by: 1024) {
                r = detector.analyze(Array(samples[i..<i + 1024]), rate: Phrase.rate)
            }
            XCTAssertEqual(r.midi, tuning.tone(1, fret).midi)
        }
        mixer.mute()
        XCTAssertTrue(render(mixer, 8000).suffix(2000).allSatisfy { $0 == 0 })
    }

    func testChordsKeepEveryStringAndDampPendingPicks() {
        let notes = ChordShape.open[0].notes(.standard)
        let mixer = LiveMixer()
        for note in notes { mixer.pick(note) }
        let full = render(mixer, 16384)
        XCTAssertTrue(full.allSatisfy { abs($0) < 0.75 })
        for missing in 0...5 {
            let other = LiveMixer()
            for note in notes where note.string != missing { other.pick(note) }
            let diff = zip(full, render(other, full.count)).map { abs($0 - $1) }
            XCTAssertGreaterThan(diff.reduce(0, +) / Float(diff.count), 0.002)
        }
        mixer.pick(notes[0], after: 10000)
        mixer.mute()
        XCTAssertTrue(render(mixer, 13000).suffix(3000).allSatisfy { $0 == 0 })
    }

    func testRapidReattacksAndLongSustain() {
        let mixer = LiveMixer()
        for amp in LiveAmp.allCases {
            mixer.setAmp(amp)
            for i in 0..<72 {
                let tone = GuitarTuning.dropC.tone(i % 6, i % 13)
                if i % 7 < 2 { mixer.slide(tone) } else { mixer.pick(tone, after: (i % 6) * 21) }
                XCTAssertTrue(render(mixer, 256).allSatisfy { $0.isFinite && abs($0) < 0.75 })
            }
        }
        let tail = render(mixer, 170000)
        XCTAssertTrue(tail.allSatisfy { $0.isFinite && abs($0) < 0.75 })
        XCTAssertTrue(tail.suffix(6000).allSatisfy { $0 == 0 })
    }
}

extension LiveGuitarTests {
    @MainActor
    func testNativeFretboardSurfaceAndManualAudio() throws {
        // Detached component only. No desktop events or speaker output.
        let engine = AVAudioEngine()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        defer { engine.stop() }
        let audio = LiveAudio(engine: engine)
        let guitar = LiveGuitar(audio: audio)
        guitar.toggle(for: RiffData.lessons[0])
        XCTAssertNil(guitar.error)
        let host = NSHostingView(rootView: Fretboard(tone: nil, live: guitar))
        host.frame = CGRect(origin: .zero, size: neck.size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        let hit = try XCTUnwrap(host.hitTest(CGPoint(x: 450, y: 88)))
        let view = try XCTUnwrap(hit as? TrackpadSurface.PadView, "Wrong event target \(type(of:hit))")
        XCTAssertTrue(view.isFlipped)
        XCTAssertEqual(view.bounds.size, neck.size)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096))
        func peak() throws -> Float {
            XCTAssertEqual(try engine.renderOffline(4096, to: buffer), .success)
            let channel = try XCTUnwrap(buffer.floatChannelData?[0])
            return (0..<Int(buffer.frameLength)).map { abs(channel[$0]) }.max() ?? 0
        }
        func localEvent(_ type: NSEvent.EventType, _ at: CGPoint) throws -> NSEvent {
            let position = view.convert(at, to: nil)
            return try XCTUnwrap(
                NSEvent.mouseEvent(
                    with: type, location: position,
                    modifierFlags: [], timestamp: 1, windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1,
                    pressure: 1))
        }
        XCTAssertEqual(try peak(), 0)
        view.mouseDown(with: try localEvent(.leftMouseDown, point(1, 6)))
        XCTAssertEqual(guitar.ringing.map(\.midi), [65])
        XCTAssertGreaterThan(try peak(), 0.01)
        view.mouseDragged(with: try localEvent(.leftMouseDragged, point(1, 7)))
        XCTAssertEqual(guitar.ringing.map(\.midi), [66])
        XCTAssertGreaterThan(try peak(), 0.01)
        view.mouseDragged(with: try localEvent(.leftMouseDragged, point(5, 7)))
        XCTAssertEqual(guitar.ringing.map(\.string), [1, 2, 3, 4, 5])
        view.mouseUp(with: try localEvent(.leftMouseUp, point(5, 7)))
        XCTAssertGreaterThan(try peak(), 0.01)
        guitar.perform(.select(2), silent: true)
        XCTAssertTrue(guitar.ringing.isEmpty)
        guitar.perform(.down)
        XCTAssertEqual(guitar.ringing.map(\.midi), [50, 57, 62, 66])
        XCTAssertGreaterThan(try peak(), 0.01)
        guitar.perform(.mute)
        _ = try peak()
        _ = try peak()
        XCTAssertEqual(try peak(), 0)
        view.direct = true
        XCTAssertTrue(view.allowedTouchTypes.contains(.indirect))
        guitar.perform(.free)
        let bass = NSObject()
        let treble = NSObject()
        view.contact(bass, phase: .began, position: CGPoint(x: 0.02, y: 0.08))
        view.contact(treble, phase: .began, position: CGPoint(x: 0.50, y: 0.75))
        XCTAssertEqual(guitar.ringing.map(\.midi), [40, 65])
        XCTAssertGreaterThan(try peak(), 0.01)
        view.contact(treble, phase: .moved, position: CGPoint(x: 0.57, y: 0.75))
        XCTAssertEqual(guitar.ringing.map(\.midi), [40, 66])
        view.contact(treble, phase: .ended, position: .zero)
        guitar.perform(.select(0), silent: true)
        view.contact(treble, phase: .moved, position: CGPoint(x: 0.57, y: 0.3))
        XCTAssertTrue(guitar.ringing.isEmpty)
        view.contact(bass, phase: .moved, position: CGPoint(x: 0.02, y: 0.95))
        XCTAssertEqual(guitar.ringing.map(\.midi), [47, 52, 55, 59, 64])
        XCTAssertGreaterThan(try peak(), 0.01)
        view.direct = false
        XCTAssertFalse(view.allowedTouchTypes.contains(.indirect))
    }
}
