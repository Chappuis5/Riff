import XCTest

@testable import Riff

final class PracticeTests: XCTestCase {
  func testCatalog() throws {
    let catalog = PortableCatalog()
    XCTAssertEqual(catalog.plans.count, 3)
    XCTAssertEqual(Curriculum.all.count, 14)
    XCTAssertEqual(Curriculum.all.flatMap(\.drills).count, 56)
    XCTAssertEqual(Set(catalog.songs.map(\.id)).count, 6)
    for lesson in catalog.plans["electric"]!.lessons.prefix(14) {
      for id in lesson.ids {
        XCTAssertTrue(Curriculum.valid(id))
        let q = Curriculum.drill(id)
        if q.play {
          XCTAssertFalse(q.notes.isEmpty)
        } else {
          XCTAssertEqual(Set(q.answers).count, 3)
        }
        for tone in q.notes {
          XCTAssertTrue((0...5).contains(tone.string))
          XCTAssertTrue((0...12).contains(tone.fret))
          XCTAssertNotNil(Electric.recording("g\(tone.midi)_0"))
          XCTAssertNotNil(Acoustic.waves["n\(tone.midi)"])
        }
      }
    }
    XCTAssertEqual(Curriculum.drill(113).notes, RiffData.lessons[5].hits.map(\.tone))
    for study in RiffData.lessons {
      XCTAssertTrue(study.valid)
      XCTAssertEqual(study.hits.count, study.bars * 4)
      XCTAssertEqual(study.tuning, .standard)
    }
    let decoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(catalog)) as? [String: Any]
    XCTAssertEqual(decoded?["schema"] as? String, "riff.catalog.v2")
  }

  @MainActor
  func testPracticeResumeReviewAndProgression() throws {
    let suite = UUID().uuidString
    let db = UserDefaults(suiteName: suite)!
    defer { db.removePersistentDomain(forName: suite) }
    var c = Practice(defaults: db)
    func solve() {
      guard let q = c.current else {
        XCTFail("No question")
        return
      }
      if q.play {
        for (i, tone) in q.notes.enumerated() {
          let r = Reading(frequency: Guitar.hz(tone.midi), level: 0.6, onset: i)
          c.receive(r, now: Double(i))
          c.receive(r, now: Double(i) + 0.05)
        }
      } else {
        if q.byEar {
          c.answer(q.answers[0])
          XCTAssertNil(c.feedback)
          c.example(acoustic: true)
          c.stopSound()
        }
        c.answer(q.answers[0])
      }
      XCTAssertEqual(c.feedback, true)
      c.advance()
    }
    c.begin(2)
    XCTAssertNil(c.run)
    c.begin(0)
    solve()
    c.answer("Faire une pause")
    XCTAssertEqual(c.feedback, false)
    c.advance()
    c.leave()
    c = Practice(defaults: db)
    c.begin(0)
    XCTAssertEqual(c.run?.pending, [2, 3, 1])
    for _ in 0..<3 { solve() }
    XCTAssertEqual(c.progress.xp, 10)
    XCTAssertEqual(c.progress.due, [1])
    c.advance()
    XCTAssertEqual(c.progress.xp, 10)
    XCTAssertTrue(c.progress.unlocked(1))
    c.begin(-1)
    XCTAssertEqual(c.run?.pending.first, 1)
    for _ in 0..<4 { solve() }
    XCTAssertTrue(c.progress.due.isEmpty)
    XCTAssertEqual(c.progress.xp, 15)
    for i in Array(c.plan.path.dropFirst()) + [12, 13] {
      c.begin(i)
      for _ in 0..<4 { solve() }
      XCTAssertNotNil(c.result)
    }
    let final = Practice(defaults: db)
    XCTAssertEqual(final.progress.completed.count, 42)
    XCTAssertEqual(final.progress.xp, 425)
    XCTAssertNil(final.progress.next)
    XCTAssertTrue(final.progress.saved.isEmpty)
  }

  func testCalendarStreak() {
    var p = PracticeProgress()
    let today = Calendar.current.startOfDay(for: .now)
    func date(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: today)! }
    p.daily[p.key(date(-1))] = 5
    p.daily[p.key(date(-2))] = 15
    XCTAssertEqual(p.streak(on: today), 2)
    p.daily[p.key(today)] = 20
    XCTAssertEqual(p.streak(on: today), 3)
    XCTAssertEqual(p.streak(on: date(2)), 0)
  }

  func testAcousticSamplesAndGuide() throws {
    for midi in 31...76 {
      XCTAssertGreaterThan(Acoustic.waves["n\(midi)"]?.count ?? 0, 20000)
    }
    for song in RiffData.lessons {
      let bar = 0
      let part = Passage(riff: song, bar: bar)
      var o = PlayOptions(
        speed: 100, loop: false, fuzz: false, echo: false, acoustic: true)

      func render() -> [Float] {
        Phrase(passage: part, options: o, start: part.range.lowerBound, count: 0).render()
      }
      let nylon = render()
      XCTAssertTrue(nylon.contains { abs($0) > 0.03 }, song.id)
      XCTAssertTrue(nylon.allSatisfy { abs($0) < 1 && $0.isFinite }, song.id)
      o.acoustic = false
      XCTAssertFalse(nylon.elementsEqual(render()), song.id)
      o.acoustic = true
      o.guide = false
      XCTAssertTrue(render().allSatisfy { $0 == 0 }, song.id)
    }
  }

  func testRiffTransfer() throws {
    let saved = RiffData(
      title: "Mon idée", artist: "", tempo: 88, bars: 1,
      hits: [
        Hit(tick: 0, tone: Tone(string: 2, fret: 2)),
        Hit(tick: 3, tone: Tone(string: 2, fret: 5), slide: true),
      ])
    let copy = try RiffFile.read(RiffFile(saved).encode())
    XCTAssertNotEqual(saved.id, copy.id)
    XCTAssertEqual(saved.hits, copy.hits)
    var broken = saved
    broken.hits[1].tone.string = 5
    XCTAssertThrowsError(try RiffFile.read(RiffFile(broken).encode()))
    broken.hits[0].subdivisions = .max
    XCTAssertThrowsError(try RiffFile.read(RiffFile(broken).encode()))
  }
}
