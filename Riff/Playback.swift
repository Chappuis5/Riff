import AVFoundation
import Foundation

struct PlayOptions: Equatable {
  var speed = 60
  var metronome = false
  var loop = true
  var countIn = false
  var ramp = false
  var guide = true
  var fuzz = false
  var echo = true
  var acoustic = false
  var piano = false

  func bpm(_ riff: RiffData, at bar: Int = 0) -> Double { riff.bpm(at: bar) * Double(speed) / 100 }
  func following(_ pass: Int) -> PlayOptions {
    var next = self
    if ramp && pass % 3 == 0 { next.speed = min(100, speed + 5) }
    return next
  }
}

struct Phrase {
  let passage: Passage
  let options: PlayOptions
  let start: Int
  // Bound a long score to two bars per buffer. A loop only advances at the end of the selection.
  var end: Int {
    guard passage.riff.isSong else { return passage.range.upperBound }
    let page = 2 * passage.riff.ticksPerBar
    return min(passage.range.upperBound, (start / page + 1) * page)
  }
  func next(after pass: Int) -> Phrase? {
    if end < passage.range.upperBound {
      return Phrase(passage: passage, options: options, start: end, count: 0)
    }
    guard options.loop else { return nil }
    return Phrase(
      passage: passage, options: options.following(pass), start: passage.range.lowerBound, count: 0)
  }
  let count: Int
  static let rate = 44100.0
  var samplesPerTick: Double {
    Self.rate * 60 / Double(passage.riff.ticksPerBeat)
      / options.bpm(passage.riff, at: start / passage.riff.ticksPerBar)
  }
  var length: Int { frame(end) }
  func frame(_ tick: Int) -> Int { Int((samplesPerTick * Double(tick - start + count)).rounded()) }
  func position(_ frame: Int) -> Double { Double(frame) / samplesPerTick + Double(start - count) }

  func render() -> [Float] {
    var tail = [Float]()
    return render(pan: 0, tail: &tail)
  }

  func render(pan: Float, tail: inout [Float]) -> [Float] {
    var audio = [Float](repeating: 0, count: length)
    if count > 0 {
      for i in stride(from: start - count, to: start, by: passage.riff.ticksPerBeat) {
        Pluck.click(&audio, start: frame(i), accent: i == start - count)
      }
    }
    if options.metronome {
      for i in start..<end where i % passage.riff.ticksPerBeat == 0 {
        Pluck.click(&audio, start: frame(i), accent: i % passage.riff.ticksPerBar == 0)
      }
    }
    if options.piano {
      Upright.render(self, into: &audio)
      return audio
    }
    Electric.render(self, into: &audio, pan: pan, tail: &tail)
      for i in audio.indices {
        let v = audio[i]
        audio[i] = v / (1 + 0.48 * abs(v))
      }

    return audio
  }
}

enum Pluck {
  // Smooth, periodic tables for the pick attack and the darker resonating string.
  private static let table: [(Float, Float)] = (0..<4096).map { j in
    let theta = Double(j) * 2 * .pi / 4096
    let body = sin(theta) + 0.39 * sin(2 * theta + 0.12) + 0.2 * sin(3 * theta + 0.44)
    var edge = 0.0
    for harmonic in 3...12 {
      let n = Double(harmonic)
      edge += (sin(n * 0.66) / n) * sin(n * theta + n * 0.15)
    }
    return (Float(body), Float(edge))
  }

  struct State {
    var phase = 0.0
    var sub = 0.0
    var color = 0.0
    var cabinet: Float = 0
  }

