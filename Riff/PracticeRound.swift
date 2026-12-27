import SwiftUI

struct PracticeRound: View {
  let model: Session
  let run: LessonRun
  let drill: Drill
  private var course: Practice { model.practice }
  private var good: Bool { course.feedback == true }
  private var accent: Color { course.feedback == false ? .peach : .mintTone }
  var body: some View {
    VStack(spacing: 16) {
      HStack(spacing: 14) {
        Text(course.title).font(.label(15, .semibold)).lineLimit(1)
        HStack(spacing: 6) {
          ForEach(0..<run.size, id: \.self) { i in
            Capsule().fill(i < run.solved + (good ? 1 : 0) ? Color.mintTone : Color.raised)
              .frame(height: 9)
          }
        }
        Text("\(run.solved+(good ? 1:0)) / \(run.size)").font(.digits(14, .bold)).foregroundStyle(
          Color.mintTone)
      }.padding(.horizontal, 6).frame(height: 31)
      VStack(alignment: .leading, spacing: 15) {
        HStack(spacing: 10) {
          Image(
            systemName: drill.play ? course.instrument.symbol : drill.byEar ? "ear" : "lightbulb")
          Text(drill.category.uppercased()).tracking(1.4)
          if let id = run.pending.first, run.misses.contains(id), course.feedback == nil {
            Text("Nouvel essai").font(.label(12, .medium)).foregroundStyle(Color.dim)
          }
          Spacer()
          if drill.play {
            Text(course.covered ? "Sans les repères" : drill.fingers ?? "Accordage standard")
              .foregroundStyle(Color.dim)
          }
        }.font(.label(12, .bold)).foregroundStyle(Color.mintTone)
        Text(course.covered ? "Écoute, puis rejoue de mémoire" : drill.title).font(
          .system(size: 28, weight: .bold, design: .rounded)
        )
        .lineLimit(2).minimumScaleFactor(0.82)
        if drill.play {
          if course.progress.level > 0 && !course.covered && course.feedback == nil {
            Text(drill.tip).font(.label(14)).foregroundStyle(Color.dim).lineLimit(2)
          }
          if let keys = drill.keys { pianoArea(keys) } else { playArea }
        } else {
          quiz
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(24).surface(20)
      bottom
    }
  }

  private var listenButton: some View {
    Button {
      course.example(acoustic: model.options.acoustic)
    } label: {
      Label(course.heard ? "Réécouter" : "Écouter", systemImage: "speaker.wave.2.fill").actionLabel(
        primary: (drill.byEar || course.covered) && !course.heard)
    }.buttonStyle(Press())
  }

  private var playArea: some View {
    Group {
      HStack(spacing: 8) {
        ForEach(drill.notes.indices, id: \.self) { i in
          let note = drill.notes[i]
          let pending = i == course.position
          let done = i < course.position
          HStack(spacing: 6) {
            if done { Image(systemName: "checkmark").font(.label(11, .bold)) }
            Text(course.covered && !done ? "?" : "\(Guitar.labels[note.string])\(note.fret)").font(
              .digits(15, .bold))
          }.frame(minWidth: 42).padding(.horizontal, 6).frame(height: 36)
            .foregroundStyle(pending ? Color.base : done ? .mintTone : .dim)
            .background(
              pending ? accent : done ? Color.mintTone.opacity(0.12) : Color.raised,
              in: RoundedRectangle(cornerRadius: 9)
            )
            .accessibilityLabel(course.covered && !done ? "Note à retrouver" : note.description)
        }
        Spacer(minLength: 0)
        listenButton
        Button {
          course.toggleMic()
        } label: {
          Label(
            course.microphone ? "Couper le micro" : "Jouer au micro",
            systemImage: course.microphone ? "mic.fill" : "mic"
          )
          .actionLabel(primary: course.microphone)
        }.buttonStyle(Press()).disabled(course.feedback != nil)
          .help("Écoute une corde à la fois sur ta guitare. Le son reste sur ce Mac.")
      }
      HStack {
        if course.covered {
          Text("Retrouve les sons du modèle").font(.label(15, .semibold))
        } else if let target = course.target {
          Text(target.description).font(.label(16, .bold)).foregroundStyle(accent)
        } else {
          Label("Phrase terminée", systemImage: "checkmark.circle.fill").foregroundStyle(
            Color.mintTone)
        }
        Spacer()
        if course.microphone {
          let r = course.reading
          Text(micReading(r))
            .font(.label(13)).foregroundStyle(Color.dim)
        } else if course.feedback == nil {
          Button {
            course.help()
          } label: {
            Label(
              course.covered
                ? "Voir les notes" : course.hint ? "Masquer l’aide" : "Montrer la case",
              systemImage: "lightbulb"
            )
            .font(.label(13, .semibold)).foregroundStyle(Color.peach).padding(5)
          }.buttonStyle(Press())
        }
      }.frame(height: 23)
      Fretboard(
        tone: course.feedback == nil
          ? (course.hint ? course.target : course.played) : (good ? course.played : course.target),
        targetColor: accent,
        pick: course.feedback == nil
          ? { tone in
            course.pick(tone, acoustic: model.options.acoustic)
          } : nil)
      HStack(spacing: 8) {
        Image(systemName: "hand.tap").foregroundStyle(Color.peach)
        Text(
          course.covered
            ? "Appuie sur Écouter pour entendre la phrase. Le premier chiffre à gauche vaut 0."
            : "Clique sur chaque position dans l’ordre. Le 0 se trouve juste à gauche du manche."
        ).lineLimit(1)
          .minimumScaleFactor(0.85)
        Spacer()
      }.font(.label(13)).foregroundStyle(Color.dim)
    }
  }

  private var errorText: String {
    if let n = course.playedKey, let expected = course.targetPitch, drill.keys != nil {
      if drill.together == true { return PianoKey.name(n) + " ne fait pas partie de cet accord." }
      return
        "Tu as joué \(PianoKey.name(n)) · cherche \(PianoKey.name(expected)) plus \(n > expected ? "bas":"haut")."
    }
    if let t = course.played, let expected = course.target {
      return t.midi == expected.midi
        ? "Bonne hauteur, essaie la corde indiquée."
        : "Tu as joué \(t.name) · vise \(expected.name)."
    }
    return "On va la refaire"
  }

  private func micReading(_ r: Reading) -> String {
    guard r.frequency > 0, let pitch = course.targetPitch else {
      return "En écoute · une note à la fois"
    }
    let guide =
      course.covered || pitch == r.midi || drill.together == true
      ? "" : r.midi < pitch ? " · monte" : " · descends"
    return "J’entends " + PianoKey.name(r.midi) + guide
  }

  @ViewBuilder private func pianoArea(_ keys: [Int]) -> some View {
    let sight = drill.readStaff == true && !course.revealed && course.feedback == nil
    let together = drill.together == true
    let hide = course.covered || sight
    HStack(spacing: 6) {
      ForEach(keys.indices, id: \.self) { i in
        let n = keys[i]
        let done = together ? course.chord.contains(n) : i < course.position
        let active = !done && (together || i == course.position)
        Text(hide && !done ? "?" : PianoKey.name(n)).font(.digits(14, .bold))
          .frame(minWidth: 42).padding(.horizontal, 3).frame(height: 34)
          .foregroundStyle(active ? Color.base : done ? .mintTone : .dim)
          .background(
            active ? accent : done ? Color.mintTone.opacity(0.13) : .raised,
            in: RoundedRectangle(cornerRadius: 8))
      }
      Spacer(minLength: 0)
      listenButton
      Button {
        course.toggleMic()
      } label: {
        Label(course.microphone ? "Couper" : "Micro", systemImage: "mic.fill").actionLabel(
          primary: course.microphone)
      }.disabled(course.feedback != nil).buttonStyle(Press())
    }
    if drill.readStaff == true && !course.covered {
      ReadingStaff(keys: keys, cursor: course.position)
    }
    HStack {
      if course.microphone {
        Text(micReading(course.reading)).foregroundStyle(Color.mintTone)
      } else {
        Text(
          together
            ? "Accord · joue les touches ensemble ou une à une."
            : sight
              ? "Lis de gauche à droite. Chaque note occupe une ligne ou un espace."
              : "Do4 est le do central. Le pouce porte le numéro 1.")
      }
      Spacer()
      if course.feedback == nil {
        Button {
          course.help()
        } label: {
          Label(
            hide ? "Voir les notes" : course.hint ? "Masquer l’aide" : "Montrer la touche",
            systemImage: "lightbulb"
          )
          .foregroundStyle(Color.peach)
        }.buttonStyle(Press())
      }
    }.font(.label(14))
    let targets = together ? Set(keys) : Set([course.targetPitch].compactMap { $0 })
    let lit =
      course.hint || course.feedback == false
      ? targets : together ? course.chord : Set([course.playedKey].compactMap { $0 })
    PianoBoard(
      lit: lit, color: accent, labels: !hide, accept: course.feedback == nil, note: course.piano
    )
    .frame(minHeight: 100, maxHeight: 240)
    Text(
      "Clic, clavier AZERTY ou MIDI · Au micro, détache les sons et joue les accords note par note."
    )
    .font(.label(13)).foregroundStyle(Color.dim)
  }
  private var quiz: some View {
    VStack(spacing: 21) {
      Spacer(minLength: 0)
      if drill.byEar {
        HStack(spacing: 18) {
          ForEach(0..<2, id: \.self) { i in
            if i == 1 { listenButton }
            HStack(spacing: 5) {
              ForEach(0..<15, id: \.self) { j in
                Capsule().fill(Color.mintTone.opacity(course.heard ? 0.8 : 0.35))
                  .frame(width: 4, height: CGFloat(8 + (j * 17 + 3) % 37))
              }
            }
          }
        }.frame(height: 54)
      } else {
        Image(systemName: course.instrument.symbol).font(.system(size: 56, weight: .light))
          .foregroundStyle(Color.peach)
      }
      Text(
        drill.byEar && !course.heard
          ? "Écoute les notes avant de répondre." : "Choisis une réponse."
      )
      .foregroundStyle(Color.dim).font(.label(14))
      HStack(spacing: 14) {
        ForEach(Array(course.choices.enumerated()), id: \.element) { index, choice in
          let picked = course.selected == choice
          let right = course.feedback != nil && drill.answers.first == choice
          let color: Color = right ? .mintTone : picked ? .peach : .ink
          Button {
            course.answer(choice)
          } label: {
            VStack(spacing: 13) {
              if right || picked {
                Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill").font(
                  .label(23, .semibold))
              } else {
                Text(String(["A", "B", "C"][index])).font(.digits(13, .bold)).frame(
                  width: 26, height: 26
                )
                .background(Color.base, in: Circle())
              }
              Text(choice).font(.label(16, .semibold)).multilineTextAlignment(.center).lineLimit(2)
                .minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity).padding(.horizontal, 12).frame(height: 116)
              .background(
                right || picked ? color.opacity(0.12) : Color.raised,
                in: RoundedRectangle(cornerRadius: 14)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 14).strokeBorder(
                  color.opacity(right || picked ? 0.8 : 0.09), lineWidth: 1.5)
              )
              .foregroundStyle(color)
          }.buttonStyle(Press(radius: 14)).disabled(drill.byEar && !course.heard)
            .accessibilityLabel(choice)
        }
      }
      Spacer(minLength: 0)
    }.frame(maxWidth: .infinity)
  }

