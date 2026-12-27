import Foundation

enum Guitar {
    // Strings are numbered from zero in score order, treble first.
    static let openNotes = [64, 59, 55, 50, 45, 40]
    static let labels = ["e", "B", "G", "D", "A", "E"]
    static let names = ["Mi aigu", "Si", "Sol", "Ré", "La", "Mi grave"]
    static let scale = ["Do", "Do♯", "Ré", "Ré♯", "Mi", "Fa", "Fa♯", "Sol", "Sol♯", "La", "La♯", "Si"]
    static func name(_ midi: Int) -> String { scale[(midi % 12 + 12) % 12] }
    static func hz(_ midi: Int) -> Double { 440 * exp2(Double(midi - 69) / 12) }
}

struct Tone: Equatable, Codable, Hashable {
    var string: Int
    var fret: Int
    var tuning: GuitarTuning?
    var instrument: GuitarTuning { tuning ?? .standard }
    var midi: Int { instrument.openNotes[string] + fret }
    var name: String { Guitar.name(midi) }
    var position: String { fret == 0 ? "À vide" : "Case \(fret)" }
    var description: String { "\(instrument.names[string]) · \(position) · \(name)" }
}

struct Hit: Equatable, Codable, Identifiable {
    var tick: Int
    var tone: Tone
    var slide = false  // arrive from the preceding note
    // Absent for the original eighth-note grid, including saved user riffs.
    var subdivisions: Int?
    var duration: Int?
    var technique: Technique?
    var id: Int { tick }
    var bar: Int { tick / (4 * max(1, subdivisions ?? 2)) }
}

struct RiffData: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var title: String
    var artist: String
    var tempo: Int
    var bars: Int
    var hits: [Hit]

    var tuning: GuitarTuning { hits.first?.tone.instrument ?? .standard }
    var builtIn: Bool { id.hasPrefix("study-") }
    var ticksPerBeat: Int { 2 }
    var ticksPerBar: Int { ticksPerBeat * 4 }
    var part: String { builtIn ? "Étude" : "Riff personnel" }
    var isSong: Bool { builtIn }
    var hasChords: Bool { hits.contains { $0.strings.count > 1 } }
    var sections: [SongSection] {
        [SongSection(title: part, bars: 0..<bars, time: 0,
                     tip: "Travaille une mesure à la fois, puis enchaîne les deux à tempo régulier.")]
    }
    func bpm(at bar: Int) -> Double { Double(tempo) }
    func isRest(at tick: Double) -> Bool {
        guard tick >= 0 else { return false }
        guard let h = hits.last(where: { Double($0.tick) <= tick }) else { return true }
        return tick >= Double(h.tick + (h.duration ?? 2))
    }
    var valid: Bool {
        guard (1...3).contains(bars), (40...220).contains(tempo), !title.isEmpty,
            (0..<bars).allSatisfy({ bar in hits.contains { $0.bar == bar } })
        else { return false }
        var previous: Hit?
        for h in hits {
            guard (h.subdivisions ?? 2) == ticksPerBeat, (0..<(bars * ticksPerBar)).contains(h.tick),
                (0...5).contains(h.tone.string),
                (0...12).contains(h.tone.fret), h.tick > (previous?.tick ?? -1)
            else { return false }
            if h.slide, !canSlide(from: previous, to: h) { return false }
            previous = h
        }
        return true
    }
    func canSlide(from previous: Hit?, to h: Hit) -> Bool {
        guard let p = previous else { return false }
        return p.bar == h.bar && p.tone.string == h.tone.string && p.tone.fret != h.tone.fret
            && min(p.tone.fret, h.tone.fret) > 0
    }

    func advice(for hit: Hit, in bar: Int? = nil) -> String {
        let hits = bar.map { i in self.hits.filter { $0.bar == i } } ?? self.hits
        if hit.slide, let p = hits.last(where: { $0.tick < hit.tick }) {
            return
                "Glisse de la case \(p.tone.fret) à la case \(hit.tone.fret) en gardant la corde appuyée, sans la repincer."
        }
        if let n = hits.first(where: { $0.tick > hit.tick }), n.slide {
            return "Attaque la note, puis glisse le même doigt jusqu’à la case \(n.tone.fret)."
        }
        return hit.tone.fret == 0
            ? "Joue la corde à vide, sans poser de doigt sur le manche."
            : "Place le doigt juste derrière la frette, du côté de la tête de la guitare."
    }
}

struct Passage {
    let riff: RiffData
    var bar: Int?
    var section: Range<Int>?
    var range: Range<Int> {
        let size = riff.ticksPerBar
        if let bar { return bar * size..<(bar + 1) * size }
        if let section { return section.lowerBound * size..<section.upperBound * size }
        return 0..<(riff.bars * size)
    }
    var hits: [Hit] {
        if bar == nil && section == nil { return riff.hits }
        var list = riff.hits.filter { range.contains($0.tick) }
        if !list.isEmpty { list[0].slide = false }
        return list
    }
    var practiceHits: [Hit] { riff.hasChords ? hits.filter { $0.pitched } : hits }
    func hit(at tick: Double) -> Hit? { hits.last { Double($0.tick) <= tick } }
    func nextChange(after h: Hit, loop: Bool) -> Hit? {
        let list = practiceHits
        return list.first { $0.tick > h.tick && $0.tone != h.tone } ?? (loop ? list.first { $0.tone != h.tone } : nil)
    }
}

struct Library {
    private static let key = "riffs.v1"
    static func load() -> [RiffData] {
        guard let data = UserDefaults.standard.data(forKey: key),
            let custom = try? JSONDecoder().decode([RiffData].self, from: data)
        else { return [] }
        return custom.filter { $0.valid && !$0.builtIn }
    }
    static func save(_ items: [RiffData]) {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
}
