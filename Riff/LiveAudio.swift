import AVFoundation
import Synchronization

enum LiveAmp: String, CaseIterable {
    case clean = "Clair"
    case crunch = "Crunch"
    case lead = "Saturé"
    case nylon = "Acoustique"
}

// One producer (the window) and one consumer (the audio render callback).
// No locks, file access or resizing in the callback.
private final class PickQueue {
    enum Event {
        case pick(string: Int, midi: Int, delay: Int)
        case slide(string: Int, midi: Int)
        case mute
        case amp(LiveAmp)
    }
    private let capacity = 256
    private let slots: UnsafeMutablePointer<Event>
    private let head = Atomic<Int>(0)
    private let tail = Atomic<Int>(0)
    init() {
        slots = .allocate(capacity: capacity)
        slots.initialize(repeating: .mute, count: capacity)
    }
    deinit {
        slots.deinitialize(count: capacity)
        slots.deallocate()
    }
    func send(_ event: Event) {
        let i = head.load(ordering: .relaxed)
        let next = (i + 1) % capacity
        guard next != tail.load(ordering: .acquiring) else { return }
        slots[i] = event
        head.store(next, ordering: .releasing)
    }
    func read() -> Event? {
        let i = tail.load(ordering: .relaxed)
        guard i != head.load(ordering: .acquiring) else { return nil }
        let event = slots[i]
        tail.store((i + 1) % capacity, ordering: .releasing)
        return event
    }
}

// Crossfade the sustained part of the DI recording over a whole number of periods.
private struct LiveTake {
    let wave: [Float]
    let span: Int
    init(_ midi: Int, _ variation: Int) {
        let source = (variation == 2 ? Acoustic.waves["n\(midi)"] : Electric.recording("g\(midi)_\(variation)")) ?? []
        let end = min(50800, source.count - 3800)
        guard end > 4000 else {
            wave = [0, 0, 0]
            span = 2
            return
        }
        let period = 32000 / Guitar.hz(midi)
        span = Int((floor(Double(end) * 0.555 / period) * period).rounded())
        let blend = min(5900, span / 3)
        var samples = Array(source[0...end])
        for i in (end - blend)...end {
            let t = Float(i - end + blend) / Float(blend)
            samples[i] += (source[i - span] - source[i]) * t * t * (3 - 2 * t)
        }
        wave = samples
    }
}

private struct LiveString {
    var midi = 40
    var take = 0
    var alternate = 0
    var nylon = false
    var phase = 0.0
    var speed = 0.0
    var target = 0.0
    var glide = 0
    var step = 0.0
    var age = 0
    var level: Float = 0
    var damping = false
    var pending = -1
    var wait = 0
    var last: Float = 0
    var tail: Float = 0

    mutating func pluck(_ note: Int, delay: Int) {
        pending = note
        wait = delay
        damping = true
    }

    mutating func slide(_ note: Int) {
        if pending >= 0 {
            pending = note
            return
        }
        guard level > 0.001 && !damping else {
            pluck(note, delay: 0)
            return
        }
        target = SampleBank.ratio * exp2(Double(note - midi) / 12)
        glide = 1850
        step = (target - speed) / Double(glide)
        age = min(49000, age)
    }

    mutating func next(_ takes: [LiveTake]) -> Float {
        if pending >= 0 {
            if wait == 0 {
                midi = max(nylon ? 36 : 40, min(76, pending))
                alternate = 1 - alternate
                take = nylon ? 74 + midi - 36 : 2 * (midi - 40) + alternate
                speed = SampleBank.ratio * exp2(Double(pending - midi) / 12)
                phase = 0
                glide = 0
                level = 1
                age = 0
                pending = -1
                damping = false
                tail = last
            } else {
                wait -= 1
            }
        }
        if level < 0.0001 {
            last = 0
            return 0
        }
        let end = takes[take].wave.count - 1
        if phase >= Double(end) { phase -= Double(takes[take].span) }
        let j = Int(phase)
        let a = takes[take].wave[j]
        let sample = a + (takes[take].wave[j + 1] - a) * Float(phase - Double(j))
        if glide > 0 {
            glide -= 1
            speed = glide == 0 ? target : speed + step
            level += (1 - level) * 0.00035
        }
        phase += speed
        age += 1
        level *= damping ? 0.982 : age > 127000 ? 0.99946 : 0.999993
        let up = min(1, Float(age) / 96)
        last = sample * level * up + tail * (1 - up)
        return last
    }
}