  private var bottom: some View {
    HStack(spacing: 18) {
      if let correct = course.feedback {
        Image(systemName: correct ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
          .font(.system(size: 36)).foregroundStyle(accent)
        VStack(alignment: .leading, spacing: 6) {
          Text(correct ? "Bien joué !" : errorText).font(.label(18, .bold)).foregroundStyle(accent)
          Text(drill.tip).font(.label(14, .regular)).lineSpacing(2).fixedSize(
            horizontal: false, vertical: true)
        }
        Spacer()
        Button {
          course.advance()
        } label: {
          Text(correct && run.pending.count == 1 ? "Voir le bilan" : "Continuer").font(
            .label(14, .bold)
          )
          .foregroundStyle(Color.base).padding(.horizontal, 24).frame(height: 42)
          .background(accent, in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(Press(radius: 12)).keyboardShortcut(.defaultAction)
      } else {
        Image(systemName: course.problem != nil ? "exclamationmark.triangle" : "lightbulb")
          .font(.label(18, .semibold)).foregroundStyle(Color.peach)
        Text(
          course.problem
            ?? (course.covered
              ? "Essaie sans les notes. Si tu demandes de l’aide, l’exercice reviendra en révision."
              : drill.readStaff == true
                ? "Retrouve les hauteurs sur le clavier. La portée du haut se lit en clé de sol, celle du bas en clé de fa."
                : drill.play && (drill.keys != nil || course.progress.level > 0)
                  ? drill.tip
                  : drill.play
                    ? "Tu peux aussi jouer sur ta guitare. Avec le micro, joue une seule note à la fois et laisse un petit silence entre deux attaques."
                    : "Si tu te trompes, la question reviendra avant la fin de la leçon.")
        )
        .font(.label(14)).foregroundStyle(Color.dim).lineSpacing(3)
        Spacer()
      }
    }.padding(.horizontal, 24).frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
      .surface(18, color: course.feedback != nil ? accent.opacity(0.115) : .panel)
  }
}

struct PracticeFinish: View {
  let model: Session
  let result: PracticeResult
  var body: some View {
    let c = model.practice
    let stats = c.progress
    let lesson = result.run.lesson
    let got = max(0, result.run.size - result.run.misses.union(result.run.helped ?? []).count)
    VStack(spacing: 24) {
      ZStack {
        ForEach(0..<16, id: \.self) { n in
          Capsule().fill(n % 2 == 0 ? Color.mintTone : Color.peach).frame(
            width: 4, height: n % 2 == 0 ? 14 : 7
          )
          .offset(y: -74).rotationEffect(.degrees(Double(n) * 22.5))
        }
        Circle().fill(Color.mintTone.opacity(0.13)).frame(width: 110, height: 110)
        Image(systemName: "trophy.fill").font(.system(size: 48)).foregroundStyle(Color.mintTone)
      }.frame(height: 166)
      VStack(spacing: 8) {
        Text(lesson < 0 ? "Révision terminée !" : "Leçon terminée !")
          .font(.system(size: 34, weight: .heavy, design: .rounded))
        Text(c.title).font(.label(17)).foregroundStyle(Color.dim)
      }
      HStack(spacing: 30) {
        badge("+\(result.earned) XP", "Progression", Color.mintTone)
        badge("\(got) / \(result.run.size)", "Sans aide ni erreur", Color.peach)
        badge("\(stats.points(on:.now)) / \(stats.goal)", "XP du jour", Color(0xB5A1FF))
      }
      Text(
        stats.due.isEmpty
          ? "Prochaine étape · réessaie sans les notes lors du prochain rappel."
          : "Priorité · rejoue les exercices manqués ou faits avec de l’aide."
      )
      .font(.label(14)).foregroundStyle(Color.dim)
      HStack(spacing: 12) {
        Button {
          c.leave()
          c.showNextChapter()
        } label: {
          Text("Mon parcours").actionLabel()
        }.buttonStyle(Press())
        if lesson >= 0, c.plan.lessons[lesson].song != nil {
          Button {
            model.applyLesson(c.plan.lessons[lesson])
          } label: {
            Label("Ouvrir le morceau", systemImage: "music.note").actionLabel()
          }.buttonStyle(Press())
        }
        Button {
          c.leave()
          c.tempoOpen = true
        } label: {
          Label("Défi rythme", systemImage: "metronome").actionLabel()
        }.buttonStyle(Press())
        if let next = stats.next {
          Button {
            c.begin(next)
          } label: {
            Label(stats.levelPath.contains(next) ? "Leçon suivante" : "Niveau suivant", systemImage: "arrow.right").actionLabel(primary: true)
          }.buttonStyle(Press()).keyboardShortcut(.defaultAction)
        } else {
          Button {
            c.begin(-1)
          } label: {
            Text("Réviser").actionLabel(primary: true)
          }.buttonStyle(Press())
        }
      }.padding(.top, 9)
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(
        RadialGradient(
          colors: [Color.mintTone.opacity(0.09), .clear], center: .top, startRadius: 0,
          endRadius: 420)
      )
      .surface(20)
  }
  private func badge(_ title: String, _ detail: String, _ color: Color) -> some View {
    VStack(spacing: 7) {
      Text(title).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(color)
      Text(detail).font(.label(13)).foregroundStyle(Color.dim)
    }.frame(width: 164, height: 82).surface(12, color: Color.raised.opacity(0.7))
  }
}
