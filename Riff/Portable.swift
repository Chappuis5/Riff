import Foundation

// Stable interchange format for personal eighth-note riffs. A fresh local ID
// keeps importing a file from ever replacing the user's existing arrangement.
struct RiffFile: Codable {
  static let version = "riff.v1"
  let format: String
  let title: String
  let artist: String
  let tempo: Int
  let bars: Int
  let hits: [Hit]

  init(_ riff: RiffData) {
    format = Self.version
    title = riff.title
    artist = riff.artist
    tempo = riff.tempo
    bars = riff.bars
    hits = riff.hits
  }
  func encode() throws -> Data {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    return try enc.encode(self)
  }
  static func read(_ data: Data) throws -> RiffData {
    guard data.count <= 512_000 else { throw Issue.invalid }
    let file = try JSONDecoder().decode(Self.self, from: data)
    guard file.format == version, (1...3).contains(file.bars), file.hits.count <= 24,
      file.hits.allSatisfy({ h in
        h.technique == nil && h.duration == nil && h.tone.tuning == nil
          && (h.subdivisions ?? 2) == 2
          && (0...23).contains(h.tick)
      })
    else { throw Issue.invalid }
    let riff = RiffData(
      title: file.title.trimmingCharacters(in: .whitespacesAndNewlines),
      artist: file.artist, tempo: file.tempo, bars: file.bars, hits: file.hits)
    guard riff.valid else { throw Issue.invalid }
    return riff
  }
  enum Issue: Error { case invalid }
}

// Also compiled by the Foundation-only web exporter, without the macOS UI or audio engine.
struct PortableCatalog: Encodable {
  let schema = "riff.catalog.v2"
  let scale = Guitar.scale
  let strings = Guitar.names
  let labels = Guitar.labels
  let tuning = Guitar.openNotes
  let newXP = PracticeRules.newXP
  let reviewXP = PracticeRules.reviewXP
  let goals = PracticeRules.goals
  let levels = StudyPlan.levelNames
  let tempoGoals = TempoGoal.levels
  let levelStarts = StudyPlan.levelStarts
  let intervals = PracticeRules.intervals
  let patterns = PulsePattern.all
  let shortcuts = PianoKey.shortcuts
  let plans: [String: Track]
  let songs: [Song]

  struct Track: Encodable {
    let chapters: [String]
    let lessons: [Lesson]
    let path: [Int]
    let workshop: Int
    init(_ plan: StudyPlan) {
      chapters = plan.chapters
      path = plan.path
      workshop = plan.workshop
      lessons = plan.lessons.enumerated().map { n, item in
        Lesson(
          id: n, title: item.title, detail: item.detail, drills: item.drills, ids: plan.ids(n),
          song: item.song?.id, bar: item.bar, requires: plan.prerequisite(n))
      }
    }
  }
  struct Lesson: Encodable {
    let id: Int
    let title, detail: String
    let drills: [Drill]
    let ids: [Int]
    let song: String?
    let bar: Int
    let requires: Int?
  }
  struct Section: Encodable {
    let title, tip: String
    let start, end: Int
  }
  struct Event: Encodable {
    let tick, duration: Int
    let slide: Bool
    let technique: Technique?
    let tones: [Tone]
  }
  struct Song: Encodable {
    let id, title, artist, part: String
    let bars, beat: Int
    let sections: [Section]
    let bpm: [Double]
    let tuning: [Int]
    let hits: [Event]
    init(_ value: RiffData) {
      id = value.id
      title = value.title
      artist = value.artist
      part = value.isSong ? value.tuning.rawValue : value.part
      bars = value.bars
      beat = value.ticksPerBeat
      tuning = value.tuning.openNotes
      sections = value.sections.map {
        Section(title: $0.title, tip: $0.tip, start: $0.bars.lowerBound, end: $0.bars.upperBound)
      }
      bpm = (0..<value.bars).map { value.bpm(at: $0) }
      hits = value.hits.map {
        Event(
          tick: $0.tick, duration: $0.duration ?? 1, slide: $0.slide, technique: $0.technique,
          tones: $0.strings)
      }
    }
  }
  init() {
    plans = Dictionary(
      uniqueKeysWithValues: StudyInstrument.allCases.map { ($0.rawValue, Track($0.plan)) })
    songs = RiffData.lessons.map(Song.init)
  }
}
