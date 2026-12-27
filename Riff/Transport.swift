import SwiftUI

struct Transport: View {
    let model: Session
    @State private var microphone = false
    @State private var settings = false
    @State private var dragSpeed: Int?
    var body: some View {
        let listening = model.mode == .follow
        ZStack {
            HStack(spacing: 10) {
                speed.disabled(listening || model.demo).opacity(listening ? 0.4 : 1)
                Spacer()
                Button {
                    if listening {
                        model.stopMic()
                    } else {
                        model.pause()
                        microphone = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: listening ? "waveform" : "mic")
                        Text(listening ? "Arrêter le micro" : "Pas à pas")
                    }
                    .font(.label(13, .semibold)).padding(.horizontal, 15).frame(height: 36)
                    .foregroundStyle(listening ? Color.mintTone : .ink)
                    .surface(10, color: listening ? Color.mintTone.opacity(0.1) : .raised)
                }
                .buttonStyle(Press(radius: 10))
                .disabled(!listening && model.riff.hasChords && model.passage.practiceHits.isEmpty)
                .popover(isPresented: $microphone, arrowEdge: .top) {
                    VStack(alignment: .leading, spacing: 13) {
                        Label("Pas à pas", systemImage: "mic").font(.label(17, .semibold))
                        Text(
                            "Joue une note à la fois. Pour répéter une note, étouffe la corde entre deux attaques."
                        )
                        Text("Le son est analysé sur ton Mac et n’est pas enregistré.").foregroundStyle(Color.dim)
                        Button {
                            microphone = false
                            model.activate(.follow)
                        } label: {
                            Text("Activer le micro").frame(maxWidth: .infinity).actionLabel(primary: true)
                        }.buttonStyle(Press())
                    }.font(.label(13, .regular)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        .padding(19).frame(width: 305)
                }
                ToolButton(
                    icon: "slider.horizontal.3", text: "Réglages de lecture",
                    on: settings || model.options.ramp || model.options.countIn || !model.options.guide,
                    size: 16, width: 36
                ) { settings.toggle() }
                .popover(isPresented: $settings, arrowEdge: .top) { OptionsPanel(model: model) }
            }
            HStack(spacing: 17) {
                ToolButton(
                    icon: "repeat", text: "Lecture en boucle (B)", on: model.options.loop && !model.demo, size: 17,
                    width: 36
                ) {
                    model.update { $0.loop.toggle() }
                }
                ToolButton(icon: "backward.end.fill", text: "Note précédente (←)", size: 17, width: 35) {
                    model.step(-1)
                }
                Button {
                    model.toggle()
                } label: {
                    Image(systemName: listening ? "stop.fill" : model.playing ? "pause.fill" : "play.fill")
                        .font(.label(22, .bold)).foregroundStyle(Color.base)
                        .offset(x: (!listening && !model.playing) ? 1.5 : 0)
                        .frame(width: 56, height: 56).background(listening ? Color.mintTone : .peach, in: Circle())
                }
                .buttonStyle(Press(radius: 28, hover: 0.14))
                .help("Lecture / Pause (Espace)").accessibilityLabel(
                    listening ? "Arrêter" : model.playing ? "Pause" : "Lecture")
                ToolButton(icon: "forward.end.fill", text: "Note suivante (→)", size: 17, width: 35) { model.step(1) }
                ToolButton(
                    icon: "metronome", text: "Métronome (M)", on: model.options.metronome && !model.demo, size: 17,
                    width: 36
                ) {
                    model.update { $0.metronome.toggle() }
                }.disabled(listening)
            }
        }
        .padding(.horizontal, 30).frame(height: 84)
        .background(Color(0x19191D))
        .overlay(alignment: .top) { Rectangle().fill(Color.line).frame(height: 1) }
    }
    private var speed: some View {
        let value = model.demo ? 100 : (dragSpeed ?? model.options.speed)
        let rate = Double(value) * model.tempo / 100
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text("Vitesse").font(.label(13, .semibold))
                Text("\(value) %").foregroundStyle(Color.peach).font(.label(13, .bold)).monospacedDigit()
                Spacer()
                Text(
                    "\(rate.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier:"fr_FR")))) BPM"
                )
                .foregroundStyle(Color.dim).font(.digits(12, .medium))
            }.padding(.horizontal, 3)
            HStack(spacing: 6) {
                ToolButton(icon: "minus", text: "Ralentir (↓)", size: 11, width: 21) { model.update { $0.speed -= 5 } }
                Slider(
                    value: Binding(get: { Double(value) }, set: { dragSpeed = Int($0.rounded()) }),
                    in: 30...100,
                    onEditingChanged: { editing in
                        if !editing, let speed = dragSpeed {
                            model.update { $0.speed = speed }
                            dragSpeed = nil
                        }
                    }
                ).controlSize(.small).accessibilityLabel("Vitesse en pourcentage")
                ToolButton(icon: "plus", text: "Accélérer (↑)", size: 11, width: 21) { model.update { $0.speed += 5 } }
            }
        }.frame(width: 211)
    }
}

struct OptionsPanel: View {
    let model: Session
    private func option(_ title: String, _ detail: String, _ key: WritableKeyPath<PlayOptions, Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.label(13, .semibold))
                Text(detail).font(.label(12, .regular)).foregroundStyle(Color.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle(
                title,
                isOn: Binding(
                    get: { model.options[keyPath: key] },
                    set: { state in
                        model.update { o in
                            o[keyPath: key] = state
                            if key == \.ramp && state { o.loop = true }
                            if key == \.guide && !state
                            {
                                o.metronome = true
                            }
                        }
                    })
            ).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Lecture").font(.label(17, .semibold))
            option("Guide", "Écoute le modèle ou joue seul au métronome.", \.guide)
            if !model.options.acoustic && !model.options.piano {
                Divider()
                option("Son fuzz", "Ajoute de la saturation au guide.", \.fuzz)
                if model.riff.builtIn {
                    option("Écho", "Laisse résonner la guitare.", \.echo)
                }
            }
            Divider()
            option("Décompte", "Quatre temps avant le départ.", \.countIn)
            Divider()
            option(
                "Accélération progressive",
                "En boucle, ajoute 5 points de vitesse tous les trois tours, jusqu’à 100 %.", \.ramp)
            Divider()
            Button {
                model.restart()
            } label: {
                Label("Revenir au début   R", systemImage: "backward.end.alt").font(.label(13, .semibold))
                    .foregroundStyle(Color.peach)
            }
            .buttonStyle(.plain)
        }.padding(18).frame(width: 322)
    }
}
