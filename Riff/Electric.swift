import Foundation

enum Electric {
    private static let rate = Phrase.rate
    private static let extra = SampleBank.load("Electric")
    static func recording(_ key: String) -> [Float]? { SampleBank.waves[key] ?? extra[key] }

    enum Sound: Equatable {
        case nylon, clean, fuzz
        init(_ song: RiffData, bar: Int, fuzz: Bool) { self = fuzz ? .fuzz : .clean }
        var slow: Bool { false }
        var driven: Bool { self == .fuzz }
        var glide: Double { self == .fuzz ? 0.043 : 0.107 }
        var vibrato: Double { self == .nylon ? 0.0025 : 0 }
    }

    /// Keep a single pick attack through a chain of slides. For long holds
    /// blend back into the steady part of the recording at a whole period.
    struct Voice {
        let key: String
        private let pcm: [Float]
        private let pitch: Int
        private let loopEnd: Int
        private let span: Int
        private let blend: Int
        private let level: Float
        private var position = 0.0
        private var age = 0
        private let sound: Sound
        private let ringing: Bool
        private let pickup: Int
        init(note: Int, tick: Int, length: Int, sound: Sound, ringing: Bool, connected: Bool) {
            self.sound = sound
            self.ringing = ringing
            pitch = sound == .nylon ? max(31,min(note,76)) : (note < 40 ? note + 12 : note)
            pickup = tick % 8
            let feel = (tick * 13 + tick / 3 + pitch * 7) % 17
            let short =
                !connected && !ringing && length < 9400
            if sound == .nylon {
                key = "n\(pitch)"
            } else if short {
                key = "s\(pitch)"
            } else if sound.slow || (sound != .fuzz && !sound.driven && !ringing && feel < 6) {
                key = "p\(pitch)"
            } else {
                // The black guitar has a steadier low fundamental through the octave pedal.
                let take = ringing || note < 40 ? 0 : (tick / 2 + tick / 5 + pitch) % 2
                key = "g\(pitch)_\(take)"
            }
            let samples = (sound == .nylon ? Acoustic.waves[key] : Electric.recording(key)) ?? []
            pcm = samples
            loopEnd = min(50800, samples.count - 3800)
            let period = 32000.0 / Guitar.hz(pitch)
            span = Int((floor(Double(loopEnd) * 0.555 / period) * period).rounded())
            blend = min(5900, max(0, span / 3))
            if sound == .fuzz {
                level = [1.0, 0.87, 0.91, 0, 1.0, 0.8, 0, 0.95][pickup]
            } else {
                let weight: Float = tick.isMultiple(of: 4) ? 1 : 0.91
                level = weight * (0.95 + Float(feel) * 0.006) * (ringing ? 0.84 : 1)
            }
        }

        mutating func play(_ bus: inout [Float], at start: Int, length: Int, note: Int, to target: Int?) {
            guard pcm.count > 4000, span > 0, length > 0, start >= 0, start < bus.count else { return }
            let speedNow = SampleBank.ratio * exp2(Double(note - pitch) / 12)
            let speedEnd = SampleBank.ratio * exp2(Double((target ?? note) - pitch) / 12)
            let glide = min(Double(length) * 0.55, rate * sound.glide)
            let rise: Double = sound.slow ? 0.18 : (sound == .fuzz ? 0.004 : 0.0014)
            let fall: Double = ringing ? 0.52 : sound.slow ? 0.37 : sound == .fuzz ? 0.019 : 0.046
            let attack = Float(min(rate * rise, Double(length) * 0.25))
            let release = Float(min(rate * fall, Double(length) * 0.33))
            let depth = ringing ? 0.0 : sound.vibrato
            let vibratoRate = 2 * Double.pi * (4.8 + Double(pitch % 5) * 0.12) / rate
            let scoop = sound == .fuzz && age == 0 ? (pickup == 2 ? -0.212 : pickup == 7 ? -0.072 : 0) : 0
            let decay: Double = ringing ? 0.27 : sound.slow ? 0.10 : 0.16
            var envelope = exp(-Double(age) / rate * decay)
            let attenuation = exp(-decay / rate)
            for i in 0..<min(bus.count - start, length) {
                if position >= Double(loopEnd) { position -= Double(span) }
                let j = Int(position)
                let fraction = Float(position - Double(j))
                var sample = pcm[j] + (pcm[j + 1] - pcm[j]) * fraction
                if j >= loopEnd - blend && blend > 0 {
                    let k = j - span
                    let other = pcm[k] + (pcm[k + 1] - pcm[k]) * fraction
                    let u = Float(j - loopEnd + blend) / Float(blend)
                    sample += (other - sample) * u * u * (3 - 2 * u)
                }
                let t = Double(age) / rate
                let up = min(1, Float(age) / attack)
                let down: Float = target == nil ? min(1, Float(length - i - 1) / release) : 1
                let sustain = Float(min(1.95, 1 + t * 0.68) * envelope)
                bus[start + i] += sample * up * down * level * sustain
                let u = max(0, 1 - Double(length - i - 1) / glide)
                let ratio = speedNow + (speedEnd - speedNow) * u * u * (3 - 2 * u)
                let vibrato =
                    depth == 0
                    ? 0 : sin(vibratoRate * Double(age) + 0.23 * sin(5 * t)) * depth * max(0, min(1, (t - 0.21) * 3))
                let bend = max(0, 1 - t / 0.078)
                position += ratio * (1 + vibrato + scoop * bend * bend)
                envelope *= attenuation
                age += 1
            }
        }
    }

