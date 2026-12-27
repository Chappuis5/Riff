import Observation
import SwiftUI

enum Panel: String, Identifiable {
  case guide, editor, tuner
  var id: String { rawValue }
}

@Observable @MainActor
final class Session {
  enum Mode { case off, follow, tuner }
  var riff: RiffData
  private(set) var custom: [RiffData]
  var all: [RiffData] { RiffData.lessons + custom }
  var bar: Int?
  private(set) var sectionIndex: Int? = 0
  var section: SongSection? {
    guard riff.isSong, let sectionIndex else { return nil }
    return riff.sections[sectionIndex]
  }
  var passage: Passage { Passage(riff: riff, bar: bar, section: section?.bars) }
  var tempo: Double { riff.bpm(at: currentBar) }
  var currentBar: Int { min(riff.bars - 1, max(0, Int(tick) / riff.ticksPerBar)) }
  var visibleBars: Range<Int> {
    guard riff.isSong else { return 0..<riff.bars }
    let first = currentBar / 2 * 2
    return first..<min(first + 2, riff.bars)
  }
  var options = PlayOptions()
  private(set) var playing = false
  private(set) var demo = false
  private var beforeDemo: (bar: Int?, tick: Double)?
  var resting: Bool { playing && countBeat == nil && riff.isRest(at: tick) }
  private(set) var tick = 0.0
  var hit: Hit {
    let current = currentBar
    if riff.isSong, let first = riff.hits.first(where: { $0.bar == current }),
      tick < Double(first.tick)
    {
      return first
    }
    return passage.hit(at: tick) ?? passage.hits[0]
  }
  var next: Hit? {
    if resting { return passage.practiceHits.first { Double($0.tick) > tick } }
    return passage.nextChange(after: hit, loop: options.loop && !demo)
  }
  private(set) var pass = 1
  private(set) var countBeat: Int?
  var hidden = false
  var pianoFree = false
  var panel: Panel?
  var editing: RiffData?
  var error: String?
  var listened = false
  private(set) var mode: Mode = .off
  private(set) var reading = Reading.silence
  private(set) var validated = 0
  private(set) var followDone = false
  let guitar = LiveGuitar()
  let practice = Practice()
  var instrument: StudyInstrument { practice.instrument }
  private(set) var learning = false
  private let audio = Playback()
  private let listener = Listener()
  private var follower = NoteFollower()
  private var clock: Timer?
  private var lastTarget: Int?

  init() {
    let saved = Library.load()
    custom = saved
    let key = UserDefaults.standard.string(forKey: "selected")
    riff = (RiffData.lessons + saved).first { $0.id == key } ?? RiffData.lessons[0]
    options.speed = savedSpeed()
    options.piano = instrument == .piano
    options.acoustic = instrument == .acoustic
    guitar.acoustic = options.acoustic
  }

  func selectInstrument(_ new: StudyInstrument) {
    guard instrument != new else { return }
    stopAll()
    if new == .piano && guitar.enabled { guitar.toggle(for: riff) }
    practice.select(new)
    pianoFree = false
    options.acoustic = new == .acoustic
    options.piano = new == .piano
    guitar.acoustic = options.acoustic
    options.guide = true
    hidden = false
    if new != .piano { UserDefaults.standard.set(options.acoustic, forKey: "acoustic") }
  }

  func course(_ show: Bool) {
    stopAll()
    practice.leave()
    if show { practice.showNextChapter() }
    guitar.direct = false
    learning = show
  }

  func applyLesson(_ lesson: StudyLesson) {
    guard let song = lesson.song else { return }
    course(false)
    if guitar.enabled { guitar.toggle(for: riff) }
    choose(song)
    if song.isSong { selectSection(0) }
    if !song.isSong || options.piano { selectBar(lesson.bar) }
    options.guide = true
  }

  private func savedSpeed() -> Int {
    let saved = UserDefaults.standard.integer(forKey: "speed." + riff.id)
    return (30...100).contains(saved) ? saved : 60
  }

  private func saveSpeed() {
    UserDefaults.standard.set(options.speed, forKey: "speed." + riff.id)
  }

  func choose(_ newRiff: RiffData) {
    stopAll()
    pianoFree = false
    sectionIndex = newRiff.builtIn ? 0 : nil
    if newRiff.id != riff.id && (newRiff.isSong || riff.isSong) { options.guide = true }
    riff = newRiff
    guitar.configure(for: riff)
    options.speed = savedSpeed()
    UserDefaults.standard.set(riff.id, forKey: "selected")
    hidden = false
    selectBar(nil)
  }

