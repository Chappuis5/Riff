import SwiftUI

struct PianoDesk: View {
  @Bindable var model: Session
  @State private var key: Int?
  @State private var wrong: Int?
  @State private var shift = 0
  @State private var names = true
  @State private var demoChord = Set<Int>()
  private var target: Hit? { model.pianoTarget }
  private var live: Bool { model.pianoFree }
  private var listening: Bool { model.mode == .follow }
  private var active: Set<Int> {
    if live { return demoChord }
    if model.hidden || model.countBeat != nil { return [] }
    if model.playing {
      let hit = model.hit
      return model.resting || !hit.pitched ? [] : Set(hit.strings.map(\.midi))
    }
    return Set([target?.tone.midi].compactMap { $0 })
  }
  private var guidance: String {
    if live {
      return "Joue plusieurs touches à la fois ou glisse sur les touches avec le trackpad."
    }
    if let n = model.countBeat { return "Décompte · \(n) / 4" }
    if model.playing { return "Écoute le guide puis mets en pause pour jouer à ton rythme." }
    if model.followDone {
      return "Passage réussi · \(model.validated) notes. Masque les repères et réessaie !"
    }
    guard let n = target?.tone.midi else { return "Silence · avance à la mesure suivante." }
    if model.hidden { return "De mémoire · \(model.validated) notes validées" }
    let name = PianoKey.name(n)
    if listening {
      return model.reading.frequency > 0
        ? "J’entends \(PianoKey.name(model.reading.midi)) · vise \(name)"
        : "Micro · joue \(name) seul, sans pédale."
    }
    if let wrong {
      return "\(PianoKey.name(wrong)) entendu · cherche \(name) plus \(wrong<n ? "haut":"bas")."
    }
    return "Joue \(name) pour avancer · sur un accord, vise la note affichée en premier."
  }
  var body: some View {
    VStack(spacing: 16) {
      if live { freePanel } else { scorePanel }
      VStack(spacing: 14) {
        HStack {
          Label(live ? "Jeu libre" : "Pas à pas", systemImage: "pianokeys").font(.label(17, .bold))
          Spacer()
          Toggle("Noms des notes", isOn: $names).toggleStyle(.switch).controlSize(.small)
          Divider().frame(height: 19).padding(.horizontal, 6)
          Text("AZERTY").foregroundStyle(Color.dim).font(.label(12, .bold))
          Picker("Tessiture du clavier Mac", selection: $shift) {
            Text("−1 oct.").tag(-12)
            Text("Centre").tag(0)
            Text("+1 oct.").tag(12)
          }.labelsHidden().pickerStyle(.segmented).frame(width: 198)
        }
        Text(guidance).font(.label(15, .semibold)).foregroundStyle(
          wrong != nil && !live && !model.playing ? Color.peach : Color.mintTone
        )
        .frame(maxWidth: .infinity, alignment: .leading).lineLimit(1).minimumScaleFactor(0.8)
        PianoBoard(
          range: 36...84, shift: shift, lit: active, labels: names && (live || !model.hidden),
          accept: model.panel == nil
        ) { midi in
          demoChord.removeAll()
          key = midi
          if listening { model.stopMic() }
          if !live && !model.playing { wrong = model.pianoStep(midi) ? nil : midi }
        }.frame(minHeight: 137, maxHeight: 320)
        HStack {
          Text(
            "Clic ou clavier MIDI · Au centre, A joue le do central. Les lettres indiquent les touches du Mac."
          )
          Spacer()
          Text(key.map { PianoKey.name($0) } ?? "—").font(.digits(15, .bold)).foregroundStyle(
            Color.peach)
        }.font(.label(13)).foregroundStyle(Color.dim)
      }.padding(20).surface(18)
      if !live { controls }
    }.padding(.horizontal, 24).padding(.bottom, 19)
      .onChange(of: model.tick) { wrong = nil }
      .onChange(of: model.riff.id) {
        wrong = nil
        key = nil
      }
      .onChange(of: live) {
        wrong = nil
        key = nil
        demoChord.removeAll()
      }
  }