    /// Shape the DI signal before adding room reflections. Only the guitar
    /// passes through the amp and pedals, leaving the rhythm section dry.
    private static func process(_ bus: inout [Float], sound: Sound, echo: Bool, pan: Float, first: Int) {
        let fuzz = sound == .fuzz
        let driven = sound.driven
        let gain: Float = fuzz ? 8.6 : driven ? 3.65 : sound.slow ? 2.30 : 1.48
        let level: Float = fuzz ? 0.42 : 0.64
        let cutoff: Float = fuzz ? 0.29 : 0.55
        let highpass: Float = fuzz ? 0.0043 : 0.008
        var low: Float = 0
        var mid: Float = 0
        var speaker: Float = 0
        var cab: Float = 0
        var dc: Float = 0
        let chorus = sound == .clean
        let offset = Double(first)
        for i in first..<bus.count {
            let v = bus[i]
            low += highpass * (v - low)
            let bright = v - low
            mid += 0.135 * (bright - mid)
            let input: Float = fuzz ? bright - 0.48 * mid : bright + 0.12 * mid
            let wet = input * gain
            let clip = wet / sqrt(1 + wet * wet)
            speaker += cutoff * (clip - speaker)
            cab += cutoff * (speaker - cab)
            dc += highpass * (cab - dc)
            var output = (cab - 0.60 * dc) * level
            if chorus {
                let delay = 694 + 98 * sin((Double(i) - offset) * 0.000108 + Double(pan) * 0.89)
                let k = i - Int(delay)
                if k > first {
                    let delayed = bus[k] + (bus[k - 1] - bus[k]) * Float(delay - Double(Int(delay)))
                    output += delayed * 0.23
                }
            }
            bus[i] = output
        }
        if fuzz && pan != 0 {
            // Different early reflections on the two sides of the stereo bounce.
            let lag = Int(621 + pan * 107)
            for i in min(bus.count, first + lag)..<bus.count {
                bus[i] += 0.12 * bus[i - lag]
            }
        }
        if echo {
            let width = Int(pan * 146)
            let taps: [(Int, Float)]
            if sound == .clean {
                taps = [(1173 - width, 0.13), (2391 + width, 0.092), (12128 + 3 * width, 0.226)]
            } else {
                taps = [(1567 + width, 0.133), (2633 - width, 0.096), (6029 + width, 0.082)]
            }
            for (lag, amount) in taps where first + lag < bus.count {
                var smooth: Float = 0
                for i in (first + lag)..<bus.count {
                    smooth += 0.38 * (bus[i - lag] - smooth)
                    bus[i] += amount * smooth
                }
            }
            let hall: Bool
            hall = false
            let feedback: Float = hall ? 0.68 : 0.46
            let amount: Float = hall ? 0.092 : 0.059
            // Diffuse reflections. Delay lines have unequal lengths and a
            // damped, energy-preserving feedback matrix before attenuation.
            var room = [Float](repeating: 0, count: 16384)
            let a = 1789 + width
            let b = 2357 - width
            let c = 2939 + width
            let d = 3547 - width
            var l: Float = 0
            var r: Float = 0
            var u: Float = 0
            var v: Float = 0
            for i in first..<bus.count {
                l += 0.38 * (room[(i - a) & 4095] - l)
                r += 0.38 * (room[4096 + ((i - b) & 4095)] - r)
                u += 0.38 * (room[8192 + ((i - c) & 4095)] - u)
                v += 0.38 * (room[12288 + ((i - d) & 4095)] - v)
                let x = bus[i]
                let index = i & 4095
                let common = (l + r + u + v) * 0.5
                room[index] = x + feedback * (l - common)
                room[4096 + index] = x + feedback * (r - common)
                room[8192 + index] = x + feedback * (u - common)
                room[12288 + index] = x + feedback * (v - common)
                bus[i] += (l - r + u + v) * amount
            }
        }
        let edge = min(echo ? 1450 : 128, bus.count - first)
        if edge > 0 { for i in 0..<edge { bus[bus.count - 1 - i] *= Float(i) / Float(edge) } }
    }

