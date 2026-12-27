import SwiftUI

struct LiveDeck: View {
    @Bindable var guitar: LiveGuitar
    let song: String
    @State private var help = false

    private func key(_ n: Int, name: String, diagram: String, selected: Bool) -> some View {
        Button {
            guitar.perform(n == 0 ? .free : .select(n - 1))
        } label: {
            VStack(spacing: 5) {
                HStack(spacing: 7) {
                    Text("\(n)").font(.digits(12, .bold))
                        .frame(width: 19, height: 19)
                        .background(
                            selected ? Color.black.opacity(0.13) : Color.base,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .foregroundStyle(selected ? Color.base : .dim)
                    Text(name).font(.label(17, .bold))
                }
                Text(diagram).foregroundStyle(selected ? Color.base : .dim)
                    .font(.digits(11)).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(selected ? Color.base : .ink)
                .background(selected ? Color.peach : .raised, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(Press(radius: 10))
            .accessibilityLabel(n == 0 ? "Manche libre, touche 0" : "\(name), touche \(n), \(diagram)")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .help(
                n == 0
                    ? "Libérer le manche pour les glissés (0 ou Échap)"
                    : "Jouer \(name) avec \(n). Maintiens Maj avec la touche pour placer l’accord en silence."
            )
    }

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                if guitar.tuning == .dropC {
                    Label("Power chords · Drop C", systemImage: "guitars").font(.label(14, .semibold))
                } else {
                    Menu {
                        ForEach([false, true], id: \.self) { power in
                            Button {
                                guitar.changePalette(power)
                            } label: {
                                Label(
                                    power ? "Power chords" : "Accords ouverts",
                                    systemImage: power == guitar.power ? "checkmark" : "guitars")
                            }
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "guitars").foregroundStyle(Color.peach)
                            Text(guitar.power ? "Power chords" : "Accords ouverts")
                        }.font(.label(15, .semibold))
                    }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
                        .accessibilityLabel("Choisir les accords")
                }
                Text("·  \(song)").font(.label(13)).lineLimit(1).foregroundStyle(Color.dim)
                Spacer(minLength: 0)
                if guitar.acoustic {
                    Label("Cordes nylon", systemImage: "guitars").font(.label(13, .semibold)).foregroundStyle(
                        Color.mintTone)
                } else {
                    Picker("Ampli", selection: $guitar.amp) {
                        ForEach([LiveAmp.clean, .crunch, .lead], id: \.self) { amp in Text(amp.rawValue).tag(amp) }
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 208)
                }
                Divider().frame(height: 17).padding(.horizontal, 4)
                Toggle("Toucher direct", isOn: $guitar.direct)
                    .font(.label(13, .semibold)).toggleStyle(.switch).controlSize(.small).fixedSize()
                    .help(
                        "Plusieurs doigts sans clic. Place le pointeur sur le manche, puis touche le trackpad (T)."
                    )
                ToolButton(icon: "info.circle", text: "Gestes et touches du jeu libre", size: 15, width: 25) {
                    help.toggle()
                }.popover(isPresented: $help, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 13) {
                        Label("Jouer au trackpad", systemImage: "hand.draw").font(.label(18, .bold))
                        tip(
                            "Manche libre · 0",
                            "Clique et glisse le long d’une corde pour lier les notes. Balaye le manche de bas en haut pour gratter du grave vers l’aigu."
                        )
                        tip(
                            "Toucher direct · T",
                            "Place le pointeur sur le manche, lève les doigts puis repose-les sans cliquer. Chaque doigt joue à sa position sur le trackpad. En haut, le mi aigu en accordage standard. Tout à gauche, les cordes à vide."
                        )
                        tip(
                            "Accords · 1 à 8",
                            "Joue un accord avec la rangée des chiffres, sans Maj. Avec Maj, place-le en silence. Il reste sélectionné pour tes balayages. Une croix indique une corde muette."
                        )
                        tip(
                            "Cordes · S D F G H J",
                            "Du grave à l’aigu, appuie sur une ou plusieurs touches ensemble. ↓ et ↑ grattent dans les deux sens. X étouffe tout. 0 ou Échap libère le manche."
                        )
                        tip(
                            "Avec le groupe",
                            "Coupe Guitare guide et appuie sur Espace pour jouer avec l’accompagnement. Clique sur Jeu libre pour retourner au cours."
                        )
                    }.font(.label(13, .regular)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        .padding(20).frame(width: 363)
                }
            }.frame(height: 26)
            HStack(spacing: 7) {
                key(0, name: "Libre", diagram: "Glissés", selected: guitar.selected == nil)
                ForEach(0..<8, id: \.self) { i in
                    let chord = guitar.palette[i]
                    key(i + 1, name: chord.name, diagram: chord.diagram, selected: guitar.selected == i)
                }
            }
        }.padding(.horizontal, 18).padding(.vertical, 12).surface()
    }

