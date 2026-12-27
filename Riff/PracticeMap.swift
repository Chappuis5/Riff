import SwiftUI

struct InstrumentSwitch: View {
  let model: Session
  var body: some View {
    Picker("Instrument", selection: Binding(get: { model.instrument }, set: model.selectInstrument))
    {
      ForEach(StudyInstrument.allCases, id: \.self) { i in Text(i.name).tag(i) }
    }.pickerStyle(.segmented).labelsHidden().frame(width: 241)
      .help("Changer d’instrument et retrouver son parcours")
  }
}

struct PracticeView: View {
  let model: Session
  var course: Practice { model.practice }
  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
        Brand()
        HStack {
          Button {
            if course.tempoOpen || course.run != nil || course.result != nil {
              course.leave()
            } else {
              model.course(false)
            }
          } label: {
            Label(
              course.tempoOpen || course.run != nil || course.result != nil
                ? "Mon parcours" : "Retour aux morceaux",
              systemImage: "chevron.left"
            )
            .font(.label(13, .semibold)).padding(.horizontal, 10).frame(height: 30)
          }.buttonStyle(Press()).keyboardShortcut(.cancelAction)
          Spacer()
          InstrumentSwitch(model: model)
        }.padding(.leading, 85).padding(.trailing, 24)
      }.frame(height: 52)
      Group {
        if course.tempoOpen {
          PulseRoom(course: course).id(course.instrument)
        } else if let result = course.result {
          PracticeFinish(model: model, result: result)
        } else if let run = course.run, let drill = course.current {
          PracticeRound(model: model, run: run, drill: drill)
        } else {
          PracticeMap(model: model)
        }
      }.frame(maxWidth: 1120, maxHeight: .infinity)
        .padding(.horizontal, 26).padding(.top, 10).padding(.bottom, 24)
    }
  }
}

