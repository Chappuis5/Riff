import SwiftUI

struct PulseRoom: View {
  let course: Practice
  @State private var index = 0
  @State private var bpm = 60
  @State private var playback = Playback()
  @State private var listener = Listener()
  @State private var clock: Timer?
  @State private var score: PulseScore?
  @State private var finished = false
  @State private var preview = false
  @State private var slot = -8
  @State private var mic = false
  @State private var problem: String?
  @State private var activeID = UUID()
  @State private var follower = NoteFollower()
  @State private var waiting = false
  @State private var heard = ""
  var playing: Bool { clock != nil || waiting }
  var record: TempoRecord { course.progress.timing?[index] ?? TempoRecord() }
  var pattern: PulsePattern { PulsePattern.all[index] }
  var silentBar: Bool { pattern.gap && !preview && slot >= pattern.size }
  var reference: Int { course.instrument == .piano ? 60 : 40 }
  var instrumentNote: String { reference == 60 ? "do central" : "mi grave à vide" }
  var tint: Color { Color(0xB9AAFF) }
  var body: some View {
    VStack(spacing: 18) {
      HStack {
        VStack(alignment: .leading, spacing: 6) {
          Label("DÉFI RYTHME", systemImage: "metronome").font(.label(12, .bold)).tracking(1.3)
            .foregroundStyle(tint)
          Text(pattern.name).font(.system(size: 31, weight: .bold, design: .rounded))
        }
        Spacer()
        Picker("Figure", selection: $index) {
          ForEach(PulsePattern.all.indices, id: \.self) { i in Text(PulsePattern.all[i].name).tag(i)
          }
        }.labelsHidden().pickerStyle(.menu).frame(width: 250).disabled(playing)
      }
      HStack {
        Text(pattern.cue).font(.label(17, .semibold))
        Spacer()
        Text("Record · " + (record.best > 0 ? "\(record.best) BPM" : "à établir")).foregroundStyle(
          Color.mintTone)
        Stepper("\(bpm) BPM", value: $bpm, in: 40...200, step: 5).fixedSize().padding(.leading, 16)
          .disabled(playing)
      }
      HStack(spacing: 12) {
        ForEach(0..<(slot < 0 ? 4 : pattern.beats), id: \.self) { n in
          let current = playing && !silentBar && (slot < 0 ? (4 * pattern.divisions + slot) / pattern.divisions : slot / pattern.divisions % pattern.beats) == n
          Text("\(n+1)").font(.digits(18, .bold))
            .frame(width: 44, height: 44).foregroundStyle(current ? Color.base : Color.dim)
            .background(current ? tint : .raised, in: Circle())
        }
        Text(
          !playing
            ? (finished ? "Bilan" : "4 clics de départ")
            : waiting ? "Micro…" : slot < 0 ? "Prépare-toi" : preview ? "Écoute" : "À toi !"
        )
        .font(.label(19, .bold)).foregroundStyle(tint).frame(width: 176, alignment: .leading)
        .padding(.leading, 10)
      }
      VStack(spacing: 9) {
        ForEach(0..<2, id: \.self) { bar in
          HStack(spacing: pattern.size > 12 ? 4 : 9) {
            ForEach(0..<pattern.size, id: \.self) { n in tile(bar * pattern.size + n) }
          }
        }
      }
      Spacer(minLength: 0)
      if let score, finished {
        HStack(spacing: 16) {
          Text("\(score.percent) %").font(.system(size: 36, weight: .bold, design: .rounded))
            .foregroundStyle(tint)
          VStack(alignment: .leading, spacing: 5) {
            Text(
              "\(score.correct) / \(pattern.targets.count) en place · \(score.extra) en trop · \(score.bpm) BPM · écart moyen \(score.meanErrorMS.map { "\($0) ms" } ?? "—")"
            )
            .font(.label(16, .bold))
            Text(advice(score)).foregroundStyle(Color.dim).font(.label(14))
          }
          Spacer()
          Button {
            bpm = record.next
            begin(false)
          } label: {
            Text("Retenter à \(record.next) BPM").actionLabel(primary: true)
          }.buttonStyle(Press())
        }.padding(16).surface(14, color: tint.opacity(0.1))
      } else {
        Button {
          strike()
        } label: {
          Text(
            mic
              ? (heard.isEmpty ? "Joue le \(instrumentNote)" : heard)
              : "Tape ici  ·  Espace ou touche MIDI"
          )
          .font(.label(19, .bold)).frame(maxWidth: .infinity).frame(height: 70)
          .background(
            playing && !preview ? tint.opacity(0.26) : Color.raised,
            in: RoundedRectangle(cornerRadius: 15))
        }.buttonStyle(Press()).disabled(!playing || preview || mic)
      }
      HStack {
        Toggle("Jouer au micro", isOn: $mic).toggleStyle(.switch).disabled(playing)
        Spacer()
        if playing {
          Button {
            stop()
          } label: {
            Label("Arrêter", systemImage: "stop.fill").actionLabel()
          }.buttonStyle(Press())
        } else {
          Button {
            begin(true)
          } label: {
            Label("Écouter le modèle", systemImage: "speaker.wave.2").actionLabel()
          }.buttonStyle(Press())
          Button {
            begin(false)
          } label: {
            Label("Commencer", systemImage: "play.fill").actionLabel(primary: true)
          }.buttonStyle(Press())
        }
      }
      Text(
        problem
          ?? (mic
            ? "Au casque, joue le \(instrumentNote) à chaque point. Détache bien les attaques. La latence du micro peut décaler le bilan."
            : "Joue chaque point après le décompte. Les tirets restent silencieux. Deux scores d’au moins \(pattern.required) % au même tempo valident le record.")
      )
      .font(.label(13)).foregroundStyle(problem == nil ? Color.dim : Color.peach)
      .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }.padding(25).surface(20)
      .background(
        KeyCapture(tapOnly: true) { _, velocity in if velocity > 0 && !mic { strike() } }.frame(
          width: 0, height: 0)
      )
      .onAppear { index = course.progress.nextTempo.index; bpm = record.next }
      .onChange(of: index) {
        bpm = record.next
        finished = false
        score = nil
        problem = nil
      }
      .onDisappear { stop() }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
      ) { _ in stop() }
  }
  private func tile(_ n: Int) -> some View {
    let target = pattern.slots.contains(n % pattern.size)
    let active = playing && !silentBar && slot == n
    let hit = silentBar && n >= pattern.size ? nil : score?.errors[n]
    let missed = target && !preview && (finished || playing && !silentBar && slot > n + 1)
    let done = hit.map { abs($0) <= (score?.window ?? 0) } ?? false
    let color: Color =
      done ? .mintTone : missed || hit != nil ? .peach : active ? tint : target ? .ink : .dim
    return VStack(spacing: 5) {
      Text(n % pattern.divisions == 0 ? String((n % pattern.size) / pattern.divisions + 1) : pattern.labels[n % pattern.divisions]).font(.digits(13, .bold))
      Image(
        systemName: (!target
          ? "minus" : done ? "checkmark.circle.fill" : missed ? "xmark.circle" : "circle.fill")
      )
      .font(.label(17))
    }.foregroundStyle(color).frame(maxWidth: .infinity).frame(height: 64)
      .background(active ? tint.opacity(0.24) : Color.base, in: RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? tint : .clear, lineWidth: 2))
  }
  private func advice(_ result: PulseScore) -> String {
    guard let ms = result.offsetMS else {
      return "Écoute le modèle puis entre après les quatre clics."
    }
    if result.percent >= pattern.required && record.consecutive == 0 {
      return "Tempo validé. Essaie la prochaine vitesse."
    }
    if result.extra > 0 { return "Laisse les tirets silencieux. Évite les doubles attaques." }
    if abs(ms) > 40 {
      return
        "En moyenne, \(abs(ms)) ms \(ms < 0 ? "en avance":"en retard"). \(ms < 0 ? "Attends le clic.":"Anticipe le geste.")"
    }
    if result.percent < pattern.required { return "Ralentis et reprends les cases orange. Objectif · \(pattern.required) %." }
    return record.consecutive == 1
      ? "Encore un passage à ce tempo pour le valider."
      : "Tempo validé. Essaie la prochaine vitesse."
  }
  private func stop() {
    activeID = UUID()
    clock?.invalidate()
    clock = nil
    listener.stop()
    playback.close()
    waiting = false
    slot = -8
  }
  private func strike(correction: Double = 0) {
    guard playing, !preview, let elapsed = playback.elapsed else { return }
    score?.strike(elapsed - 240 / Double(bpm) - correction)
  }
  private func begin(_ demo: Bool) {
    stop()
    preview = demo
    finished = false
    problem = nil
    heard = ""
    score = PulseScore(pattern: pattern, bpm: bpm)
    follower = NoteFollower()
    let id = activeID
    waiting = true
    Task { @MainActor in
      guard id == activeID else { return }
      do {
        if mic && !demo {
          try await listener.begin { value in
            guard id == activeID else { return }
            if value.frequency != 0 { heard = "J’entends " + PianoKey.name(value.midi) }
            if follower.accepts(value, target: reference, now: ProcessInfo.processInfo.systemUptime)
            {
              strike(correction: 0.065)
            }
          }
        }
        guard id == activeID else { return }
        let unit = Phrase.rate * 60 / Double(bpm)
        var out = [Float](repeating: 0, count: Int(unit * Double(4 + 2 * pattern.beats)) + 8000)
        let ticks = 4 + pattern.beats * (pattern.gap ? 1 : 2)
        for i in 0..<ticks {
          Pluck.click(&out, start: Int(Double(i) * unit), accent: i == 0 || (i - 4) % pattern.beats == 0)
        }
        if demo {
          let t = Tone(string: 5, fret: 0)
          let sample =
            course.instrument == .piano
            ? Upright.example([60])
            : course.instrument == .acoustic
              ? Acoustic.preview(Hit(tick: 0, tone: t)) : Electric.fret(t)
          for n in pattern.targets {
            let start = Int((4 + Double(n) / Double(pattern.divisions)) * unit)
            let count = min(sample.count, Int(unit * 0.8 / Double(pattern.divisions)))
            for i in 0..<count { out[start + i] += sample[i] * min(1, Float(count - 1 - i) / 1200) }
          }
        }
        try playback.playSamples(out)
        waiting = false
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { _ in
          MainActor.assumeIsolated {
            guard id == activeID, let elapsed = playback.elapsed else { return }
            let n = Int(floor((elapsed * Double(bpm) / 60 - 4) * Double(pattern.divisions)))
            if n != slot { slot = n }
            if n >= 2 * pattern.size {
              stop()
              if !demo, let result = score {
                course.logTiming(result, index: index)
                finished = true
              }
            }
          }
        }
        clock = timer
        RunLoop.main.add(timer, forMode: .common)
      } catch {
        if id == activeID {
          stop()
          problem = error.localizedDescription
        }
      }
    }
  }
}
