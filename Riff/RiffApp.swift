import AppKit
import SwiftUI

@main
struct RiffApp: App {
  @State private var session = Session()
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  var body: some Scene {
    Window("Riff", id: "riff") {
      Workbench(model: session)
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .preferredColorScheme(.dark)
        .tint(.peach)
        .onDisappear {
          session.stopAll()
          session.practice.stopSound()
        }
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
        ) { _ in
          session.guitar.mute()
          session.practice.stopSound()
          if session.listened { session.stopMic() }
        }
    }
    .windowStyle(.hiddenTitleBar)
    .defaultSize(width: 1110, height: 808)
    .windowResizability(.contentMinSize)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("Nouveau riff…") { session.openEditor() }.keyboardShortcut("n")
          .disabled(session.panel != nil || session.learning)
      }
      CommandMenu("Lecture") {
        Group {
          Button("Lecture / Pause") { session.toggle() }.keyboardShortcut(.space, modifiers: [])
          Button("Recommencer") { session.restart() }.keyboardShortcut("r", modifiers: [])
          Divider()
          Button("Note précédente") { session.step(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
          Button("Note suivante") { session.step(1) }.keyboardShortcut(.rightArrow, modifiers: [])
          Divider()
          Button("Accélérer de 5 %") { session.update { $0.speed += 5 } }.keyboardShortcut(
            .upArrow, modifiers: []
          ).disabled(session.guitar.enabled)
          Button("Ralentir de 5 %") { session.update { $0.speed -= 5 } }.keyboardShortcut(
            .downArrow, modifiers: []
          ).disabled(session.guitar.enabled)
          Button("Boucle") { session.update { $0.loop.toggle() } }.keyboardShortcut(
            "b", modifiers: [])
          Button("Métronome") { session.update { $0.metronome.toggle() } }.keyboardShortcut(
            "m", modifiers: [])
          Button("Afficher / masquer les notes") { session.hidden.toggle() }.keyboardShortcut(
            "h", modifiers: []
          ).disabled(session.guitar.enabled)
        }.disabled(session.panel != nil || session.learning || session.pianoFree)
      }
      CommandGroup(replacing: .help) {
        Button("Prendre en main Riff") {
          session.stopAll()
          session.panel = .guide
        }
        .disabled(session.panel != nil || session.learning)
      }
    }
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct Workbench: View {
  @Bindable var model: Session
  @State private var library = false
  @State private var spark = false
  @State private var deleting: RiffData?
  @Environment(\.openURL) private var openURL

  var body: some View {
    Group {
      if model.learning {
        PracticeView(model: model)
      } else {
        desk
      }
    }
    .frame(minWidth: 900, minHeight: 706)
    .background(Color.base.ignoresSafeArea())
    .ignoresSafeArea(.container, edges: .top)
    .foregroundStyle(Color.ink)
    .sheet(item: $model.panel, onDismiss: { model.stopAll() }) { sheet in
      Group {
        switch sheet {
        case .guide: HelpPanel(model: model)
        case .editor: Editor(model: model, editing: model.editing)
        case .tuner: Tuner(model: model)
        }
      }.foregroundStyle(Color.ink).background(Color.panel).tint(.peach)
    }
    .onChange(of: model.guitar.error) { _, message in
      if let message {
        model.error = message
        model.guitar.error = nil
      }
    }
    .alert(
      "Riff",
      isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })
    ) {
      Button("OK") { model.error = nil }
    } message: {
      Text(model.error ?? "")
    }
    .alert(
      "Supprimer ce riff ?",
      isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
      presenting: deleting
    ) { item in
      Button("Supprimer", role: .destructive) { model.delete(item) }
      Button("Annuler", role: .cancel) {}
    } message: { item in
      Text("« \(item.title) » sera supprimé de ta bibliothèque.")
    }
  }

  private var desk: some View {
    VStack(spacing: 0) {
      topbar.frame(height: 50)
      if model.options.piano {
        PianoDesk(model: model)
      } else {
        GeometryReader { geo in
          let h = geo.size.height
          let gap = max(11, min(17, h * 0.022))
          let live = model.guitar.enabled
          let cover = live ? max(112, min(h * 0.19, 130)) : max(92, min(h * 0.192, 165))
          VStack(spacing: gap) {
            if live {
              LiveDeck(guitar: model.guitar, song: model.riff.title).frame(height: cover)
            } else {
              banner.frame(height: cover)
            }
            ScorePanel(model: model)
              .frame(height: (h - cover - 3 * gap) * (live ? 0.418 : 0.46))
            if live {
              LiveNeck(guitar: model.guitar)
            } else {
              NeckPanel(model: model)
            }
          }
          .padding(.horizontal, 24)
          .padding(.bottom, gap)
        }
        Transport(model: model)
      }
    }
  }

  private var topbar: some View {
    ZStack {
      Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
      HStack(spacing: 7) {
        Button {
          model.course(true)
        } label: {
          Label("Parcours", systemImage: "flag.checkered").font(.label(13, .semibold))
            .padding(.horizontal, 11).frame(height: 30)
            .foregroundStyle(Color.mintTone)
            .background(Color.mintTone.opacity(0.13), in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(Press()).keyboardShortcut("p", modifiers: .command)
          .help("Leçons, révisions et objectif du jour (⌘P)")
        Button {
          library.toggle()
        } label: {
          HStack(spacing: 7) {
            Image(systemName: "square.stack").font(.label(14))
            Text("Bibliothèque").font(.label(13, .semibold))
            Image(systemName: "chevron.down").font(.label(10, .bold)).foregroundStyle(Color.dim)
          }.padding(.horizontal, 10).frame(height: 30)
        }
        .buttonStyle(Press())
        .popover(isPresented: $library, arrowEdge: .bottom) {
          LibraryPanel(model: model, showing: $library, deleting: $deleting)
        }
        let live = model.options.piano ? model.pianoFree : model.guitar.enabled
        Button {
          if model.options.piano {
            model.stopAll()
            model.pianoFree.toggle()
            return
          }
          if model.mode != .off { model.stopMic() }
          model.guitar.toggle(for: model.riff)
        } label: {
          Label("Jeu libre", systemImage: "hand.draw").font(.label(13, .semibold))
            .padding(.horizontal, 12).frame(height: 30)
            .foregroundStyle(live ? Color.base : .peach)
            .background(
              live ? Color.peach : Color.peach.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(Press()).keyboardShortcut("j", modifiers: .command)
          .help(live ? "Retour au cours (⌘J)" : "Jouer au trackpad et au clavier (⌘J)")
          .accessibilityAddTraits(live ? .isSelected : [])
        Spacer(minLength: 4)
        InstrumentSwitch(model: model)
        Spacer(minLength: 4)
        if model.options.piano {
          Label("Piano droit", systemImage: "pianokeys").foregroundStyle(Color.dim).font(.label(13))
        } else {
          if model.riff.builtIn && !model.options.acoustic {
            Button {
              spark.toggle()
            } label: {
              ViewThatFits(in: .horizontal) {
                Label("Spark MINI", systemImage: "hifispeaker").fixedSize()
                Image(systemName: "hifispeaker").accessibilityLabel("Spark MINI")
              }.font(.label(13, .semibold))
                .padding(.horizontal, 9).frame(height: 30)
                .foregroundStyle(Color.mintTone)
            }
            .buttonStyle(Press())
            .popover(isPresented: $spark, arrowEdge: .bottom) {
              SparkPanel(model: model, showing: $spark)
            }
          }
          Button {
            model.stopAll()
            model.panel = .tuner
          } label: {
            ViewThatFits(in: .horizontal) {
              Label("Accordeur", systemImage: "tuningfork").fixedSize()
              Image(systemName: "tuningfork").accessibilityLabel("Accordeur")
            }.font(.label(13, .semibold))
              .padding(.horizontal, 9).frame(height: 30)
          }.buttonStyle(Press())
          ToolButton(icon: "questionmark.circle", text: "Aide et raccourcis", size: 16, width: 30) {
            model.stopAll()
            model.panel = .guide
          }
        }
      }.padding(.leading, 85).padding(.trailing, 19)
    }
  }

  private var banner: some View {
    ZStack(alignment: .leading) {
      Artwork(riff: model.riff)
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 6) {
          Text(model.riff.title).font(.system(size: 36, weight: .bold)).tracking(-1.05)
            .lineLimit(1).minimumScaleFactor(0.65)
          HStack(spacing: 11) {
            if !model.riff.artist.isEmpty {
              Text(model.riff.artist).fontWeight(.semibold).foregroundStyle(Color.ink).lineLimit(1)
              Circle().fill(Color.dim).frame(width: 3, height: 3)
            }
            if model.riff.builtIn {
              Text(model.riff.part)
              Circle().fill(Color.dim).frame(width: 3, height: 3)
            }
            Text("\(Int(model.tempo.rounded())) BPM")
            Circle().fill(Color.dim).frame(width: 3, height: 3)
            Text("4/4")
          }.font(.label(14)).foregroundStyle(Color(0xD4CBD4))
        }.frame(maxWidth: 560, alignment: .leading)
        Spacer()
      }.padding(.horizontal, 26)
      if model.riff.builtIn {
        VStack(alignment: .trailing, spacing: 4) {
          if !model.options.piano {
            Label(
              model.options.acoustic ? "Acoustique · Nylon" : "Guitare électrique",
              systemImage: "guitars"
            )
            .font(.label(12, .semibold)).foregroundStyle(Color.ink)
            .padding(.horizontal, 12).frame(height: 26)
            .background(Color.base.opacity(0.76), in: Capsule())
            .help(
              model.options.acoustic
                ? "La guitare guide utilise les prises d’une guitare classique à cordes nylon."
                : "Le guide utilise des notes enregistrées sur des guitares électriques."
            )
          }
          Spacer(minLength: 0)
          HStack {
            Spacer()
            Button {
              model.toggleDemo()
            } label: {
              HStack(spacing: 7) {
                Image(systemName: model.demo ? "stop.fill" : "play.fill").font(.label(10, .bold))
                Text(model.demo ? "Arrêter la démo" : "Démo à 100 %")
              }
              .font(.label(12, .bold)).foregroundStyle(Color.base)
              .padding(.horizontal, 14).frame(height: 31)
              .background(Color.ink, in: Capsule())
            }.buttonStyle(Press(radius: 18))
              .help(
                "Écouter la sélection à son tempo de référence, puis revenir à ta vitesse de travail"
              )
          }
        }.padding(16)
      }
    }.clipShape(RoundedRectangle(cornerRadius: 16))
      .overlay {
        RoundedRectangle(cornerRadius: 16).strokeBorder(Color.line).allowsHitTesting(false)
      }
  }
}

struct ScorePanel: View {
  @Bindable var model: Session
  var body: some View {
    VStack(spacing: 13) {
      HStack(spacing: 11) {
        Text("Tablature").font(.label(18, .semibold))
        ToolButton(
          icon: model.hidden ? "eye.slash" : "eye",
          text: (model.hidden ? "Afficher les notes" : "Jouer de mémoire")
            + (model.guitar.enabled ? "" : " (H)"),
          on: model.hidden, size: 14, width: 28
        ) { model.hidden.toggle() }
        if model.riff.isSong {
          Toggle(
            "Guitare guide",
            isOn: Binding(
              get: { model.options.guide },
              set: { value in model.update { $0.guide = value; if !value { $0.metronome = true } } }
            )
          )
          .font(.label(12, .semibold)).toggleStyle(.switch).controlSize(.small)
          .disabled(model.demo || model.mode == .follow)
          .help("Coupe le guide pour jouer seul.")
        }
        Spacer()
        if model.playing || model.mode == .follow {
          HStack(spacing: 5) {
            Image(systemName: model.demo ? "waveform" : "repeat")
            Text(model.demo ? "Démo" : "Tour \(model.pass)")
          }.font(.label(12)).foregroundStyle(Color.dim).monospacedDigit()
        }
        if model.riff.isSong {
          SongNavigation(model: model)
        } else if model.riff.bars > 1 {
          HStack(spacing: 2) {
            ForEach(0...model.riff.bars, id: \.self) { i in
              let on = (model.bar ?? -1) == i - 1
              Button {
                model.selectBar(i == 0 ? nil : i - 1)
              } label: {
                Text(i == 0 ? "Tout le riff" : "Mesure \(i)")
                  .font(.label(12.5, on ? .semibold : .medium))
                  .foregroundStyle(on ? Color.ink : Color.dim)
                  .padding(.horizontal, 14).frame(height: 27)
                  .background(on ? Color(0x3B3B40) : .clear, in: RoundedRectangle(cornerRadius: 7))
              }.buttonStyle(Press(radius: 7)).accessibilityAddTraits(on ? .isSelected : [])
            }
          }.padding(3).background(Color(0x131316), in: RoundedRectangle(cornerRadius: 10))
        }
      }
      TabViewScore(model: model)
    }
    .padding(.horizontal, 22).padding(.top, 15).padding(.bottom, 16)
    .surface()
  }
}

struct NeckPanel: View {
  let model: Session
  var body: some View {
    let color: Color = model.mode == .follow ? .mintTone : .peach
    let preview = model.guitar.ringing.last
    let now = preview ?? model.hit.tone
    let hidden = model.hidden && preview == nil
    let current = model.hit
    let single = model.mode == .follow || preview != nil
    let show =
      !hidden && !model.resting
      && (preview != nil || current.pitched || current.technique == .brush)
    let additional = single || !show ? [] : Array(current.strings.dropFirst())
    let hint = preview != nil ? nil : model.next?.tone
    let description = single ? now.description : current.caption
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Text("Manche").font(.label(18, .semibold)).foregroundStyle(Color.ink)
        Rectangle().fill(Color.white.opacity(0.15)).frame(width: 1, height: 15)
        if !hidden {
          Text(
            model.resting && current.technique != .rest
              ? "Silence · Étouffe les cordes" : description
          )
          .font(.label(14, .semibold)).foregroundStyle(color)
        } else {
          Text("De mémoire").font(.label(14)).foregroundStyle(Color.dim)
        }
        Spacer()
        if !hidden {
          Circle().fill(color).frame(width: 9, height: 9)
          Text(model.riff.hasChords ? "À jouer" : "Note actuelle").padding(.leading, -5)
          if hint != nil {
            Circle().strokeBorder(Color.ink, lineWidth: 1.25).frame(width: 10, height: 10).padding(
              .leading, 7)
            Text("Prochaine position").padding(.leading, -5)
          }
        }
      }.font(.label(12)).foregroundStyle(Color.dim)
        .frame(height: 26)
      Fretboard(
        tone: show ? now : nil, upcoming: hidden ? nil : hint, additional: additional,
        tuning: model.riff.tuning, targetColor: color,
        live: model.mode == .off ? model.guitar : nil
      )
      .padding(.vertical, 12)
      Divider().overlay(Color.line)
      HStack(spacing: 9) {
        Image(systemName: model.mode == .follow ? "waveform" : "lightbulb")
          .foregroundStyle(color).font(.label(14, .semibold))
        Text(model.instruction).lineLimit(1).minimumScaleFactor(0.82)
        Spacer()
        if model.mode == .follow {
          Text("\(model.validated) notes validées").monospacedDigit().foregroundStyle(color)
        }
      }.foregroundStyle(Color(0xD5D5DA)).font(.label(13)).frame(height: 40)
    }
    .padding(.horizontal, 22).padding(.top, 15).padding(.bottom, 2)
    .surface()
  }
}