  // Glide into the beat, keeping the vibrating string's phase through the slide.
  @discardableResult
  static func add(
    _ samples: inout [Float], _ tone: Tone, from: Tone? = nil, start: Int, length: Int,
    fuzz: Bool = false, to: Tone? = nil, state: State? = nil, accented: Bool = true
  ) -> State {
    let step = Guitar.hz(tone.midi) * 4096 / Phrase.rate
    let initial = Guitar.hz((from ?? tone).midi) * 4096 / Phrase.rate
    let destination = Guitar.hz((to ?? tone).midi) * 4096 / Phrase.rate
    let glide = min(5200, length / 2)
    var v = state ?? State()
    let legato = state != nil
    var energy: Float = legato ? 0.76 : (accented ? 1 : 0.88)
    var brightness: Float = legato ? 0.48 : 1.15
    var noise: Float = legato ? 0.01 : 0.22
    var random: UInt32 = UInt32(start + 77)
    var pickBend = legato ? 0.0 : 0.014
    let wave = table
    for i in 0..<length {
      let atEnd = i >= length - glide
      let amount = min(1.0, Double(atEnd ? i - length + glide : i) / Double(glide))
      let curve = amount * amount * (3 - 2 * amount)
      let base = atEnd ? step + (destination - step) * curve : initial + (step - initial) * curve
      let frequency = base * (1 + pickBend)
      pickBend *= 0.997
      v.phase += frequency
      v.sub += frequency * 0.5004
      v.color += frequency * 2.013
      if v.phase >= 4096 { v.phase -= 4096 }
      if v.sub >= 4096 { v.sub -= 4096 }
      if v.color >= 4096 { v.color -= 4096 }
      let w = wave[Int(v.phase)]
      random = 1_664_525 &* random &+ 1_013_904_223
      let pick = (Float(random) / Float(UInt32.max) - 0.5) * noise
      let voice = w.0 + brightness * w.1 + wave[Int(v.color)].0 * (fuzz ? 0.29 : 0.10)
      let raw = (voice + wave[Int(v.sub)].0 * (fuzz ? 0.42 : 0.04) + pick)
      let clipped = min(1, max(-1, raw * (fuzz ? 1.85 : 0.58)))
      let amp = clipped * (1.5 - 0.5 * clipped * clipped)
      v.cabinet += 0.34 * (amp - v.cabinet)
      let attack = legato ? 1 : min(1, Float(i) / 70)
      let release = to == nil ? min(1, Float(length - 1 - i) / 520) : 1
      samples[start + i] += 0.41 * v.cabinet * energy * attack * release
      energy *= fuzz ? 0.999965 : 0.999951
      brightness *= 0.99979
      noise *= 0.996
    }
    return v
  }

  static func click(_ samples: inout [Float], start: Int, accent: Bool) {
    let angle = 2 * Double.pi * (accent ? 1520 : 1040) / Phrase.rate
    var amp: Float = accent ? 0.24 : 0.16
    for j in 0..<min(1700, samples.count - start) {
      samples[start + j] += Float(sin(Double(j) * angle)) * amp * min(1, Float(j) / 30)
      amp *= 0.9968
    }
  }
}

struct Playhead {
  let tick: Double
  let pass: Int
  let speed: Int
  var countBeat: Int?  // 1 through 4 during the count-in
}

@MainActor
final class Playback {
  private let engine = AVAudioEngine()
  private let node = AVAudioPlayerNode()
  private let format = AVAudioFormat(standardFormatWithSampleRate: Phrase.rate, channels: 1)!
  private var phrase: Phrase?
  private var queued: Phrase?
  private var base = 0
  private var pass = 1
  private var lastBuffer: AVAudioPCMBuffer?
  private var guitarTail = [Float]()
  private var releaseTask: Task<Void, Never>?

  init() {
    engine.attach(node)
    engine.connect(node, to: engine.mainMixerNode, format: format)
  }

  private func ready() throws {
    releaseTask?.cancel()
    if !engine.isRunning { try engine.start() }
  }