private struct PracticeMap: View {
  let model: Session
  var course: Practice { model.practice }
  @State private var showRoutine = false
  var plan: StudyPlan { course.plan }
  var stats: PracticeProgress { course.progress }
  var accent: Color { [Color.mintTone, Color.peach, Color(0xB5A1FF), Color(0xF5C466)][stats.level] }
  var span: Range<Int> { plan.range(stats.level) }
  var body: some View {
    HStack(spacing: 18) {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Picker("Niveau", selection: Binding(get: { stats.level }, set: course.selectLevel)) {
            ForEach(StudyPlan.levelNames.indices, id: \.self) { i in
              Text(StudyPlan.levelNames[i]).tag(i)
            }
          }.pickerStyle(.menu).frame(width: 223)
          Spacer()
          Text(
            "\(stats.levelPath.filter(stats.completed.contains).count) / \(span.count) leçons  ·  \(stats.cleanCount) sans aide ni erreur"
          ).font(.label(13, .semibold)).foregroundStyle(Color.dim)
        }
        HStack(alignment: .center) {
          Text(plan.chapters[course.chapter]).font(
            .system(size: 29, weight: .bold, design: .rounded)
          )
          .lineLimit(1).minimumScaleFactor(0.75)
          Spacer(minLength: 6)
          ToolButton(icon: "chevron.left", text: "Chapitre précédent", size: 14, width: 28) {
            course.chapter -= 1
          }
          .disabled(course.chapter == span.lowerBound / 4)
          Text("\(course.chapter + 1 - span.lowerBound / 4) / \(span.count / 4)").font(.digits(13, .semibold))
          ToolButton(icon: "chevron.right", text: "Chapitre suivant", size: 14, width: 28) {
            course.chapter += 1
          }
          .disabled(course.chapter == span.upperBound / 4 - 1)
        }.padding(.top, 7)
        HStack(spacing: 5) {
          ForEach(span, id: \.self) { i in
            Capsule().fill(
              stats.completed.contains(plan.path[i])
                ? Color.mintTone
                : i / 4 == course.chapter ? accent.opacity(0.35) : Color.white.opacity(0.10)
            ).frame(height: 5)
          }
        }.padding(.top, 16).padding(.bottom, 10)
        GeometryReader { geo in
          let step = geo.size.height / 4
          ZStack(alignment: .topLeading) {
            Path { path in
              var a = CGPoint(x: 41, y: step / 2)
              path.move(to: a)
              for i in 1...3 {
                let b = CGPoint(x: i % 2 == 1 ? 80 : 41, y: step * (CGFloat(i) + 0.5))
                path.addCurve(
                  to: b, control1: CGPoint(x: a.x, y: a.y + step / 2),
                  control2: CGPoint(x: b.x, y: b.y - step / 2))
                a = b
              }
            }.stroke(
              accent.opacity(0.38), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 9]))
            VStack(spacing: 0) {
              ForEach(0..<4, id: \.self) { i in
                lesson(i + course.chapter * 4).frame(height: step)
              }
            }
          }
        }
        HStack {
          Button {
            showRoutine.toggle()
          } label: {
            Label("Ma séance de 10 min", systemImage: "timer").font(.label(13, .bold))
              .foregroundStyle(accent).padding(.horizontal, 12).frame(height: 32)
              .background(accent.opacity(0.1), in: Capsule())
          }.buttonStyle(Press()).popover(isPresented: $showRoutine, arrowEdge: .top) { routine }
          Spacer()
          Text("10 XP la première fois  ·  5 XP en révision").font(.label(12)).foregroundStyle(Color.dim)
            .lineLimit(1).minimumScaleFactor(0.76)
        }.padding(.top, 6)
      }.padding(24)
        .background(
          LinearGradient(
            colors: [accent.opacity(0.085), .clear], startPoint: .topLeading, endPoint: .center)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20)).surface(20)
      VStack(spacing: 11) {
        TimelineView(.periodic(from: .now, by: 60)) { context in
          daily(context.date)
        }
        let workshop = plan.workshop
        shortcut(
          course.instrument.symbol, "Atelier · " + course.instrument.name,
          plan.lessons[workshop].detail, Color.peach, stats.completed.contains(workshop)
        ) { course.begin(workshop) }
        let goal = stats.nextTempo
        let tempoDetail = stats.remainingTempos.isEmpty
          ? "Tempos cibles atteints"
          : "\(PulsePattern.all[goal.index].name) · objectif \(goal.bpm) BPM"
        shortcut(
          "metronome", stats.levelReady ? "Niveau validé" : "Défi rythme",
          tempoDetail, Color(0xB9AAFF), stats.remainingTempos.isEmpty
        ) {
          course.tempoOpen = true
        }
        review
        Spacer(minLength: 0)
      }.frame(minWidth: 268, idealWidth: 308, maxWidth: 322)
    }
  }

  private var routine: some View {
    let count = stats.due.count + stats.scheduled(on: .now).count
    let revise = count > 0 || stats.saved[-1] != nil
    let first = revise ? -1 : plan.workshop
    let next = stats.next ?? -1
    let last = plan.path.last { stats.completed.contains($0) && plan.lessons[$0].song != nil }
    return VStack(alignment: .leading, spacing: 9) {
      Text("Ta séance · " + course.instrument.name).font(.label(19, .bold))
      Text("Choisis une étape. Les durées sont des repères.").font(.label(13)).foregroundStyle(
        Color.dim)
      activity(
        2, revise ? "Rejouer les rappels du jour" : "Échauffer les doigts",
        revise ? "Commence sans afficher les notes." : plan.lessons[first].detail
      ) { course.begin(first) }
      activity(
        3, next < 0 ? "Révision à l’oreille" : plan.lessons[next].title,
        "Reprends chaque passage difficile lentement."
      ) { course.begin(next) }
      activity(2, "Défi rythme", "Deux passages réguliers avant d’accélérer.") {
        course.tempoOpen = true
      }
      activity(
        3, "Appliquer sur un morceau",
        "Isole une mesure à 60 %, puis masque les notes."
      ) {
        if let last { model.applyLesson(plan.lessons[last]) } else { model.course(false) }
        model.pianoFree = false
        if model.guitar.enabled { model.guitar.toggle(for: model.riff) }
        model.selectBar(model.currentBar)
        model.update {
          $0.speed = 60
          $0.loop = true
        }
      }
      Text(
        "Un acquis correspond à deux rappels espacés réussis sans aide. Vérifie aussi le son et les gestes sur ton instrument."
      )
      .font(.label(12)).foregroundStyle(Color.dim).fixedSize(horizontal: false, vertical: true)
    }.padding(18).frame(width: 380)
  }
  private func activity(
    _ minutes: Int, _ title: String, _ tip: String, action: @escaping () -> Void
  ) -> some View {
    Button {
      showRoutine = false
      action()
    } label: {
      HStack {
        Text("\(minutes) min").font(.digits(13, .bold)).foregroundStyle(accent)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.label(14, .bold))
          Text(tip).font(.label(12)).foregroundStyle(Color.dim).fixedSize(
            horizontal: false, vertical: true)
        }
        Spacer()
        Image(systemName: "chevron.right").foregroundStyle(Color.dim)
      }.padding(10).surface(12, color: .raised)
    }.buttonStyle(Press())
  }

  private func shortcut(
    _ icon: String, _ title: String, _ detail: String, _ tint: Color, _ done: Bool,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: icon).font(.label(19, .bold)).foregroundStyle(tint)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.label(15, .bold))
          Text(detail).font(.label(12)).foregroundStyle(Color.dim).lineLimit(1).minimumScaleFactor(
            0.84)
        }
        Spacer(minLength: 0)
        Image(systemName: done ? "checkmark.circle.fill" : "chevron.right").foregroundStyle(tint)
      }.padding(15).surface(16, color: tint.opacity(0.09))
    }.buttonStyle(Press())
  }

  private func lesson(_ index: Int) -> some View {
    let id = plan.path[index]
    let item = plan.lessons[id]
    let completed = stats.completed.contains(id)
    let active = stats.unlocked(id)
    let saved = stats.saved[id]
    let dot = completed ? Color.mintTone : active ? accent : .raised
    let text = saved != nil ? "Reprendre" : completed ? "Rejouer" : "Commencer"
    return Button {
      course.begin(id)
    } label: {
      HStack(spacing: 13) {
        ZStack {
          if active && !completed {
            Circle().stroke(dot.opacity(0.26), lineWidth: 3).frame(width: 72, height: 72)
          }
          Circle().fill(dot.opacity(0.5)).offset(y: 5)
          Circle().fill(dot)
          Image(systemName: stats.clean?.contains(id) == true ? "star.fill" : completed ? "checkmark" : item.icon)
            .font(.system(size: 23, weight: .semibold)).foregroundStyle(active ? Color.base : .dim)
        }.frame(width: 58, height: 58)
          .offset(x: index % 2 == 0 ? -19 : 20).frame(width: 120)
        VStack(alignment: .leading, spacing: 5) {
          Text("LEÇON \(index+1-span.lowerBound)" + (saved.map { "  ·  \($0.solved)/\($0.size)" } ?? ""))
            .font(.digits(11, .semibold)).tracking(1).foregroundStyle(active ? accent : .dim)
          Text(item.title).font(.label(18, .bold)).foregroundStyle(
            active ? Color.ink : Color(0xC6C6D0)
          )
          .lineLimit(1).minimumScaleFactor(0.73)
          Text(item.detail).font(.label(13, .regular)).foregroundStyle(Color.dim).lineLimit(2)
        }
        Spacer(minLength: 2)
        if active {
          Text(text).font(.label(13, .semibold)).fixedSize().padding(.horizontal, 13).frame(
            height: 34
          )
          .foregroundStyle(completed ? Color.ink : Color.base)
          .background(completed ? Color.raised : accent, in: Capsule())
        } else {
          Image(systemName: "lock.fill").foregroundStyle(Color.dim).font(.label(14)).padding(
            .horizontal, 14)
        }
      }.contentShape(Rectangle()).padding(.trailing, 5)
    }.buttonStyle(Press(radius: 14, hover: 0.045, disabledOpacity: 1)).disabled(!active)
      .accessibilityLabel("Leçon \(index+1-span.lowerBound), \(item.title), \(active ? text : "verrouillée")")
      .help(active ? item.detail : "Termine la leçon \(index) pour débloquer celle-ci.")
  }

  private func daily(_ now: Date) -> some View {
    let today = stats.points(on: now)
    let streak = stats.streak(on: now)
    let goal = stats.goal
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Objectif du jour").font(.label(18, .bold))
        Spacer()
        Menu {
          ForEach(PracticeRules.goals, id: \.self) { amount in
            Button {
              course.goal(amount)
            } label: {
              Label("\(amount) XP par jour", systemImage: goal == amount ? "checkmark" : "target")
            }
          }
        } label: {
          Image(systemName: "slider.horizontal.3")
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(
          "Régler l’objectif")
      }
      HStack(spacing: 18) {
        ZStack {
          Circle().stroke(Color.raised, lineWidth: 9)
          Circle().trim(from: 0, to: min(1, Double(today) / Double(goal))).stroke(
            Color.mintTone, style: StrokeStyle(lineWidth: 9, lineCap: .round)
          ).rotationEffect(.degrees(-90))
          Image(systemName: today >= goal ? "checkmark" : "bolt.fill").font(
            .system(size: 28, weight: .bold)
          )
          .foregroundStyle(Color.mintTone)
        }.frame(width: 54, height: 54).padding(5)
        VStack(alignment: .leading, spacing: 6) {
          Text("\(today) / \(goal) XP").font(.system(size: 22, weight: .bold, design: .rounded))
          Text(today >= goal ? "Objectif atteint !" : "Encore \(goal-today) XP").font(.label(13))
            .foregroundStyle(Color.dim)
        }
      }
      HStack {
        ForEach(-6...0, id: \.self) { n in
          let day = Calendar.current.date(byAdding: .day, value: n, to: now)!
          let active = stats.points(on: day) > 0
          VStack(spacing: 7) {
            Text(
              ["D", "L", "M", "M", "J", "V", "S"][
                Calendar.current.component(.weekday, from: day) - 1]
            )
            .font(.label(11, .bold)).foregroundStyle(n == 0 ? Color.ink : Color.dim)
            Image(systemName: active ? "checkmark" : "minus").font(.label(11, .bold))
              .foregroundStyle(active ? Color.base : .dim).frame(width: 24, height: 24)
              .background(active ? Color.mintTone : Color.raised, in: Circle())
              .overlay(Circle().stroke(n == 0 ? Color.mintTone : .clear, lineWidth: 1))
          }.frame(maxWidth: .infinity)
        }
      }
      Divider()
      HStack {
        Label("\(streak) jour\(streak <= 1 ? "" : "s") de suite", systemImage: "flame.fill")
          .foregroundStyle(
            Color.peach)
        Spacer()
        Text("\(stats.xp) XP").foregroundStyle(Color.mintTone)
      }.font(.label(13, .bold))
    }.padding(16).surface(18)
  }

  private var review: some View {
    let due = stats.due.count + stats.scheduled(on: .now).count
    let ready = due > 0 || !stats.completed.isEmpty || stats.saved[-1] != nil
    let next = stats.memory?.values.map(\.next).min()
    return VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label("Mémoire", systemImage: "brain.head.profile").font(.label(17, .bold))
        Spacer()
        Text("\(stats.retained) acquis").foregroundStyle(Color.mintTone).font(.label(13, .bold))
          .help("Deux rappels réussis à distance, sans aide")
      }
      Text(
        due > 0
          ? "\(due) à revoir · erreurs et rappels du jour"
          : next.map {
            "Prochain rappel le "
              + $0.formatted(.dateTime.locale(Locale(identifier: "fr_FR")).day().month(.wide))
          }
            ?? (ready
              ? "Révise sans les indications." : "Après une leçon, rejoue les notes de mémoire.")
      )
      .font(.label(13)).foregroundStyle(Color.dim).lineLimit(2)
      if ready {
        Button {
          course.begin(-1)
        } label: {
          Text(stats.saved[-1] == nil ? "Réviser  ·  +5 XP" : "Reprendre la révision").frame(
            maxWidth: .infinity
          ).actionLabel()
        }.buttonStyle(Press())
      }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(16).surface(18)
  }
}
