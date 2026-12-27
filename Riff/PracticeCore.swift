import Foundation

enum PracticeRules {
  static let newXP = 10
  static let reviewXP = 5
  static let goals = [10, 20, 30]
  static let intervals = [1, 3, 7, 14, 30]
}
struct LessonRun: Codable, Equatable {
  let lesson: Int
  let size: Int
  var pending: [Int]
  var misses = Set<Int>()
  var variants: [Int: Int]?
  var helped: Set<Int>?  // Optional to decode unfinished v2.0 sessions.

  init(lesson: Int, ids: [Int]) {
    self.lesson = lesson
    pending = ids
    size = ids.count
  }
  var solved: Int { size - pending.count }
  func valid(in plan: StudyPlan) -> Bool {
    guard lesson == -1 || plan.lessons.indices.contains(lesson), (1...4).contains(size),
      !pending.isEmpty, pending.count <= size, Set(pending).count == pending.count
    else { return false }
    return (Array(misses) + pending).allSatisfy {
      plan.valid($0) && (lesson == -1 || $0 / 10 == lesson)
    }
  }
}

struct Recall: Codable {
  let stage: Int
  let next: Date
}
struct PracticeProgress: Codable {
  var completed = Set<Int>()
  var lastVariants: [Int: Int]?
  var selectedLevel: Int?
  var clean: Set<Int>?
  var level: Int {
    guard let i = selectedLevel, StudyPlan.levelNames.indices.contains(i) else { return 0 }
    return i
  }
  var levelPath: ArraySlice<Int> { plan.path[plan.range(level)] }
  var due = Set<Int>()
  var saved = [Int: LessonRun]()
  var daily = [String: Int]()
  var goal = 20
  var instrument: StudyInstrument?
  var memory: [Int: Recall]?
  var timing: [Int: TempoRecord]?
  var plan: StudyPlan { (instrument ?? .electric).plan }
  var xp: Int { daily.values.reduce(0, +) }
  var next: Int? {
    plan.path.dropFirst(plan.range(level).lowerBound).first { !completed.contains($0) }
  }
  // A retry or a resumed session keeps its target. A new session gets a different one.
  mutating func newRun(_ lesson: Int, ids: [Int]) -> LessonRun {
    var run = LessonRun(lesson: lesson, ids: ids)
    var selected = [Int: Int]()
    for id in ids {
      guard let count = plan.drill(id).alternatives?.count, count > 0 else { continue }
      let previous = lastVariants?[id]
      selected[id] = (0...count).filter { $0 != previous }.randomElement()
    }
    if !selected.isEmpty {
      run.variants = selected
      lastVariants = (lastVariants ?? [:]).merging(selected) { _, latest in latest }
    }
    return run
  }
  func unlocked(_ n: Int) -> Bool {
    guard plan.lessons.indices.contains(n) else { return false }
    if completed.contains(n) || saved[n] != nil { return true }
    return plan.prerequisite(n).map(completed.contains) ?? true
  }
  func key(_ date: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
  }
  func points(on date: Date) -> Int { daily[key(date), default: 0] }
  func streak(on now: Date) -> Int {
    let cal = Calendar.current
    var date = cal.startOfDay(for: now)
    if points(on: date) == 0 { date = cal.date(byAdding: .day, value: -1, to: date)! }
    var result = 0
    while points(on: date) > 0 {
      result += 1
      date = cal.date(byAdding: .day, value: -1, to: date)!
    }
    return result
  }
  func scheduled(on date: Date) -> [Int] {
    let records = memory ?? [:]
    return records.keys.filter { plan.valid($0) && records[$0]!.next <= date && !due.contains($0) }
      .sorted { (records[$0]!.next, $0) < (records[$1]!.next, $1) }
  }
  var retained: Int { memory?.values.filter { $0.stage >= 2 }.count ?? 0 }
  func review(on date: Date) -> [Int] {
    let urgent = due.filter(plan.valid).shuffled() + scheduled(on: date)
    let seen = Set(urgent)
    let known = completed.filter { plan.lessons.indices.contains($0) }.sorted()
      .flatMap { plan.ids($0) }.filter { !seen.contains($0) }.shuffled()
    return Array((urgent + known).prefix(4))
  }
  mutating func record(_ id: Int, independent: Bool, review: Bool, on date: Date) {
    guard independent else {
      due.insert(id)
      memory?[id] = nil
      return
    }
    due.remove(id)
    let old = memory?[id]
    // Repeating immediately or replaying with labels cannot certify delayed recall.
    if let old, !review || old.next > date { return }
    let stage = min((old?.stage ?? -1) + 1, PracticeRules.intervals.count - 1)
    let start = Calendar.current.startOfDay(for: date)
    let next = Calendar.current.date(
      byAdding: .day, value: PracticeRules.intervals[stage], to: start)!
    if memory == nil { memory = [:] }
    memory?[id] = Recall(stage: stage, next: next)
  }
  mutating func finish(_ run: LessonRun, on date: Date) -> Int {
    let first = run.lesson >= 0 && completed.insert(run.lesson).inserted
    if run.lesson >= 0 && run.misses.isEmpty && run.helped?.isEmpty != false {
      if clean == nil { clean = [] }
      clean?.insert(run.lesson)
    }
    let earned = first ? PracticeRules.newXP : PracticeRules.reviewXP
    daily[key(date), default: 0] += earned
    saved[run.lesson] = nil
    return earned
  }
}

struct PracticeResult {
  let run: LessonRun
  let earned: Int
}

