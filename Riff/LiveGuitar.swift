import Foundation
import Observation

enum LiveKey: Equatable {
    case select(Int)
    case string(Int)
    case down, up, mute, free, toggleTouch
    static let letters = ["S", "D", "F", "G", "H", "J"]
    // Physical number row, including the unshifted & é " ' ( ... on French Mac keyboards.
    static func decode(code: UInt16, letters: String) -> Self? {
        let row: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28]
        let pad: [UInt16] = [83, 84, 85, 86, 87, 88, 89, 91]
        if let n = row.firstIndex(of: code) ?? pad.firstIndex(of: code) { return .select(n) }
        switch code {
        case 29, 82, 53: return .free
        case 125: return .down
        case 126: return .up
        default: break
        }
        let key = letters.uppercased()
        if key == "X" { return .mute }
        if key == "T" { return .toggleTouch }
        if let n = Self.letters.firstIndex(of: key) { return .string(5 - n) }
        return nil
    }
}

@Observable @MainActor
final class LiveGuitar {
    private(set) var enabled = false
    private(set) var tuning: GuitarTuning = .standard
    private(set) var power = false
    private(set) var selected: Int?
    var direct = false {
        didSet { if oldValue != direct { mute() } }
    }
    var acoustic = false {
        didSet {
            mute()
            audio?.mixer.setAmp(acoustic ? .nylon : amp)
        }
    }
    var amp: LiveAmp = .clean {
        didSet { if !acoustic { audio?.mixer.setAmp(amp) } }
    }
    var error: String?
    var palette: [ChordShape] {
        if tuning == .dropC { return ChordShape.drop }
        return power ? ChordShape.power : ChordShape.open
    }
    var chord: ChordShape? { selected.map { palette[$0] } }
    private(set) var ringing = [Tone]()
    @ObservationIgnored private var audio: LiveAudio?
    @ObservationIgnored private var fades = [Int: Task<Void, Never>]()

    init(audio: LiveAudio? = nil) { self.audio = audio }

    func configure(for riff: RiffData) {
        mute()
        selected = nil
        tuning = riff.tuning
        power = riff.hasChords || tuning == .dropC
        amp = enabled && riff.hasChords ? .lead : .clean
    }

    func toggle(for riff: RiffData) {
        enabled.toggle()
        direct = false
        configure(for: riff)
        if enabled { _ = ready() }
    }

    func changePalette(_ usePower: Bool) {
        mute()
        selected = nil
        power = usePower
    }

    private func ready() -> LiveMixer? {
        if audio == nil {
            audio = LiveAudio()
            audio?.mixer.setAmp(acoustic ? .nylon : amp)
        }
        do {
            try audio?.ready()
            return audio?.mixer
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func mute() {
        audio?.mute()
        for fade in fades.values { fade.cancel() }
        fades.removeAll()
        ringing.removeAll()
    }

    private func show(_ tone: Tone) {
        let s = tone.string
        ringing.removeAll { $0.string == s }
        ringing.append(tone)
        fades[s]?.cancel()
        fades[s] = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(1200)) } catch { return }
            self?.ringing.removeAll { $0.string == s }
            self?.fades[s] = nil
        }
    }

    func play(_ events: [StringMotion]) {
        guard !events.isEmpty, let mixer = ready() else { return }
        var delay = 0
        for event in events {
            var tone = event.tone
            if let chord {
                guard !event.slide, let fretted = chord.apply(tone) else { continue }
                tone = fretted
            }
            if event.slide {
                mixer.slide(tone)
            } else {
                mixer.pick(tone, after: delay)
                delay += 115
            }
            show(tone)
        }
    }

    private func strum(up: Bool) {
        guard let mixer = ready() else { return }
        let notes = chord?.notes(tuning) ?? (0...5).reversed().map { tuning.tone($0, 0) }
        for (i, tone) in (up ? Array(notes.reversed()) : notes).enumerated() {
            mixer.pick(tone, after: i * (up ? 285 : 385))
            show(tone)
        }
    }

    func perform(_ key: LiveKey, silent: Bool = false) {
        guard enabled else { return }
        switch key {
        case .free:
            mute()
            selected = nil
        case .mute: mute()
        case .toggleTouch: direct.toggle()
        case .select(let index):
            if selected != index {
                mute()
                selected = index
            }
            if !silent { strum(up: false) }
        case .down: strum(up: false)
        case .up: strum(up: true)
        case .string(let s): play([StringMotion(tone: tuning.tone(s, 0))])
        }
    }
}