    private static func sequence(
        _ hits: [Hit], song: RiffData, options: PlayOptions, frames: Int, first: Int,
        pan: Float, preview: Bool = false, clock: (Int) -> Int
    ) -> [Float] {
        var bus = [Float](repeating: 0, count: frames)
        guard let initial = hits.first else { return bus }
        let sound: Sound = options.acoustic ? .nylon : Sound(song, bar: initial.bar, fuzz: options.fuzz)
        var carry: Voice?
        let size = song.ticksPerBar
        for (i, h) in hits.enumerated() {
            let next = i + 1 < hits.count ? hits[i + 1] : nil
            let shift = 0
            let note = h.tone.midi + shift
            let target = next.flatMap { $0.slide ? $0.tone.midi + shift : nil }
            let ring = song.id == "study-minor"
            let start = clock(h.tick)
            var stop = song.builtIn ? h.tick + (h.duration ?? 1) : (next?.tick ?? (h.tick + 2))
            if ring && !preview {
                stop =
                    hits.dropFirst(i + 1).first(where: { $0.bar == h.bar && $0.tone.string == h.tone.string })?.tick
                    ?? (h.bar + 1) * size
            }
            let delay = 0
            let length = min(clock(stop), frames) - start - delay
            var voice =
                carry
                ?? Voice(
                    note: note, tick: h.tick, length: length, sound: sound, ringing: ring, connected: target != nil)
            voice.play(&bus, at: start + delay, length: length, note: note, to: target)
            carry = target == nil ? nil : voice
        }
        if options.acoustic { Acoustic.finish(&bus); return bus }
        process(&bus, sound: sound, echo: options.echo && song.isSong, pan: pan, first: first)
        return bus
    }

    static func render(_ p: Phrase, into output: inout [Float], pan: Float, tail: inout [Float]) {
        let song = p.passage.riff
        guard p.options.guide else {
            tail = []
            return
        }
        let ticks = p.start..<p.end
        let hits = song.hits.filter { ticks.contains($0.tick) }
        // Carry only the effects tail across consecutive pages. Isolating
        // a bar, restarting and looping all begin with a clean guitar bus.
        let extend = song.isSong && !p.options.acoustic && p.options.echo && p.end < p.passage.range.upperBound
        let extraFrames = extend ? Int(rate * 1.16) : 0
        let bus = sequence(
            hits, song: song, options: p.options, frames: output.count + extraFrames, first: p.frame(p.start), pan: pan,
            clock: p.frame)
        for i in output.indices { output[i] += bus[i] }
        for i in 0..<min(output.count, tail.count) { output[i] += tail[i] }
        tail = Array(bus.suffix(extraFrames))
    }

    static func preview(_ h: Hit, from: Tone?, song: RiffData, options: PlayOptions) -> [Float] {
        let lead = from == nil ? 0 : Int(rate * 0.235)
        let hold = Int(rate * 0.56)
        let count = lead + hold + Int(rate * (song.isSong ? 0.32 : 0.03))
        var line = [Hit]()
        if let from {
            line.append(Hit(tick: h.tick - 1, tone: from, subdivisions: song.ticksPerBeat, duration: 1))
        }
        var last = h
        last.duration = 1
        line.append(last)
        let samples = sequence(line, song: song, options: options, frames: count, first: 0, pan: 0, preview: true) {
            tick in
            tick < h.tick ? 0 : tick == h.tick ? lead : lead + hold
        }
        return samples.map { $0 / (1 + 0.48 * abs($0)) }
    }

    static func fret(_ tone: Tone) -> [Float] {
        var out = [Float](repeating: 0, count: 26000)
        var voice = Voice(note: tone.midi, tick: 0, length: out.count, sound: .clean, ringing: false, connected: false)
        voice.play(&out, at: 0, length: out.count, note: tone.midi, to: nil)
        process(&out, sound: .clean, echo: false, pan: 0, first: 0)
        return out
    }
}