  private var freePanel: some View {
    VStack(alignment: .leading, spacing: 13) {
      Label("PIANO DROIT", systemImage: "waveform").font(.label(12, .bold)).tracking(1.4)
        .foregroundStyle(Color.mintTone)
      Text("Explore les accords").font(.system(size: 31, weight: .bold, design: .rounded))
      Text("Essaie ces accords puis rejoue-les sur le clavier. Les chiffres indiquent les octaves.")
        .foregroundStyle(Color.dim)
      HStack(spacing: 12) {
        ForEach(
          Array(["Do majeur", "La mineur", "Fa majeur", "Sol majeur"].enumerated()), id: \.offset
        ) { i, name in
          let chord = [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]][i]
          Button {
            model.previewPiano(chord)
            demoChord = Set(chord)
            key = nil
          } label: {
            VStack(spacing: 7) {
              Text(name).font(.label(16, .bold))
              Text(chord.map(PianoKey.name).joined(separator: "   ")).foregroundStyle(
                Color.mintTone
              ).font(.digits(13))
            }.frame(maxWidth: .infinity).padding(.vertical, 17).surface(12, color: .raised)
          }.buttonStyle(Press())
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(24).surface(18)
  }
  private var scorePanel: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("PIANO  ·  " + model.riff.artist.uppercased()).font(.label(12, .bold)).tracking(1.1)
            .foregroundStyle(Color.peach)
          Text(model.riff.title).font(.system(size: 26, weight: .bold, design: .rounded)).lineLimit(
            1
          ).minimumScaleFactor(0.65)
        }
        Spacer()
        ToolButton(
          icon: model.hidden ? "eye.slash" : "eye", text: "Masquer les repères", on: model.hidden
        ) { model.hidden.toggle() }
      }
      HStack {
        if model.riff.isSong {
          SongNavigation(model: model)
        } else {
          ForEach(-1..<model.riff.bars, id: \.self) { i in
            Button {
              model.selectBar(i < 0 ? nil : i)
            } label: {
              Text(i < 0 ? "Tout le riff" : "Mesure \(i+1)").actionLabel(
                primary: (model.bar ?? -1) == i)
            }.buttonStyle(Press())
          }
        }
        Spacer(minLength: 2)
        Text("Mesure \(model.currentBar+1) / \(model.riff.bars)").font(.digits(12)).foregroundStyle(
          Color.dim)
      }
      let notes = model.riff.hits.filter { $0.bar == model.currentBar && $0.pitched }
      if notes.isEmpty {
        Text("Silence").frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(Color.dim)
      } else {
        ScrollViewReader { reader in
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
              ForEach(notes) { hit in
                let on = hit.tick == (model.playing ? model.hit.tick : target?.tick)
                Button {
                  model.seek(hit)
                } label: {
                  VStack(spacing: 6) {
                    Text(
                      (Double(hit.tick % model.riff.ticksPerBar) / Double(model.riff.ticksPerBeat)
                        + 1).formatted(.number.precision(.fractionLength(0...2)))
                    )
                    .font(.digits(11, .medium)).opacity(0.78)
                    Text(
                      model.hidden
                        ? "?" : hit.strings.map(\.midi).map(PianoKey.name).joined(separator: "\n")
                    )
                    .font(.label(15, .bold)).lineLimit(3).multilineTextAlignment(.center)
                  }.frame(width: 64, height: 91).foregroundStyle(on ? Color.base : .ink)
                    .background(
                      on ? Color.mintTone : .raised, in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(Press()).id(hit.tick)
              }
            }
          }.frame(height: 94)
            .onChange(of: model.hit.tick, initial: true) { _, tick in
              reader.scrollTo(tick, anchor: .center)
            }
        }
      }
      Text(
        "Temps en haut · notes de la partie guitare au piano · les notes superposées se jouent ensemble."
      )
      .font(.label(13)).foregroundStyle(Color.dim)
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(20).surface(18)
  }
  private var controls: some View {
    HStack(spacing: 12) {
      Text("\(model.options.speed) %").font(.digits(14, .bold))
      Slider(
        value: Binding(
          get: { Double(model.options.speed) },
          set: { value in model.update { $0.speed = Int(value) } }), in: 30...100, step: 5
      )
      .frame(width: 110)
      Text("\(Int(model.options.bpm(model.riff,at:model.currentBar).rounded())) BPM").font(
        .digits(12)
      ).foregroundStyle(Color.dim)
      Spacer()
      ToolButton(icon: "backward.end.fill", text: "Note précédente") { model.step(-1) }
      Button {
        model.toggle()
      } label: {
        Label(
          model.playing ? "Pause" : "Écouter",
          systemImage: model.playing ? "pause.fill" : "play.fill"
        ).actionLabel(primary: true)
      }.buttonStyle(Press()).disabled(listening).keyboardShortcut(.space, modifiers: [])
      ToolButton(icon: "forward.end.fill", text: "Note suivante") { model.step(1) }
      ToolButton(icon: "arrow.counterclockwise", text: "Reprendre au début") { model.restart() }
      Spacer()
      ToolButton(icon: "repeat", text: "En boucle", on: model.options.loop) {
        model.update { $0.loop.toggle() }
      }
      ToolButton(icon: "metronome", text: "Métronome", on: model.options.metronome) {
        model.update { $0.metronome.toggle() }
      }
      Button {
        if listening { model.stopMic() } else { model.activate(.follow) }
      } label: {
        Label(listening ? "Couper" : "Micro", systemImage: "mic.fill").actionLabel(
          primary: listening)
      }.buttonStyle(Press()).disabled(model.passage.practiceHits.isEmpty)
    }.padding(13).surface(16)
  }
}
