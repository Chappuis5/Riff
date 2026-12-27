import Foundation

struct ChordShape: Equatable {
    let name: String
    // Written from the low string to the high string, like a chord chart. -1 = muted.
    let frets: [Int]
    init(_ name: String, _ frets: [Int]) {
        self.name = name
        self.frets = frets
    }
    var diagram: String { frets.map { $0 < 0 ? "×" : String($0) }.joined(separator: " ") }

    func notes(_ tuning: GuitarTuning) -> [Tone] {
        frets.enumerated().compactMap { i, fret in fret < 0 ? nil : tuning.tone(5 - i, fret) }
    }
    func apply(_ tone: Tone) -> Tone? {
        let n = frets[5 - tone.string]
        return n < 0 ? nil : tone.instrument.tone(tone.string, n)
    }

    static let open = [
        ChordShape("Em", [0, 2, 2, 0, 0, 0]), ChordShape("G", [3, 2, 0, 0, 0, 3]),
        ChordShape("D", [-1, -1, 0, 2, 3, 2]), ChordShape("A", [-1, 0, 2, 2, 2, 0]),
        ChordShape("Am", [-1, 0, 2, 2, 1, 0]), ChordShape("C", [-1, 3, 2, 0, 1, 0]),
        ChordShape("Dm", [-1, -1, 0, 2, 3, 1]), ChordShape("E", [0, 2, 2, 1, 0, 0]),
    ]
    static let power = [
        ChordShape("E5", [0, 2, 2, -1, -1, -1]), ChordShape("F5", [1, 3, 3, -1, -1, -1]),
        ChordShape("G5", [3, 5, 5, -1, -1, -1]), ChordShape("A5", [5, 7, 7, -1, -1, -1]),
        ChordShape("B♭5", [-1, 1, 3, 3, -1, -1]), ChordShape("B5", [-1, 2, 4, 4, -1, -1]),
        ChordShape("C5", [-1, 3, 5, 5, -1, -1]), ChordShape("D5", [-1, 5, 7, 7, -1, -1]),
    ]
    static let drop: [ChordShape] = [4, 0, 2, 5, 7, 8, 9, 10].map { n in
        ChordShape(Guitar.name(n) + "5", [n, n, n, -1, -1, -1])
    }
}
