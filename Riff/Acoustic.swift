import Foundation

// FreePats Spanish Classical Guitar, CC0. Raw microphone takes, with no amp or octave pedal.
enum Acoustic {
    static let waves = SampleBank.load("Nylon")

    static func finish(_ bus: inout [Float]) {
        for i in bus.indices {
            let input = bus[i]
            bus[i] = input * 0.87 / sqrt(1 + 1.14 * input * input)
        }
    }

    private static func strike(_ h: Hit, into bus: inout [Float], at start: Int, length: Int, from: Tone? = nil) {
        let short = h.technique == .mute || h.technique == .brush
        let up = h.tick % 2 == 1
        let notes = h.strings
        for (i, note) in notes.enumerated() {
            let offset = (up ? notes.count - 1 - i : i) * (short ? 112 : 300)
            let duration = min(length - offset, short ? 2400 : length)
            guard duration > 0 else { continue }
            let first = from?.midi ?? note.midi
            var voice = Electric.Voice(
                note: first, tick: h.tick + i, length: duration, sound: .nylon,
                ringing: notes.count > 1, connected: from != nil)
            let slide = from == nil ? 0 : min(duration / 2, 10000)
            if slide > 0 {
                voice.play(&bus, at: start + offset, length: slide, note: first, to: note.midi)
            }
            voice.play(
                &bus, at: start + offset + slide, length: duration - slide, note: note.midi,
                to: h.technique == .bend ? note.midi + 2 : nil)
        }
    }

    static func preview(_ h: Hit, from: Tone? = nil) -> [Float] {
        var bus = [Float](repeating: 0, count: 51000)
        strike(h, into: &bus, at: 0, length: bus.count, from: from)
        finish(&bus)
        return bus
    }
}
