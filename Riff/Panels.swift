import SwiftUI

struct LibraryPanel: View {
    let model: Session
    @Binding var showing: Bool
    @Binding var deleting: RiffData?
    private func subtitle(_ item: RiffData) -> String {
        if model.options.piano && item.isSong { return item.artist+" · Piano" }
        if item.isSong {
            return "\(item.artist) · " + (model.options.acoustic ? "Guitare acoustique" : "Guitare électrique")
        }
        return "\(item.artist.isEmpty ? "" : item.artist + " · ")\(item.tempo) BPM"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Bibliothèque").font(.label(18, .semibold)).padding(.leading, 6)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(model.all) { item in
                        HStack(spacing: 3) {
                            Button {
                                showing = false
                                model.choose(item)
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        if item.builtIn {
                                            Artwork(riff: item).frame(width: 144, height: 46).offset(x: -29)
                                        } else {
                                            Color.raised
                                            Image(systemName: "music.note").foregroundStyle(Color.peach)
                                        }
                                    }.frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 7))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.title).font(.label(14, .semibold)).minimumScaleFactor(0.82)
                                        Text(subtitle(item)).font(.label(12)).foregroundStyle(Color.dim)
                                            .minimumScaleFactor(0.82)
                                    }.lineLimit(1)
                                    Spacer()
                                    if item.id == model.riff.id {
                                        Image(systemName: "checkmark").font(.label(13, .bold)).foregroundStyle(
                                            Color.peach)
                                    }
                                }.padding(6)
                            }.buttonStyle(Press())
                            if !item.builtIn {
                                Menu {
                                    Button("Modifier") {
                                        showing = false
                                        model.openEditor(item)
                                    }
                                    Button("Exporter en JSON…") {
                                        showing = false
                                        Task { @MainActor in model.exportRiff(item) }
                                    }
                                    Button("Supprimer", role: .destructive) {
                                        showing = false
                                        deleting = item
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                            }
                        }
                    }
                }
            }.frame(height: min(492, CGFloat(model.all.count) * 62))
            Divider()
            HStack {
                Button {
                    showing = false
                    Task { @MainActor in model.importRiff() }
                } label: {
                    Label("Importer", systemImage: "square.and.arrow.down").actionLabel()
                }.buttonStyle(Press())
                Button {
                    showing = false
                    model.openEditor()
                } label: {
                    Label("Nouveau riff", systemImage: "plus").frame(maxWidth: .infinity).actionLabel()
                }.buttonStyle(Press())
            }
        }.padding(14).frame(width: 336)
    }
}

struct SparkPanel: View {
    let model: Session
    @Binding var showing: Bool

    private func setting(_ name: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(name).font(.label(12, .semibold)).foregroundStyle(Color.mintTone)
                .frame(width: 68, alignment: .leading)
            Text(detail).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Spark MINI", systemImage: "hifispeaker").font(.headline)
            setting("Ampli", "Commence avec un son clair. Monte le gain après avoir travaillé les changements de corde.")
            setting("Effets", "Coupe le délai et la réverbération pendant le travail au micro.")
            setting("Écoute", "Écoute Riff au casque si le micro capte le guide en même temps que ta guitare.")
            Button("Fermer") { showing = false }
        }.padding(20).frame(width: 350)
    }
}

