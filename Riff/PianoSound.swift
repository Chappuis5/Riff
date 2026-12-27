import AVFoundation
import Foundation

// FreePats Upright Piano KW (CC0). Use the nearest recorded string in each velocity layer.
enum Upright {
  static let waves = SampleBank.load("Upright")
  static let layers = ["p", "f"].map { layer in
    waves.keys.filter { $0.hasPrefix(layer) }.compactMap { Int($0.dropFirst()) }.sorted()
  }
  static func add(
    _ midi: Int, to out: inout [Float], at start: Int, length: Int, velocity: Int = 76,
    gain: Float = 1
  ) {
    let loud = velocity > 80
    guard start >= 0, start < out.count, length > 0,
      let base = layers[loud ? 1 : 0].min(by: { abs($0 - midi) < abs($1 - midi) }),
      let wave = waves[(loud ? "f" : "p") + String(base)]
    else { return }
    let step = (32000 / Phrase.rate) * exp2(Double(midi - base) / 12)
    let count = min(length, out.count - start, Int(Double(wave.count - 1) / step))
    let release = min(max(1, count / 3), 8000)
    let level = gain * Float(0.16 + 0.63 * Double(velocity) / 127)
    for i in 0..<count {
      let frame = Double(i) * step
      let index = Int(frame)
      let value = wave[index] + (wave[index + 1] - wave[index]) * Float(frame - Double(index))
      out[start + i] += value * level * min(1, Float(count - 1 - i) / Float(release))
    }
  }
  static func example(_ keys: [Int], together: Bool = false) -> [Float] {
    let stride = together ? 0 : 24000
    var output = [Float](repeating: 0, count: stride * max(0, keys.count - 1) + 59000)
    for (i, key) in keys.enumerated() {
      add(
        key, to: &output, at: i * stride, length: together || i == keys.count - 1 ? 59000 : 27800,
        gain: together ? 1 / sqrt(Float(keys.count)) : 1)
    }
    return output
  }
  static func render(_ p: Phrase, into output: inout [Float]) {
    guard p.options.guide else { return }
    let hits = p.passage.hits.filter { $0.pitched && (p.start..<p.end).contains($0.tick) }
    for (i, h) in hits.enumerated() {
      let following = i + 1 < hits.count ? hits[i + 1].tick : p.end
      let length = p.frame(h.tick + (h.duration ?? following - h.tick)) - p.frame(h.tick)
      let pitches = h.strings.map(\.midi)
      for key in pitches {
        add(
          key, to: &output, at: p.frame(h.tick), length: length + 900,
          velocity: h.tick % p.passage.riff.ticksPerBar == 0 ? 87 : 72,
          gain: 1 / sqrt(Float(pitches.count)))
      }
    }
    for i in output.indices { output[i] = tanhf(output[i]) }
  }
}

@MainActor
final class PianoVoices {
  private let engine = AVAudioEngine()
  private let format = AVAudioFormat(standardFormatWithSampleRate: Phrase.rate, channels: 1)!
  private let voices = (0..<12).map { _ in AVAudioPlayerNode() }
  private var owners = [Int: Int]()
  private var fades = [Int: Task<Void, Never>]()
  private var cursor = 0

  init() {
    for node in voices {
      engine.attach(node)
      engine.connect(node, to: engine.mainMixerNode, format: format)
    }
  }
  func press(_ key: Int, velocity: Int) throws {
    if !engine.isRunning { try engine.start() }
    let index = owners[key] ?? cursor
    cursor = (index + 1) % voices.count
    fades[index]?.cancel()
    owners = owners.filter { $0.value != index }
    owners[key] = index
    let node = voices[index]
    node.stop()
    node.volume = 0.69
    var samples = [Float](repeating: 0, count: 176400)
    Upright.add(key, to: &samples, at: 0, length: samples.count, velocity: velocity)
    let buffer = AVAudioPCMBuffer(
      pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
    buffer.frameLength = buffer.frameCapacity
    samples.withUnsafeBufferPointer {
      buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count)
    }
    node.scheduleBuffer(buffer)
    node.play()
  }
  func release(_ key: Int) {
    guard let index = owners.removeValue(forKey: key) else { return }
    let node = voices[index]
    fades[index] = Task {
      for _ in 0..<14 {
        try? await Task.sleep(for: .milliseconds(12))
        guard !Task.isCancelled else { return }
        node.volume *= 0.75
      }
      node.stop()
    }
  }
  func stop() {
    for task in fades.values { task.cancel() }
    fades.removeAll()
    owners.removeAll()
    voices.forEach { $0.stop() }
    engine.stop()
  }
}
