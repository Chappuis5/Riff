import Foundation

enum GuitarTuning: String, Codable, CaseIterable {
    case standard = "Standard"
    case dropC = "Drop C"
    var openNotes: [Int] { self == .dropC ? [62, 57, 53, 48, 43, 36] : Guitar.openNotes }
    var labels: [String] { self == .dropC ? ["d", "A", "F", "C", "G", "C"] : Guitar.labels }
    var names: [String] { self == .dropC ? ["Ré aigu", "La", "Fa", "Do", "Sol", "Do grave"] : Guitar.names }
    var order: String { self == .dropC ? "C G C F A D" : "E A D G B E" }
    func tone(_ string: Int, _ fret: Int) -> Tone {
        Tone(string: string, fret: fret, tuning: self == .standard ? nil : self)
    }
}

enum Technique: String, Codable {
    case power, mute, brush, bend, hold, rest, openC
}

extension Hit {
    var pitched: Bool {
        switch technique {
        case .mute, .brush, .rest, .hold: return false
        default: return true
        }
    }

    var strings: [Tone] {
        switch technique {
        case .openC: return [tone, Tone(string: 3, fret: 2), Tone(string: 2, fret: 0)]
        case .power, .mute:
            if tone.instrument == .dropC {
                return [5, 4, 3].map { GuitarTuning.dropC.tone($0, tone.fret) }
            }
            return [
                tone, Tone(string: tone.string - 1, fret: tone.fret + 2),
                Tone(string: tone.string - 2, fret: tone.fret + 2),
            ]
        case .brush: return [4, 3, 2].map { Tone(string: $0, fret: 0) }
        case .hold, .rest: return []
        default: return [tone]
        }
    }
    var chord: String {
        if technique == .openC { return "C" }
        switch tone.midi {
        case 36: return "C5"
        case 40: return "E5"
        case 41: return "F5"
        case 42: return "G♭5"
        case 44: return "A♭5"
        case 46: return "B♭5"
        case 49: return "D♭5"
        default: return tone.name + "5"
        }
    }
    var stroke: String { tick.isMultiple(of: 2) ? "↓" : "↑" }
    var caption: String {
        switch technique {
        case .power, .openC:
            let frets = strings.map { String($0.fret) }.joined(separator: "·")
            return "\(chord)  \(stroke)  \(tone.instrument.names[tone.string])  \(frets)"
        case .mute: return "×  \(stroke)  Cordes étouffées"
        case .brush: return "↓  La, Ré, Sol à vide"
        case .hold: return "Laisse sonner"
        case .rest: return "Silence · laisse jouer la basse"
        case .bend: return "\(tone.description)  ↗ 1 ton"
        default: return tone.description
        }
    }
}


struct SongSection {
    let title: String
    let bars: Range<Int>
    let time: Int
    let tip: String
    var stamp: String { String(format: "%d:%02d", time / 60, time % 60) }
}
// Position, sounding MIDI note and duration. A negative note is reached by sliding.
