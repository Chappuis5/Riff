import Foundation
import Observation

@Observable @MainActor
final class Practice {
  static let storeKey = "practice.progress.v1"
  private let defaults: UserDefaults
  private(set) var progress: PracticeProgress
  private(set) var run: LessonRun?
  private(set) var result: PracticeResult?
  private(set) var feedback: Bool?
  private(set) var selected: String?
  private(set) var choices = [String]()
  private(set) var position = 0
  private(set) var played: Tone?
  private(set) var heard = false
  private(set) var microphone = false
  private(set) var reading = Reading.silence
  private var follower = NoteFollower()
  private let listener = Listener()
  private let player = Playback()
  var problem: String?
  var chapter = 0
  var hint = false
  private(set) var revealed = false
  private(set) var playedKey: Int?
  private(set) var chord = Set<Int>()
  private var wrongFrames = 0
  private var lastAcceptedAttack: Int?
  var tempoOpen = false
  var instrument: StudyInstrument { progress.instrument ?? .electric }
  var plan: StudyPlan { instrument.plan }
  var current: Drill? {
    guard let run, let id = run.pending.first else { return nil }
    return plan.drill(id).variant(run.variants?[id])
  }
  var memoryTrial: Bool {
    guard let run, current?.play == true else { return false }
    if run.lesson == -1 { return true }
    guard let i = plan.path.firstIndex(of: run.lesson), plan.level(at: i) > 0 else { return false }
    return run.pending.first == plan.ids(run.lesson).last
  }
  var covered: Bool { memoryTrial && !revealed && feedback == nil }
  var target: Tone? {
    guard let q = current, q.play, q.notes.indices.contains(position) else { return nil }
    return q.notes[position]
  }
  var targetPitch: Int? {
    guard let q = current, q.play else { return nil }
    if q.together == true { return q.pitches.first { !chord.contains($0) } }
    return q.pitches.indices.contains(position) ? q.pitches[position] : nil
  }
  var title: String {
    let index = run?.lesson ?? result?.run.lesson ?? -1
    return index < 0 ? "Révision" : plan.lessons[index].title
  }
  private static func key(_ instrument: StudyInstrument) -> String {
    "practice.progress.v2." + instrument.rawValue
  }
  private static func read(_ db: UserDefaults, _ instrument: StudyInstrument) -> PracticeProgress {
    let data = db.data(forKey: key(instrument))
    var state =
      data.flatMap { try? JSONDecoder().decode(PracticeProgress.self, from: $0) }
      ?? PracticeProgress()
    state.instrument = instrument
    let plan = instrument.plan
    state.saved = state.saved.filter { $0.key == $0.value.lesson && $0.value.valid(in: plan) }
    return state
  }
  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    let previous: StudyInstrument = defaults.bool(forKey: "acoustic") ? .acoustic : .electric
    if let legacy = defaults.data(forKey: Self.storeKey),
      !defaults.bool(forKey: "practice.migrated.v2"),
      defaults.data(forKey: Self.key(previous)) == nil
    {
      defaults.set(legacy, forKey: Self.key(previous))
      defaults.set(true, forKey: "practice.migrated.v2")
    }
    let selected = defaults.string(forKey: "instrument").flatMap(StudyInstrument.init) ?? previous
    progress = Self.read(defaults, selected)
    showNextChapter()
  }
  func select(_ new: StudyInstrument) {
    guard new != instrument else { return }
    leave()
    progress = Self.read(defaults, new)
    defaults.set(new.rawValue, forKey: "instrument")
    showNextChapter()
  }
  func showNextChapter() {
    let range = plan.range(progress.level)
    chapter = (range.first { !progress.completed.contains(plan.path[$0]) } ?? (range.upperBound - 1)) / 4
  }
  func selectLevel(_ level: Int) {
    guard StudyPlan.levelNames.indices.contains(level) else { return }
    leave()
    progress.selectedLevel = level
    showNextChapter()
    persist()
  }
  private func persist() {
    if let data = try? JSONEncoder().encode(progress) {
      defaults.set(data, forKey: Self.key(instrument))
    }
  }
  func logTiming(_ score: PulseScore, index: Int) {
    var record = progress.timing?[index] ?? TempoRecord()
    record.apply(score)
    if progress.timing == nil { progress.timing = [:] }
    progress.timing?[index] = record
    persist()
  }
  func help() {
    hint.toggle()
    if hint { reveal() }
  }
  func reveal() {
    revealed = true
    guard let id = run?.pending.first else { return }
    if run?.helped == nil { run?.helped = [] }
    run?.helped?.insert(id)
    if let run { progress.saved[run.lesson] = run }
    persist()
  }
  func goal(_ amount: Int) {
    progress.goal = amount
    persist()
  }

  func begin(_ lesson: Int, on date: Date = .now) {
    guard lesson == -1 || progress.unlocked(lesson) else { return }
    let ids = lesson == -1 ? progress.review(on: date) : plan.ids(lesson)
    let next = progress.saved[lesson] ?? progress.newRun(lesson, ids: ids)
    guard next.valid(in: plan) else { return }
    stopSound()
    result = nil
    run = next
    if let i = plan.path.firstIndex(of: lesson) {
      chapter = i / 4
      progress.selectedLevel = plan.level(at: i)
    }
    progress.saved[lesson] = next
    persist()
    tempoOpen = false
    prepare()
  }
  private func prepare() {
    feedback = nil
    played = nil
    revealed = false
    playedKey = nil
    chord.removeAll()
    wrongFrames = 0
    position = 0
    selected = nil
    choices = current?.answers.shuffled() ?? []
    heard = false
    hint = false
    problem = nil
  }
  func leave() {
    tempoOpen = false
    stopSound()
    result = nil
    run = nil
    prepare()
  }
  func answer(_ text: String) {
    guard feedback == nil, let q = current, !q.play, !q.byEar || heard, choices.contains(text)
    else { return }
    selected = text
    mark(text == q.answers.first)
  }
  func pick(_ tone: Tone, acoustic: Bool) {
    guard feedback == nil, let target else { return }
    stopListening()
    do { try player.example([tone], acoustic: acoustic) } catch {
      problem = error.localizedDescription
    }
    played = tone
    // A listener cannot infer the string from the pitch alone when the fingering is hidden.
    if tone == target || (covered && tone.midi == target.midi) {
      advanceNote()
    } else {
      mark(false)
    }
  }
  func piano(_ midi: Int) {
    guard instrument == .piano, feedback == nil, let targetPitch, let q = current else { return }
    stopListening()
    playedKey = midi
    if q.together == true {
      guard q.pitches.contains(midi) else {
        mark(false)
        return
      }
      if chord.insert(midi).inserted { advanceNote() }
    } else if midi == targetPitch {
      advanceNote()
    } else {
      mark(false)
    }
  }
  private func advanceNote() {
    wrongFrames = 0
    position += 1
    if position == current?.pitches.count { mark(true) }
  }
  private func mark(_ correct: Bool) {
    stopListening()
    feedback = correct
    if !correct, let id = run?.pending.first {
      run?.misses.insert(id)
      progress.record(id, independent: false, review: false, on: .now)
      if let run { progress.saved[run.lesson] = run }
      persist()
    }
  }
  func advance(on date: Date = .now) {
    guard let correct = feedback, var active = run, !active.pending.isEmpty else { return }
    stopSound()
    let id = active.pending.removeFirst()
    if !correct {
      active.pending.append(id)
    } else {
      let independent = !active.misses.contains(id) && active.helped?.contains(id) != true
      progress.record(id, independent: independent, review: active.lesson == -1, on: date)
    }
    if active.pending.isEmpty {
      let earned = progress.finish(active, on: date)
      result = PracticeResult(run: active, earned: earned)
      run = nil
    } else {
      run = active
      progress.saved[active.lesson] = active
    }
    persist()
    prepare()
  }
  func example(acoustic: Bool) {
    guard let q = current, !q.pitches.isEmpty else { return }
    stopListening()
    do {
      if let keys = q.keys {
        try player.pianoExample(keys, together: q.together == true)
      } else {
        try player.example(q.notes, acoustic: acoustic)
      }
      heard = true
      problem = nil
    } catch { problem = error.localizedDescription }
  }

  func stopListening() {
    if microphone { listener.stop() }
    microphone = false
    reading = .silence
    follower = NoteFollower()
    lastAcceptedAttack = nil
    wrongFrames = 0
  }
  func stopSound() {
    stopListening()
    player.close()
  }
  func toggleMic() {
    if microphone {
      stopListening()
      return
    }
    guard targetPitch != nil, feedback == nil else { return }
    player.close()
    problem = nil
    microphone = true
    Task { [weak self] in
      guard let self, self.microphone else { return }
      do {
        try await self.listener.begin { [weak self] value in
          self?.receive(value, now: ProcessInfo.processInfo.systemUptime)
        }
      } catch {
        self.stopListening()
        self.problem = error.localizedDescription
      }
    }
  }
  func receive(_ value: Reading, now: TimeInterval) {
    guard let pitch = targetPitch, feedback == nil else { return }
    if value.midi != reading.midi || value.onset != reading.onset { wrongFrames = 0 }
    reading = value
    let sustaining = value.onset == lastAcceptedAttack && value.midi == playedKey
    let chordMode = current?.together == true
    let inChord = chordMode && current?.pitches.contains(value.midi) == true
    if !sustaining && value.frequency != 0 && value.midi != pitch && !inChord
      && abs(value.cents) <= 42
    {
      wrongFrames += 1
      if wrongFrames == 5, let id = run?.pending.first {
        run?.misses.insert(id)
        progress.record(id, independent: false, review: false, on: .now)
        if let run { progress.saved[run.lesson] = run }
        persist()
      }
    } else {
      wrongFrames = 0
    }
    if follower.accepts(value, target: inChord ? value.midi : pitch, now: now) {
      if chordMode && !chord.insert(value.midi).inserted { return }
      lastAcceptedAttack = value.onset
      playedKey = value.midi
      played = target
      advanceNote()
    }
  }
}
