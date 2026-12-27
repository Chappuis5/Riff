import AVFoundation
import Foundation

struct Reading {
    let frequency: Double
    let level: Double
    let onset: Int
    var pitch: Double { frequency > 0 ? 69 + 12 * log2(frequency / 440) : 0 }
    var midi: Int { Int(pitch.rounded()) }
    var cents: Int { Int(((pitch - Double(midi)) * 100).rounded()) }
    static let silence = Reading(frequency: 0, level: 0, onset: 0)
}

/// Pitch estimation for a single guitar string. No microphone audio is written to disk.
struct PitchDetector {
    private var window: [Float] = []
    private var previousLevel = 0.0
    private var onset = 0
    private var sinceAttack = 1.0

    mutating func analyze(_ samples: [Float], rate: Double) -> Reading {
        guard rate >= 8000, samples.count > 16 else { return .silence }
        let stride = max(1, Int((rate / 12000).rounded()))
        let decimatedRate = rate / Double(stride)
        // Leave headroom below the 65.4 Hz open C for tuning a flat sixth string.
        let limit = Int(decimatedRate / 57)
        let size = limit * 3
        var energy: Float = 0
        for i in 0..<(samples.count / stride) {
            var value: Float = 0
            for j in 0..<stride { value += samples[i * stride + j] }
            value /= Float(stride)
            window.append(value)
            energy += value * value
        }
        let level = sqrt(Double(energy) / Double(samples.count / stride))
        if window.count > size { window.removeFirst(window.count - size) }
        sinceAttack += Double(samples.count) / rate
        if level > 0.002 && sinceAttack > 0.115 && (previousLevel < 0.0014 || level > previousLevel * 1.65) {
            onset += 1
            sinceAttack = 0
        }
        previousLevel = level
        let quiet = Reading(frequency: 0, level: level, onset: onset)
        guard window.count == size, level > 0.0014 else { return quiet }

        // YIN cumulative mean normalized difference, with a parabolic refinement.
        var score = [Double](repeating: 1, count: limit + 1)
        var cumulative = 0.0
        for delay in 1...limit {
            var difference: Float = 0
            for j in 0..<(size - limit) {
                let d = window[j] - window[j + delay]
                difference += d * d
            }
            cumulative += Double(difference)
            score[delay] = Double(difference) * Double(delay) / max(cumulative, 0.0000001)
            if delay > Int(decimatedRate / 840) + 1 && score[delay - 1] < 0.18 && score[delay - 1] <= score[delay]
                && score[delay - 1] < score[delay - 2]
            {
                let a = score[delay - 2]
                let b = score[delay - 1]
                let c = score[delay]
                let shift = (a - c) / (2 * max(a + c - 2 * b, 0.000001))
                return Reading(frequency: decimatedRate / (Double(delay - 1) + shift), level: level, onset: onset)
            }
        }
        return quiet
    }
}

struct NoteFollower {
    private var previous: Reading?
    private var lastMatch: Reading?
    private var lastTime: TimeInterval = -10
    private var released = true
    private var silentFrames = 0

    mutating func accepts(_ r: Reading, target: Int, now: TimeInterval) -> Bool {
        if r.frequency == 0 {
            silentFrames += 1
            if silentFrames >= 3 { released = true }
        } else {
            silentFrames = 0
        }
        defer { previous = r }
        guard r.midi == target, previous?.midi == target, abs(r.cents) <= 42,
            now - lastTime >= 0.13
        else { return false }
        if let m = lastMatch, m.midi == target && m.onset == r.onset && !released { return false }
        lastMatch = r
        lastTime = now
        released = false
        return true
    }
}

@MainActor
final class Listener {
    enum Failure: LocalizedError {
        case access, device
        var errorDescription: String? {
            switch self {
            case .access:
                return "Autorise Riff dans Réglages Système → Confidentialité et sécurité → Microphone, puis réessaie."
            case .device: return "Aucune entrée audio disponible. Vérifie le micro dans Réglages Système → Son."
            }
        }
    }
    private var engine: AVAudioEngine?
    private var generation = 0
    func stop() {
        generation += 1
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    func begin(_ receive: @escaping (Reading) -> Void) async throws {
        stop()
        let token = generation
        let allowed = await AVCaptureDevice.requestAccess(for: .audio)
        guard token == generation else { return }
        guard allowed else { throw Failure.access }
        let input = AVAudioEngine()
        let node = input.inputNode
        let format = node.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else { throw Failure.device }
        let analyzer = Analyzer(rate: format.sampleRate)
        analyzer.install(on: node, format: format) { [weak self] reading in
            guard self?.generation == token else { return }
            receive(reading)
        }
        engine = input
        do { try input.start() } catch {
            stop()
            throw error
        }
    }
}

private final class Analyzer {
    private let queue = DispatchQueue(label: "fr.atelier.Riff.pitch", qos: .userInitiated)
    private var detector = PitchDetector()
    let rate: Double
    init(rate: Double) { self.rate = rate }
    func install(
        on node: AVAudioInputNode, format: AVAudioFormat,
        receive: @MainActor @escaping (Reading) -> Void
    ) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let values = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            self.queue.async {
                let reading = self.detector.analyze(values, rate: self.rate)
                DispatchQueue.main.async { receive(reading) }
            }
        }
    }
}