  func openEditor(_ item: RiffData? = nil) {
    stopAll()
    editing = item
    panel = .editor
  }
  func save(_ item: RiffData) {
    guard item.valid else { return }
    if let i = custom.firstIndex(where: { $0.id == item.id }) {
      custom[i] = item
    } else {
      custom.append(item)
    }
    Library.save(custom)
    panel = nil
    choose(item)
  }
  func delete(_ item: RiffData) {
    if item.id == riff.id { choose(RiffData.lessons[0]) }
    custom.removeAll { $0.id == item.id }
    Library.save(custom)
  }

  private func resetPosition(to first: Int) {
    tick = Double(first)
    guard mode == .follow else { return }
    guard let target = passage.practiceHits.first(where: { $0.tick >= first }) else {
      stopMic()
      return
    }
    tick = Double(target.tick)
  }

  func selectBar(_ selected: Int?) {
    let resume = playing && !demo
    pause()
    bar = selected
    resetTracking()
    resetPosition(to: passage.range.lowerBound)
    pass = 1
    if resume { start() }
  }

  func selectSection(_ index: Int?) {
    guard riff.isSong else { return }
    sectionIndex = index
    selectBar(nil)
  }

  func movePage(_ delta: Int) {
    let first = visibleBars.lowerBound + 2 * delta
    guard riff.isSong, (0..<riff.bars).contains(first) else { return }
    let resume = playing && !demo
    pause()
    if let section, !section.bars.contains(first) { sectionIndex = nil }
    bar = nil
    resetPosition(to: first * riff.ticksPerBar)
    resetTracking()
    pass = 1
    if resume { start(ignoreCount: true) }
  }

  func pause() {
    clock?.invalidate()
    clock = nil
    if let prior = beforeDemo {
      demo = false
      beforeDemo = nil
      bar = prior.bar
      tick = prior.tick
    } else if playing && riff.isSong && riff.isRest(at: tick) {
      tick = floor(tick)
    } else if playing && passage.hit(at: tick) != nil {
      tick = Double(hit.tick)
    }
    audio.stop()
    playing = false
    countBeat = nil
  }

  func stopAll() {
    guitar.mute()
    pause()
    audio.close()
    stopMic()
  }

  func toggle() {
    if mode != .off { stopMic() } else if playing { pause() } else { start() }
  }

  func restart() {
    let resume = playing && !demo
    pause()
    resetTracking()
    resetPosition(to: passage.range.lowerBound)
    pass = 1
    if resume { start() }
  }

  func toggleDemo() {
    if demo {
      pause()
      return
    }
    stopAll()
    resetTracking()
    beforeDemo = (bar, tick)
    demo = true
    if !riff.isSong { bar = nil }
    tick = Double(passage.range.lowerBound)
    start(ignoreCount: true)
  }