    private func tip(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.label(13, .semibold)).foregroundStyle(Color.mintTone)
            Text(detail)
        }
    }
}

struct LiveNeck: View {
    let guitar: LiveGuitar

    private func control(_ title: String, _ key: LiveKey) -> some View {
        Button {
            guitar.perform(key)
        } label: {
            Text(title).font(.label(12, .semibold)).padding(.horizontal, 12).frame(height: 28)
                .background(Color.raised, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(Press())
    }
    private var hint: String {
        if guitar.direct {
            return
                "Pointeur sur le manche, lève puis pose plusieurs doigts sans cliquer. Le haut du trackpad joue les cordes aiguës."
        }
        if guitar.chord != nil {
            return
                "Balaye les cordes en gardant le clic enfoncé. × = corde muette. Appuie sur 0 pour les glissés."
        }
        return
            "Clique et glisse le long d’une corde, ou traverse le manche pour gratter. Active Toucher direct pour jouer à plusieurs doigts."
    }

    var body: some View {
        let chord = guitar.chord
        let shape = chord?.notes(guitar.tuning) ?? []
        let ringing = guitar.ringing
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Text(chord?.name ?? "Manche libre").font(.label(18, .bold))
                if !ringing.isEmpty {
                    Text(ringing.sorted { $0.string > $1.string }.map(\.name).joined(separator: "  ·  "))
                        .font(.label(14, .semibold)).foregroundStyle(Color.mintTone)
                } else {
                    Text(guitar.tuning.rawValue).font(.label(13)).foregroundStyle(Color.dim)
                }
                Spacer()
                control("↓  Aller", .down)
                control("↑  Retour", .up)
                control("X  Étouffer", .mute)
            }.frame(height: 28)
            HStack(spacing: 6) {
                GeometryReader { geo in
                    let layout = NeckGeometry(size: geo.size)
                    ForEach(0..<6, id: \.self) { string in
                        let sounding = ringing.contains { $0.string == string }
                        let letter = LiveKey.letters[5 - string]
                        let muted = chord.map { $0.frets[5 - string] < 0 } ?? false
                        Button {
                            guitar.perform(.string(string))
                        } label: {
                            Text(muted ? "×" : letter).font(.digits(12, .bold))
                                .frame(width: 23, height: min(21, max(12, layout.spacing - 1)))
                                .foregroundStyle(sounding ? Color.base : .ink)
                                .background(
                                    sounding ? Color.mintTone : .raised, in: RoundedRectangle(cornerRadius: 5))
                        }.buttonStyle(Press()).disabled(muted)
                            .accessibilityLabel("\(guitar.tuning.names[string]), touche \(letter)")
                            .position(x: 12, y: layout.y(string))
                    }
                }.frame(width: 24)
                Fretboard(
                    tone: shape.first, additional: Array(shape.dropFirst()), tuning: guitar.tuning,
                    live: guitar)
            }.padding(.vertical, 10)
            Divider().overlay(Color.line)
            HStack(spacing: 9) {
                Image(systemName: guitar.direct ? "hand.tap" : "hand.draw").foregroundStyle(Color.peach)
                Text(hint).lineLimit(1).minimumScaleFactor(0.83)
                Spacer(minLength: 0)
            }.frame(height: 38).font(.label(13)).foregroundStyle(Color(0xD5D5DA))
        }.padding(.horizontal, 20).padding(.top, 13).padding(.bottom, 2).surface()
    }
}