struct HelpPanel: View {
    let model: Session
    private func section(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.label(17)).foregroundStyle(Color.peach).frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.label(14, .semibold))
                Text(text).font(.label(13, .regular)).foregroundStyle(Color(0xC4C3CA)).lineSpacing(2).fixedSize(
                    horizontal: false, vertical: true)
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            HStack {
                Text("Apprendre un riff").font(.label(23, .bold))
                Spacer()
                ToolButton(icon: "xmark", text: "Fermer", size: 14, width: 27) { model.panel = nil }
            }
            section("music.note", "Lire la tablature", "La ligne du haut représente le mi aigu. Les chiffres indiquent la case, le zéro une corde à vide.")
            section("repeat", "Choisir une mesure", "Commence à 60 % avec la boucle, puis augmente progressivement. Masque les notes pour vérifier ta mémoire.")
            section("mic", "Jouer au micro", "Joue une note à la fois et marque un silence entre deux notes identiques. Utilise un casque pour isoler le modèle.")
            section("square.and.arrow.down", "Tes riffs", "Depuis la bibliothèque, crée une tablature ou importe un fichier JSON de Riff. Tu peux ensuite le travailler sur les trois instruments.")
            HStack {
                Spacer()
                Button {
                    model.panel = nil
                } label: {
                    Text("Fermer").actionLabel(primary: true)
                }
                .buttonStyle(Press()).keyboardShortcut(.cancelAction)
            }.font(.label(12))
        }.padding(26).frame(width: 574)
    }
}

struct Tuner: View {
    let model: Session
    @State private var selected = 5
    var body: some View {
        let r = model.reading
        let tuning = model.riff.tuning
        let pitch = tuning.openNotes[selected]
        let delta = r.frequency == 0 ? 0 : Int(((r.pitch - Double(pitch)) * 100).rounded())
        let tuned = abs(delta) <= 5 && r.frequency > 0
        let color: Color = tuned ? .mintTone : .peach
        VStack(spacing: 19) {
            HStack {
                Text("Accordeur").font(.label(22, .bold))
                Spacer()
                Text("\(tuning.rawValue) · La 440 Hz").foregroundStyle(Color.dim)
            }
            HStack(spacing: 8) {
                ForEach((0..<6).reversed(), id: \.self) { i in
                    Button {
                        selected = i
                    } label: {
                        VStack(spacing: 4) {
                            Text(tuning.labels[i]).font(.digits(20, .bold))
                            Text(tuning.names[i]).font(.label(11))
                        }.frame(width: 68, height: 56)
                            .foregroundStyle(i == selected ? Color.base : .ink)
                            .background(i == selected ? Color.peach : .raised, in: RoundedRectangle(cornerRadius: 10))
                    }.buttonStyle(Press())
                }
            }
            VStack(spacing: 11) {
                Text(r.frequency > 0 ? "\(Guitar.name(r.midi))   \(r.frequency, specifier:"%.1f") Hz" : "—")
                    .font(.digits(22, .bold)).foregroundStyle(color)
                ZStack {
                    Capsule().fill(Color.raised).frame(height: 6)
                    Capsule().fill(Color.mintTone).frame(width: 34, height: 6)
                    if r.frequency > 0 {
                        Circle().fill(color).frame(width: 15, height: 15).offset(
                            x: CGFloat(min(50, max(-50, delta))) * 3.25)
                    }
                }.frame(width: 340, height: 20)
                Text(
                    r.frequency == 0
                        ? "Joue la corde de \(tuning.names[selected].lowercased()) à vide."
                        : (tuned ? "Corde accordée" : (delta < 0 ? "Trop grave" : "Trop aigu") + " · \(delta) cents")
                )
                .font(.label(14, .semibold))
                Text("Cible · \(Guitar.hz(pitch), specifier:"%.1f") Hz").foregroundStyle(Color.dim)
            }.frame(height: 154)
            HStack {
                Button {
                    if model.mode == .tuner { model.stopMic() } else { model.activate(.tuner) }
                } label: {
                    Label(model.mode == .tuner ? "Arrêter le micro" : "Activer le micro", systemImage: "mic")
                        .actionLabel(primary: true)
                }
                .buttonStyle(Press())
                Button {
                    model.preview(tuning.tone(selected, 0))
                } label: {
                    Label("Écouter la corde", systemImage: "speaker.wave.2").actionLabel()
                }.buttonStyle(Press()).disabled(model.mode != .off)
                Spacer()
                Button {
                    model.stopMic()
                    model.panel = nil
                } label: {
                    Text("Fermer").actionLabel()
                }
                .buttonStyle(Press()).keyboardShortcut(.cancelAction)
            }
        }.padding(25).frame(width: 514)
    }
}