  private func buffer(_ samples: [Float]) -> AVAudioPCMBuffer {
    let count = AVAudioFrameCount(samples.count)
    let block = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
    block.frameLength = count
    samples.withUnsafeBufferPointer {
      block.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count)
    }
    return block
  }

  func preview(_ tone: Tone, from: Tone? = nil, fuzz: Bool = false) throws {
    stop()
    try ready()
    var samples = [Float](repeating: 0, count: 26000)
    Pluck.add(&samples, tone, from: from, start: 0, length: samples.count, fuzz: fuzz)
    node.scheduleBuffer(buffer(samples))
    node.play()
    releaseAfterIdle()
  }

  private func releaseAfterIdle(after delay: Double = 1.55) {
    releaseTask?.cancel()
    releaseTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard !Task.isCancelled else { return }
      self?.engine.pause()
    }
  }

  func previewLead(_ hit: Hit, from: Tone?, song: RiffData, options: PlayOptions) throws {
    stop()
    try ready()
    node.scheduleBuffer(buffer(Electric.preview(hit, from: from, song: song, options: options)))
    node.play()
    releaseAfterIdle()
  }

  func pianoExample(_ keys: [Int], together: Bool = false) throws {
    try playSamples(Upright.example(keys, together: together))
  }
  func playSamples(_ samples: [Float]) throws {
    stop()
    try ready()
    node.scheduleBuffer(buffer(samples))
    node.play()
    releaseAfterIdle(after: Double(samples.count) / Phrase.rate + 0.6)
  }
  var elapsed: Double? {
    guard node.isPlaying, engine.isRunning, let t = node.lastRenderTime,
      let time = node.playerTime(forNodeTime: t)
    else { return nil }
    return Double(time.sampleTime) / Phrase.rate - node.outputPresentationLatency
  }
  func example(_ tones: [Tone], acoustic: Bool) throws {
    guard !tones.isEmpty else { return }
    stop()
    try ready()
    let stride = tones.count == 1 ? 30000 : 23152
    var output = [Float](repeating: 0, count: stride * tones.count + 2600)
    for (index, tone) in tones.enumerated() {
      let sound = acoustic ? Acoustic.preview(Hit(tick: 0, tone: tone)) : Electric.fret(tone)
      let n = min(stride + 2000, sound.count)
      for i in 0..<n {
        output[index * stride + i] += sound[i] * min(1, Float(n - 1 - i) / 2400)
      }
    }
    node.scheduleBuffer(buffer(output))
    node.play()
    releaseAfterIdle(after: Double(output.count) / Phrase.rate + 0.3)
  }

  func previewAcoustic(_ h: Hit, from: Tone? = nil) throws {
    stop()
    try ready()
    node.scheduleBuffer(buffer(Acoustic.preview(h, from: from)))
    node.play()
    releaseAfterIdle()
  }

  func previewFret(_ tone: Tone) throws {
    stop()
    try ready()
    node.scheduleBuffer(buffer(Electric.fret(tone)))
    node.play()
    releaseAfterIdle()
  }

  func stop() {
    node.stop()
    phrase = nil
    queued = nil
    lastBuffer = nil
    guitarTail = []
    if engine.isRunning { releaseAfterIdle() }
  }

  func close() {
    stop()
    releaseTask?.cancel()
    engine.stop()
  }

  func start(_ passage: Passage, at tick: Int, options: PlayOptions, countIn: Bool) throws {
    stop()
    try ready()
    let first = Phrase(
      passage: passage, options: options, start: tick, count: countIn ? passage.riff.ticksPerBar : 0
    )
    base = 0
    pass = 1
    phrase = first
    lastBuffer = buffer(first.render(pan: 0, tail: &guitarTail))
    node.scheduleBuffer(lastBuffer!)
    queueFollowing(first)
    node.play()
  }

  // Queue audio ahead on the sample clock. Reuse an identical phrase without re-synthesizing it.
  private func queueFollowing(_ current: Phrase) {
    guard let next = current.next(after: pass) else { return }
    if current.start != next.start || current.count != 0 || current.options != next.options {
      lastBuffer = buffer(next.render(pan: 0, tail: &guitarTail))
    }
    node.scheduleBuffer(lastBuffer!)
    queued = next
  }

  func status() -> Playhead? {
    guard var current = phrase, node.isPlaying, engine.isRunning else { return nil }
    guard let time = node.lastRenderTime, let playerTime = node.playerTime(forNodeTime: time) else {
      return Playhead(tick: Double(current.start), pass: pass, speed: current.options.speed)
    }
    let sample = max(
      0, Int(playerTime.sampleTime) - Int(node.outputPresentationLatency * Phrase.rate))
    if sample >= base + current.length {
      guard let next = queued else { return nil }
      if current.end == current.passage.range.upperBound { pass += 1 }
      base += current.length
      current = next
      phrase = next
      queued = nil
      queueFollowing(next)
    }
    let pos = current.position(sample - base)
    let beat =
      pos < Double(current.start)
      ? 5 + Int(floor((pos - Double(current.start)) / Double(current.passage.riff.ticksPerBeat)))
      : nil
    return Playhead(
      tick: max(Double(current.start), pos), pass: pass,
      speed: current.options.speed, countBeat: beat)
  }
}