final class LiveMixer: @unchecked Sendable {
    private static let bank =
        (40...76).flatMap { [LiveTake($0, 0), LiveTake($0, 1)] } + (36...76).map { LiveTake($0, 2) }
    private let takes = LiveMixer.bank
    private let queue = PickQueue()
    private var strings = Array(repeating: LiveString(), count: 6)
    private var bass: Float = 0
    private var amp: Float = 0
    private var cone: Float = 0
    private var drive: Float = 1.15
    private var gain: Float = 0.49
    private var cutoff: Float = 0.53
    private var room = [Float](repeating: 0, count: 4096)
    private var cursor = 0

    func pick(_ tone: Tone, after frames: Int = 0) {
        queue.send(.pick(string: tone.string, midi: tone.midi, delay: frames))
    }
    func slide(_ tone: Tone) { queue.send(.slide(string: tone.string, midi: tone.midi)) }
    func mute() { queue.send(.mute) }
    func setAmp(_ value: LiveAmp) { queue.send(.amp(value)) }

    func render(_ samples: UnsafeMutableBufferPointer<Float>) {
        while let event = queue.read() {
            switch event {
            case .pick(let string, let midi, let delay):
                strings[string].pluck(midi, delay: delay)
            case .slide(let string, let midi):
                strings[string].slide(midi)
            case .mute:
                for i in strings.indices {
                    strings[i].pending = -1
                    strings[i].damping = true
                }
            case .amp(let preset):
                for i in strings.indices { strings[i].nylon = preset == .nylon }
                switch preset {
                case .nylon: (drive, gain, cutoff) = (0.96, 0.58, 0.94)
                case .clean: (drive, gain, cutoff) = (1.15, 0.49, 0.53)
                case .crunch: (drive, gain, cutoff) = (3.4, 0.37, 0.44)
                case .lead: (drive, gain, cutoff) = (8.4, 0.32, 0.35)
                }
            }
        }
        for i in samples.indices {
            var mix: Float = 0
            for index in 0..<6 { mix += strings[index].next(takes) }
            bass += 0.007 * (mix - bass)
            let input = drive * (mix - bass)
            let tube = input / sqrt(1 + input * input)
            amp += cutoff * (tube - amp)
            cone += 0.58 * (amp - cone)
            let dry = abs(cone) > 0.000001 ? cone * gain : 0
            samples[i] =
                dry + 0.14 * room[(cursor - 1147) & 4095]
                + 0.09 * room[(cursor - 2583) & 4095] + 0.06 * room[(cursor - 3814) & 4095]
            room[cursor] = dry
            cursor = (cursor + 1) & 4095
        }
    }
}

@MainActor
final class LiveAudio {
    let mixer = LiveMixer()
    private let engine: AVAudioEngine
    private var idle: Task<Void, Never>?

    init(engine: AVAudioEngine = AVAudioEngine()) {
        self.engine = engine
        let format = AVAudioFormat(standardFormatWithSampleRate: Phrase.rate, channels: 1)!
        let source = AVAudioSourceNode(format: format) { [mixer] _, _, count, buffers in
            let list = UnsafeMutableAudioBufferListPointer(buffers)
            guard let data = list[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            mixer.render(UnsafeMutableBufferPointer(start: data, count: Int(count)))
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    func ready() throws {
        if !engine.isRunning { try engine.start() }
        idle?.cancel()
        idle = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.engine.pause()
        }
    }
    func mute() {
        if engine.isRunning { mixer.mute() }
    }
}
