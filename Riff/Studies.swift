import Foundation

// Technical exercises. The same positions drive the native view and portable catalog.
extension RiffData {
    static let lessons: [RiffData] = {
        func t(_ string: Int, _ fret: Int = 0) -> Tone { Tone(string: string, fret: fret) }
        func exercise(_ id: String, _ title: String, _ notes: [Tone], tempo: Int = 72,
                      slides: Set<Int> = []) -> RiffData {
            precondition(notes.count == 8)
            return RiffData(id: "study-" + id, title: title, artist: "Riff", tempo: tempo, bars: 2,
                hits: notes.enumerated().map { n, tone in
                    Hit(tick: n * 2, tone: tone, slide: slides.contains(n), duration: 2)
                })
        }
        let major = [t(4,3), t(3), t(3,2), t(3,3), t(2), t(2,2), t(1), t(1,1)]
        return [
            exercise("chromatic", "Quatre doigts", [1,2,3,4,4,3,2,1].map { t(0,$0) }),
            exercise("octaves", "Les octaves", [t(5), t(3,2), t(5), t(3,2), t(4), t(2,2), t(4), t(2,2)]),
            exercise("minor", "Mi mineur · arpège", [t(5), t(4,2), t(3,2), t(2), t(1), t(0), t(1), t(2)], tempo: 64),
            exercise("slides", "Glissés sur une corde", [2,4,4,2,3,5,5,3].map { t(2,$0) }, tempo: 60, slides: [1,3,5,7]),
            exercise("major", "Gamme de do majeur", major, tempo: 76),
            exercise("descending", "Gamme descendante", Array(major.reversed()), tempo: 76)
        ]
    }()
}
