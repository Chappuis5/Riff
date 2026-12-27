import CoreMIDI
import XCTest

@testable import Riff

final class StudioTests: XCTestCase {
  func testPortableTracks() {
    let catalog = PortableCatalog()
    for i in StudyInstrument.allCases {
      let plan = i.plan
      XCTAssertEqual(plan.path.count, 40)
      XCTAssertEqual(plan.chapters.count * 4, plan.path.count)
      XCTAssertEqual(Set(plan.path).count, plan.path.count)
      XCTAssertEqual(catalog.plans[i.rawValue]?.path, plan.path)
      for lesson in plan.path + [plan.workshop] {
        let item = plan.lessons[lesson]
        XCTAssertEqual(item.drills.count, 4)
        if let song = item.song { XCTAssertTrue((0..<song.bars).contains(item.bar)) }
        for drill in item.drills {
          if drill.play {
            XCTAssertFalse(drill.pitches.isEmpty)
          } else {
            XCTAssertEqual(Set(drill.answers).count, 3)
          }
          if i == .piano {
            XCTAssertTrue(drill.notes.isEmpty)
            XCTAssertTrue(drill.pitches.allSatisfy { (48...72).contains($0) })
            if drill.together == true {
              XCTAssertEqual(Set(drill.pitches).count, drill.pitches.count)
            }
            if drill.readStaff == true {
              XCTAssertTrue(drill.pitches.allSatisfy { !PianoKey.black($0) })
            }
          }
        }
      }
    }
    XCTAssertEqual(PianoKey.name(60), "Do4")
    XCTAssertEqual(PianoKey.codes.count, 25)
    XCTAssertEqual(Set(PianoKey.codes).count, 25)
    XCTAssertEqual(PianoKey.shortcut(60), "A")
  }

  @MainActor
  func testSkillsInThreeTracks() {
    let suite = UUID().uuidString
    let db = UserDefaults(suiteName: suite)!
    defer { db.removePersistentDomain(forName: suite) }
    let c = Practice(defaults: db)
    for i in StudyInstrument.allCases {
      c.select(i)
      XCTAssertNil(c.current)
      XCTAssertEqual(c.progress.xp, 0)
      for lesson in c.plan.path + [c.plan.workshop] {
        c.begin(lesson)
        for _ in 0..<4 {
          guard let d = c.current else { return XCTFail("Missing drill \(lesson)") }
          if d.play {
            if let keys = d.keys {
              for n in (d.together == true ? Array(keys.reversed()) : keys) { c.piano(n) }
            } else {
              for (offset, n) in d.pitches.enumerated() {
                let sample = Reading(frequency: Guitar.hz(n), level: 0.35, onset: offset)
                c.receive(sample, now: Double(offset))
                c.receive(sample, now: Double(offset) + 0.05)
              }
            }
          } else {
            if d.byEar {
              c.example(acoustic: i == .acoustic)
              c.stopSound()
            }
            c.answer(d.answers[0])
          }
          XCTAssertEqual(c.feedback, true, d.title)
          c.advance()
        }
        XCTAssertNotNil(c.result)
      }
      XCTAssertNil(c.progress.next)
      XCTAssertEqual(c.progress.xp, 410)
      XCTAssertEqual(c.progress.memory?.count, 164)
    }
    let fresh = Practice(defaults: db)
    for i in StudyInstrument.allCases {
      fresh.select(i)
      XCTAssertEqual(fresh.progress.completed.count, 41)
      XCTAssertEqual(fresh.progress.xp, 410)
    }
  }

  @MainActor
  func testMigrationHelpAndSwitch() throws {
    let name = UUID().uuidString
    let db = UserDefaults(suiteName: name)!
    defer { db.removePersistentDomain(forName: name) }
    var previous = PracticeProgress()
    previous.daily[previous.key(.now)] = 30
    previous.completed = [0, 1, 2, 3, 4]
    previous.saved[5] = LessonRun(lesson: 5, ids: [52, 53])
    db.set(true, forKey: "acoustic")
    let data = try JSONEncoder().encode(previous)
    db.set(data, forKey: Practice.storeKey)
    let c = Practice(defaults: db)
    XCTAssertEqual(c.progress.next, 14)
    XCTAssertTrue(c.progress.unlocked(5))
    XCTAssertEqual(c.progress.xp, 30)
    c.select(.piano)
    XCTAssertFalse(c.progress.unlocked(1))
    c.begin(0)
    c.help()
    c.piano(60)
    c.advance()
    XCTAssertTrue(c.progress.due.contains(0))
    c.select(.electric)
    XCTAssertEqual(c.progress.xp, 0)
    c.select(.acoustic)
    c.begin(5)
    XCTAssertEqual(c.run?.pending, [52, 53])
    c.select(.piano)
    c.begin(0)
    XCTAssertEqual(c.run?.pending, [1, 2, 3])
    c.leave()
    c.begin(-1)
    XCTAssertTrue(c.covered)
    c.piano(60)
    c.advance()
    XCTAssertTrue(c.progress.due.isEmpty)
    XCTAssertEqual(db.data(forKey: Practice.storeKey), data)
  }