  private func start(ignoreCount: Bool = false) {
    stopMic()
    let offset = Int(tick)
    do {
      let playback =
        demo
        ? PlayOptions(speed: 100, loop: false, acoustic: options.acoustic, piano: options.piano)
        : options
      try audio.start(
        passage, at: offset, options: playback, countIn: options.countIn && !ignoreCount)
      playing = true
      pass = 1
      countBeat = options.countIn && !ignoreCount ? 1 : nil
      let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
        MainActor.assumeIsolated { self?.advance() }
      }
      RunLoop.main.add(timer, forMode: .common)
      clock = timer
    } catch {
      pause()
      self.error = error.localizedDescription
    }
  }

  private func advance() {
    guard let status = audio.status() else {
      let restore = demo
      pause()
      if !restore { tick = Double(passage.range.lowerBound) }
      return
    }
    tick = status.tick
    countBeat = status.countBeat
    pass = status.pass
    if !demo && options.speed != status.speed {
      options.speed = status.speed
      saveSpeed()
    }
  }

  func update(_ change: (inout PlayOptions) -> Void) {
    var next = options
    change(&next)
    next.speed = min(100, max(30, next.speed))
    guard next != options else { return }
    let resume = playing && !demo
    if playing { pause() }
    options = next
    saveSpeed()
    if resume { start(ignoreCount: true) }
  }

  func seek(_ target: Hit) {
    let resume = playing && !demo
    pause()
    if let bar, target.bar != bar { self.bar = target.bar }
    resetPosition(to: target.tick)
    resetTracking()
    if resume {
      start(ignoreCount: true)
    } else if mode == .off {
      let from = target.slide ? passage.hits.last { $0.tick < target.tick }?.tone : nil
      if options.piano {
        if target.pitched {
          do { try audio.pianoExample(target.strings.map(\.midi), together: true) } catch {
            self.error = error.localizedDescription
          }
        }
      } else if options.acoustic {
        do { try audio.previewAcoustic(target, from: from) } catch {
          self.error = error.localizedDescription
        }
      } else if riff.builtIn {
        do { try audio.previewLead(target, from: from, song: riff, options: options) } catch {
          self.error = error.localizedDescription
        }
      } else {
        preview(target.tone, from: from)
      }
    }
  }

  func previewPiano(_ keys: [Int]) {
    do { try audio.pianoExample(keys, together: true) } catch {
      self.error = error.localizedDescription
    }
  }

  func pianoStep(_ midi: Int) -> Bool {
    guard !playing, options.piano, mode == .off, let expected = pianoTarget,
      expected.tone.midi == midi
    else { return false }
    if followDone {
      validated = 0
      followDone = false
    }
    validated += 1
    if let following = passage.practiceHits.first(where: { $0.tick > expected.tick }) {
      tick = Double(following.tick)
    } else {
      followDone = true
      tick = Double(passage.range.lowerBound)
    }
    return true
  }
  var pianoTarget: Hit? {
    passage.practiceHits.first { $0.tick >= Int(tick) }
  }
  func step(_ delta: Int) {
    let notes = mode == .follow || options.piano ? passage.practiceHits : passage.hits
    guard !notes.isEmpty else { return }
    let index = notes.firstIndex(of: hit) ?? 0
    seek(notes[(index + delta + notes.count) % notes.count])
  }

  func preview(_ tone: Tone, from: Tone? = nil) {
    guard mode == .off else { return }
    pause()
    do {
      if options.acoustic {
        try audio.previewAcoustic(Hit(tick: 0, tone: tone), from: from)
      } else if riff.builtIn && panel == nil {
        try audio.previewFret(tone)
      } else {
        try audio.preview(tone, from: from, fuzz: options.fuzz && !riff.builtIn && panel != .tuner)
      }
    } catch {
      self.error = error.localizedDescription
    }
  }

  private func resetTracking() {
    follower = NoteFollower()
    validated = 0
    followDone = false
    lastTarget = nil
  }

  func activate(_ requested: Mode) {
    stopAll()
    guard requested != .follow || !passage.practiceHits.isEmpty else { return }
    if guitar.enabled { guitar.toggle(for: riff) }
    mode = requested
    resetTracking()
    if requested == .follow {
      resetPosition(to: passage.range.lowerBound)
      pass = 1
    }
    Task {
      guard self.mode == requested else { return }
      do {
        try await listener.begin { [weak self] in self?.listen($0) }
        if self.mode != .off { self.listened = true }
      } catch {
        stopMic()
        if panel == .tuner { panel = nil }
        self.error = error.localizedDescription
      }
    }
  }
  func stopMic() {
    if mode != .off { listener.stop() }
    mode = .off
    reading = .silence
    listened = false
  }

  private func listen(_ r: Reading) {
    reading = r
    guard mode == .follow, !followDone else { return }
    let h = hit
    guard follower.accepts(r, target: h.tone.midi, now: ProcessInfo.processInfo.systemUptime) else {
      return
    }
    validated += 1
    lastTarget = h.tone.midi
    if let next = passage.practiceHits.first(where: { $0.tick > h.tick }) {
      tick = Double(next.tick)
    } else if options.loop {
      pass += 1
      resetPosition(to: passage.range.lowerBound)
    } else {
      stopMic()
      followDone = true
    }
  }

  var instruction: String {
    if mode == .follow {
      if hidden { return "Joue de mémoire. Le curseur avance à chaque note reconnue." }
      if !listened { return "En attente du micro…" }
      if riff.hasChords && (hit.technique == .power || hit.technique == .openC) {
        return
          "Joue seulement la fondamentale de \(hit.chord) sur la corde de \(riff.tuning.names[hit.tone.string].lowercased()), \(hit.tone.position.lowercased())."
      }
      if reading.frequency == 0 {
        return
          "Joue un \(hit.tone.name.lowercased()) sur la corde de \(riff.tuning.names[hit.tone.string].lowercased())."
      }
      if lastTarget == hit.tone.midi && reading.midi == hit.tone.midi {
        return "Rejoue la même note. Étouffe la corde entre les deux attaques si besoin."
      }
      let heard = Guitar.name(reading.midi)
      if reading.midi == hit.tone.midi {
        return "Note entendue · \(heard)   \(reading.cents > 0 ? "+" : "")\(reading.cents) cents"
      }
      return
        "J’entends \(heard). Joue plus \(reading.midi > hit.tone.midi ? "grave" : "aigu") pour atteindre \(hit.tone.name)."
    }
    if followDone {
      return
        "Passage terminé ! Tu as validé \(validated) notes. Essaie maintenant avec le métronome."
    }
    if hidden { return "Joue de mémoire. Les repères rythmiques restent visibles." }
    return riff.advice(for: hit, in: bar)
  }
}