struct TempoGoal: Codable {
  let index: Int
  let bpm: Int
  init(_ index: Int, _ bpm: Int) { self.index = index; self.bpm = bpm }
  static let levels = [
    [TempoGoal(0, 70)],
    [TempoGoal(4, 90), TempoGoal(5, 90)],
    [TempoGoal(6, 105), TempoGoal(8, 100)],
    [TempoGoal(9, 120), TempoGoal(10, 100), TempoGoal(11, 135)],
  ]
}
extension PracticeProgress {
  var remainingTempos: [TempoGoal] {
    TempoGoal.levels[level].filter { (timing?[$0.index]?.best ?? 0) < $0.bpm }
  }
  var nextTempo: TempoGoal { remainingTempos.first ?? TempoGoal.levels[level][0] }
  var cleanCount: Int { levelPath.filter { clean?.contains($0) == true }.count }
  var levelReady: Bool { cleanCount == levelPath.count && remainingTempos.isEmpty }
}

struct PulsePattern: Codable {
  let name: String
  let slots: [Int]
  let cue: String
  var divisions = 2
  var beats = 4
  var required = 85
  var gap = false
  var size: Int { beats * divisions }
  var targets: [Int] { slots + slots.map { $0 + size } }
  var labels: [String] {
    switch divisions {
    case 2: return ["", "et"]
    case 3: return ["", "tri", "let"]
    case 4: return ["", "e", "et", "a"]
    default: return ["", "2", "3", "4", "5"]
    }
  }

  static let all = [
    PulsePattern(name: "Noires", slots: [0, 2, 4, 6], cue: "Une attaque par clic."),
    PulsePattern(name: "Silence", slots: [0, 2, 6], cue: "Laisse passer le troisième temps."),
    PulsePattern(
      name: "Croches", slots: [0, 2, 3, 4, 6, 7], cue: "Ajoute le « et » après 2 et 4."),
    PulsePattern(
      name: "Contretemps", slots: [1, 3, 5, 7], cue: "Joue entre les clics, sur chaque « et »."),
    PulsePattern(name: "Triolets", slots: Array(0..<12), cue: "Trois attaques égales par clic.", divisions: 3, required: 90),
    PulsePattern(name: "Shuffle", slots: [0,2,3,5,6,8,9,11], cue: "Joue la première et la dernière subdivision de chaque triolet.", divisions: 3, required: 90),
    PulsePattern(name: "Doubles croches", slots: [0,1,2,3,4,6,7,8,10,12,13,14,15], cue: "Compte 1 e et a. Laisse les tirets silencieux.", divisions: 4, required: 90),
    PulsePattern(name: "Cinq temps · 3 + 2", slots: [0,2,4,6,7,9], cue: "Compte trois puis deux. Anticipe le retour sur le premier temps.", beats: 5, required: 90),
    PulsePattern(name: "Trois contre deux", slots: [0,2,4,6,8,10], cue: "Trois attaques égales sur deux clics. L’autre main peut marquer les clics.", divisions: 3, required: 90),
    PulsePattern(name: "Quatre contre trois", slots: [0,3,6,9], cue: "Quatre attaques égales sur trois clics. Le départ coïncide à chaque mesure.", divisions: 4, beats: 3, required: 95),
    PulsePattern(name: "Quintolets", slots: [0,1,2,3,4,5,7,9,10,11,12,13,14,15,17,19], cue: "Divise chaque temps en cinq. Un temps plein, puis trois attaques espacées.", divisions: 5, required: 95),
    PulsePattern(name: "Clic muet", slots: [0,3,6,8,11,14], cue: "Garde le tempo intérieur. Le clic disparaît à la deuxième mesure.", divisions: 4, required: 95, gap: true),
  ]
  static let firstBPM = 60
  static let tolerance = 0.145
}

// Compare actual attacks to the metronome, independent of screen refresh rate.
struct PulseScore {
  let pattern: PulsePattern
  let bpm: Int
  var errors = [Int: Double]()
  var extra = 0
  var beat: Double { 60 / Double(bpm) }
  var unit: Double { beat / Double(pattern.divisions) }
  var window: Double { min(pattern.required >= 95 ? 0.050 : pattern.required == 90 ? 0.085 : PulsePattern.tolerance, unit * 0.46) }
  var meanErrorMS: Int? {
    guard !errors.isEmpty else { return nil }
    return Int((errors.values.map(abs).reduce(0, +) * 1000 / Double(errors.count)).rounded())
  }
  var correct: Int { errors.values.filter { abs($0) <= window }.count }
  var percent: Int { 100 * correct / (pattern.targets.count + extra) }
  var offsetMS: Int? {
    guard !errors.isEmpty else { return nil }
    return Int((errors.values.reduce(0, +) * 1000 / Double(errors.count)).rounded())
  }
  // Zero = first downbeat after the count-in. One input can only claim one slot.
  mutating func strike(_ seconds: Double) {
    guard seconds >= -unit / 2, seconds < beat * Double(pattern.beats * 2),
      let slot = pattern.targets.min(by: {
        abs(Double($0) * unit - seconds) < abs(Double($1) * unit - seconds)
      })
    else { return }
    let delta = seconds - Double(slot) * unit
    if abs(delta) >= unit / 2 || errors[slot] != nil { extra += 1 } else { errors[slot] = delta }
  }
}
struct TempoRecord: Codable {
  var next = PulsePattern.firstBPM
  var best = 0
  var last = 0
  var consecutive = 0
  mutating func apply(_ score: PulseScore) {
    if next != score.bpm { consecutive = 0 }
    next = score.bpm
    last = score.percent
    consecutive = last >= score.pattern.required ? consecutive + 1 : 0
    if consecutive >= 2 {
      best = max(best, score.bpm)
      next = min(200, score.bpm + 5)
      consecutive = 0
    } else if last < 70 {
      next = max(40, score.bpm - 5)
    }
  }
}
