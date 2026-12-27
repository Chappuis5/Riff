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
  var due = Set<Int>()
  var saved = [Int: LessonRun]()
  var daily = [String: Int]()
  var goal = 20
  var instrument: StudyInstrument?
  var memory: [Int: Recall]?
  var timing: [Int: TempoRecord]?
  var plan: StudyPlan { (instrument ?? .electric).plan }
  var xp: Int { daily.values.reduce(0, +) }
  var next: Int? { plan.path.first { !completed.contains($0) } }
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

struct PulsePattern: Codable {
  let name: String
  let slots: [Int]  // One 4/4 bar on an eighth-note grid.
  let cue: String
  var targets: [Int] { slots + slots.map { $0 + 8 } }
  static let all = [
    PulsePattern(name: "Noires", slots: [0, 2, 4, 6], cue: "Une attaque par clic."),
    PulsePattern(name: "Silence", slots: [0, 2, 6], cue: "Laisse passer le troisième temps."),
    PulsePattern(
      name: "Croches", slots: [0, 2, 3, 4, 6, 7], cue: "Ajoute le « et » après 2 et 4."),
    PulsePattern(
      name: "Contretemps", slots: [1, 3, 5, 7], cue: "Joue entre les clics, sur chaque « et »."),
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
  var window: Double { min(PulsePattern.tolerance, beat * 0.23) }
  var correct: Int { errors.values.filter { abs($0) <= window }.count }
  var percent: Int { 100 * correct / (pattern.targets.count + extra) }
  var offsetMS: Int? {
    guard !errors.isEmpty else { return nil }
    return Int((errors.values.reduce(0, +) * 1000 / Double(errors.count)).rounded())
  }
  // Zero = first downbeat after the count-in. One input can only claim one slot.
  mutating func strike(_ seconds: Double) {
    guard seconds >= -beat / 4, seconds < beat * 8,
      let slot = pattern.targets.min(by: {
        abs(Double($0) * beat / 2 - seconds) < abs(Double($1) * beat / 2 - seconds)
      })
    else { return }
    let delta = seconds - Double(slot) * beat / 2
    if abs(delta) >= beat / 4 || errors[slot] != nil { extra += 1 } else { errors[slot] = delta }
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
    consecutive = last >= 85 ? consecutive + 1 : 0
    if consecutive >= 2 {
      best = max(best, score.bpm)
      next = min(120, score.bpm + 5)
      consecutive = 0
    } else if last < 70 {
      next = max(40, score.bpm - 5)
    }
  }
}