  @MainActor
  func testHeldMicrophoneNoteDoesNotCountAsAnError() {
    let name = UUID().uuidString
    let db = UserDefaults(suiteName: name)!
    defer { db.removePersistentDomain(forName: name) }
    let c = Practice(defaults: db)
    c.select(.piano)
    c.begin(0)
    c.piano(60)
    c.advance()
    c.answer(c.current!.answers[0])
    c.advance()
    XCTAssertEqual(c.targetPitch, 60)
    func hold(_ midi: Int, _ attack: Int) {
      for frame in 0..<18 {
        c.receive(
          Reading(frequency: Guitar.hz(midi), level: 0.6, onset: attack),
          now: Double(attack) + Double(frame) / 50)
      }
    }
    hold(60, 1)
    XCTAssertEqual(c.targetPitch, 62)
    XCTAssertTrue(c.progress.due.isEmpty)
    hold(60, 2)
    XCTAssertEqual(c.progress.due, [2])
    hold(62, 3)
    hold(64, 4)
    XCTAssertEqual(c.feedback, true)
    XCTAssertEqual(c.run?.misses, [2])
  }

  func testSpacing() {
    var p = PracticeProgress()
    let today = Calendar.current.startOfDay(for: .now)
    func date(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: today)! }
    p.record(2, independent: true, review: false, on: today)
    p.record(2, independent: true, review: true, on: today)
    XCTAssertEqual(p.scheduled(on: today), [])
    XCTAssertEqual(p.scheduled(on: date(1)), [2])
    p.record(2, independent: true, review: true, on: date(1))
    p.record(2, independent: true, review: true, on: date(2))
    XCTAssertEqual(p.retained, 0)
    XCTAssertEqual(p.scheduled(on: date(3)), [])
    XCTAssertEqual(p.scheduled(on: date(4)), [2])
    p.record(2, independent: true, review: true, on: date(4))
    XCTAssertEqual(p.retained, 1)
    p.record(2, independent: false, review: true, on: date(11))
    XCTAssertEqual(p.retained, 0)
    XCTAssertEqual(p.review(on: date(11)).first, 2)
  }

  func testRhythmAccuracyAndAdaptation() {
    for p in PulsePattern.all {
      var score = PulseScore(pattern: p, bpm: 75)
      score.strike(-1)
      for n in p.targets { score.strike(Double(n) * score.unit + 0.03) }
      XCTAssertEqual(score.percent, 100)
      XCTAssertEqual(score.offsetMS, 30)
      var record = TempoRecord()
      record.apply(score)
      XCTAssertEqual(record.next, 75)
      record.apply(score)
      XCTAssertEqual(record.next, 80)
      XCTAssertEqual(record.best, 75)
      for n in p.targets { score.strike(Double(n) * score.unit + 0.02) }
      XCTAssertEqual(score.percent, 50)
      record.apply(score)
      XCTAssertEqual(record.next, 70)
      XCTAssertEqual(record.best, 75)
    }
    var score = PulseScore(pattern: PulsePattern.all[0], bpm: 60)
    score.strike(-0.2)
    score.strike(1.11)
    score.strike(2.5)
    XCTAssertEqual(score.correct, 1)
    XCTAssertEqual(score.extra, 1)
  }

  @MainActor
  func testDirectExpertAccessAndMemory() throws {
    let suite = UUID().uuidString
    let db = UserDefaults(suiteName: suite)!
    defer { db.removePersistentDomain(forName: suite) }
    let practice = Practice(defaults: db)
    for instrument in StudyInstrument.allCases {
      practice.select(instrument)
      let plan = practice.plan
      for start in StudyPlan.levelStarts {
        XCTAssertNil(plan.prerequisite(plan.path[start]))
        XCTAssertTrue(practice.progress.unlocked(plan.path[start]))
      }
      practice.selectLevel(3)
      XCTAssertEqual(practice.chapter, 8)
      XCTAssertTrue(practice.progress.completed.isEmpty)
      let id = try XCTUnwrap(practice.progress.next)
      XCTAssertEqual(id, plan.path[32])
      practice.begin(id)
      XCTAssertEqual(practice.run?.lesson, id)
      XCTAssertTrue(practice.progress.unlocked(plan.path[39]))
      XCTAssertFalse(practice.progress.unlocked(plan.path[1]))
      let fresh = Practice(defaults: db)
      XCTAssertEqual(fresh.progress.level, 3)
      XCTAssertEqual(fresh.progress.xp, 0)
      for n in plan.path.dropFirst(16) {
        let q = plan.lessons[n].drills
        XCTAssertTrue(q[1].byEar)
        XCTAssertTrue(q[3].play)
        XCTAssertNotEqual(q[2].pitches, q[3].pitches)
        XCTAssertTrue(q[3].pitches.allSatisfy { (40...76).contains($0) })
      }
    }
  }

  func testEarTrainingChangesBetweenSessionsOnly() throws {
    for instrument in StudyInstrument.allCases {
      var progress = PracticeProgress()
      progress.instrument = instrument
      let plan = progress.plan
      for lesson in plan.path.dropFirst(16) {
        let ids = plan.ids(lesson)
        let first = progress.newRun(lesson, ids: ids)
        let restored = try JSONDecoder().decode(LessonRun.self, from: JSONEncoder().encode(first))
        XCTAssertEqual(first, restored)
        let second = progress.newRun(lesson, ids: ids)
        for id in [ids[1], ids[3]] {
          let base = plan.drill(id)
          let a = base.variant(first.variants?[id])
          let b = base.variant(second.variants?[id])
          XCTAssertNotEqual(a.pitches, b.pitches)
          if base.byEar { XCTAssertNotEqual(a.answers.first, b.answers.first) }
          for q in [base] + (base.alternatives ?? []) {
            if instrument == .piano {
              XCTAssertTrue(q.pitches.allSatisfy { (48...72).contains($0) })
            } else {
              XCTAssertTrue(q.notes.allSatisfy { (0...12).contains($0.fret) && (0...5).contains($0.string) })
            }
            if q.byEar { XCTAssertEqual(Set(q.answers).count, 3) }
            else {
              let source = plan.drill(ids[2]).pitches
              XCTAssertNotEqual(source, q.pitches)
              XCTAssertEqual(q.pitches.count, source.count)
              XCTAssertEqual(Set(zip(q.pitches, source).map(-)).count, 1)
            }
          }
        }
      }
    }
  }

  func testCleanAndTempoGoalsAreIndependent() {
    var p = PracticeProgress()
    p.selectedLevel = 3
    p.clean = Set(p.levelPath)
    XCTAssertFalse(p.levelReady)
    for goal in TempoGoal.levels[3] {
      XCTAssertEqual(p.nextTempo.index, goal.index)
      var r = TempoRecord()
      r.best = goal.bpm
      if p.timing == nil { p.timing = [:] }
      p.timing?[goal.index] = r
    }
    XCTAssertTrue(p.levelReady)
    p.selectedLevel = 1
    XCTAssertFalse(p.levelReady)
  }

  func testAdvancedTempoPrecision() {
    for pattern in PulsePattern.all {
      XCTAssertTrue(pattern.slots.allSatisfy { (0..<pattern.size).contains($0) })
      var score = PulseScore(pattern: pattern, bpm: 200)
      for slot in pattern.targets { score.strike(score.unit * Double(slot)) }
      XCTAssertEqual(score.percent, 100)
      var record = TempoRecord()
      record.apply(score)
      record.apply(score)
      XCTAssertEqual(record.best, 200)
      XCTAssertEqual(record.next, 200)
    }
  }

  func testSamplesAndRender() {
    for n in 48...72 {
      let wave = Upright.example([n])
      XCTAssertGreaterThan(wave.max() ?? 0, 0.07)
      var detector = PitchDetector()
      var stable = 0
      for i in stride(from: 0, to: 14000, by: 1024) {
        let r = detector.analyze(Array(wave[i..<i + 1024]), rate: Phrase.rate)
        if r.midi == n { stable += 1 }
      }
      XCTAssertGreaterThan(stable, 3, "\(n)")
    }
    let part = Passage(
      riff: RiffData(
        title: "Test", artist: "", tempo: 88, bars: 1,
        hits: [
          Hit(tick: 0, tone: Tone(string: 2, fret: 0)),
          Hit(tick: 2, tone: Tone(string: 2, fret: 2)),
        ]))
    let phrase = Phrase(
      passage: part, options: PlayOptions(speed: 100, piano: true), start: 0, count: 0)
    let output = phrase.render()
    XCTAssertTrue(output.contains { abs($0) > 0.02 })
    XCTAssertTrue(output.allSatisfy { $0.isFinite && abs($0) < 1 })
    let chord = Upright.example([48, 60, 64, 67], together: true)
    XCTAssertTrue(chord.allSatisfy { $0.isFinite && abs($0) < 1 })
  }

  @MainActor
  func testMIDIInput() async {
    let received = expectation(description: "Parse MIDI velocity and note-off")
    received.expectedFulfillmentCount = 2
    var notes = [Int]()
    let sink = NoteSink { pitch, v in
      XCTAssertEqual(pitch, 60)
      notes.append(v)
      received.fulfill()
    }
    var events = MIDIEventList()
    withUnsafeMutablePointer(to: &events) { list in
      let first = MIDIEventListInit(list, ._1_0)
      let data: [UInt32] = [0x2090_3c63, 0x2080_3c40]
      _ = MIDIEventListAdd(list, MemoryLayout<MIDIEventList>.size, first, 0, 2, data)
      sink.read(UnsafePointer(list))
    }
    await fulfillment(of: [received], timeout: 1)
    XCTAssertEqual(notes, [99, 0])
  }
}
