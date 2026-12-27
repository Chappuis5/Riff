import Foundation

enum StudyInstrument: String, Codable, CaseIterable {
  case electric, acoustic, piano
  var name: String {
    switch self {
    case .electric: "Électrique"
    case .acoustic: "Acoustique"
    case .piano: "Piano"
    }
  }
  var symbol: String {
    switch self {
    case .electric: "bolt.fill"
    case .acoustic: "guitars"
    case .piano: "pianokeys"
    }
  }
  var plan: StudyPlan {
    switch self {
    case .electric: .electric
    case .acoustic: .acoustic
    case .piano: .piano
    }
  }
}

struct StudyPlan {
  // Lesson IDs stay stable. The workshop is outside the numbered path.
  static let levelNames = ["Fondations", "Intermédiaire", "Avancé", "Expert"]
  static let levelStarts = [0, 16, 24, 32]
  let chapters: [String]
  let path: [Int]
  let lessons: [StudyLesson]
  let workshop: Int
  static let electric = guitar(.electric)
  static let acoustic = guitar(.acoustic)
  static let piano = StudyPlan(
    chapters: [
      "Le clavier et les doigts", "Jouer des deux mains", "Lire et harmoniser", "Vers les morceaux",
    ],
    path: Array(0..<16), lessons: PianoCourse.lessons, workshop: 16).extended(for: .piano)

  // Keep v2 guitar identifiers stable when inserting the new technique chapter.
  private static func guitar(_ instrument: StudyInstrument) -> StudyPlan {
    var chapters = Curriculum.chapters
    let acoustic = instrument == .acoustic
    chapters.insert(acoustic ? "Jouer aux doigts" : "Maîtriser le médiator", at: 1)
    return StudyPlan(
      chapters: chapters, path: [0, 1, 2, 3, 14, 15, 16, 17, 4, 5, 6, 7, 8, 9, 10, 11],
      lessons: Curriculum.all + (acoustic ? nylon : electricGuitar), workshop: acoustic ? 12 : 13).extended(for: instrument)
  }
  private func extended(for instrument: StudyInstrument) -> StudyPlan {
    let extra = AdvancedCourse.lessons(instrument)
    return StudyPlan(chapters: chapters + AdvancedCourse.chapters(instrument),
                     path: path + Array(lessons.count..<(lessons.count + extra.count)),
                     lessons: lessons + extra, workshop: workshop)
  }
  func level(at position: Int) -> Int {
    Self.levelStarts.lastIndex(where: { $0 <= position }) ?? 0
  }
  func range(_ level: Int) -> Range<Int> {
    let i = Self.levelNames.indices.contains(level) ? level : 0
    return Self.levelStarts[i]..<(i + 1 == Self.levelNames.count ? path.count : Self.levelStarts[i + 1])
  }
  func ids(_ lesson: Int) -> [Int] { lessons[lesson].drills.indices.map { lesson * 10 + $0 } }
  func valid(_ id: Int) -> Bool {
    id >= 0 && lessons.indices.contains(id / 10)
      && lessons[id / 10].drills.indices.contains(id % 10)
  }
  func drill(_ id: Int) -> Drill { lessons[id / 10].drills[id % 10] }
  func prerequisite(_ lesson: Int) -> Int? {
    guard let i = path.firstIndex(of: lesson), i > 0 else { return nil }
    return i >= Self.levelStarts[1] ? nil : path[i - 1]
  }

  private static func t(_ string: Int, _ fret: Int = 0) -> Tone { Tone(string: string, fret: fret) }
  private static let nylon: [StudyLesson] = {
    let E = t(5)
    let A = t(4)
    let D = t(3)
    let G = t(2)
    let B = t(1)
    let e = t(0)
    return [
      StudyLesson(
        "Le pouce et la basse", "Viser mi, la et ré sans regarder la main", "hand.point.down.fill",
        [
          .find(
            "Pouce seul · mi puis la", [E, A],
            "Laisse le pouce dépasser légèrement devant l’index. Attaque chaque corde séparément."),
          .find(
            "Traverse les trois basses et reviens", [E, A, D, A, E],
            "Garde la main au-dessus de la rosace. Seul le pouce se déplace."),
          .hear(
            [D, A, E], "Dans quel sens vont les basses ?", "Vers le grave", "Vers l’aigu",
            "Sur place", "Ré, la puis mi vont vers la corde la plus épaisse."),
          .find(
            "Alterner la et ré quatre fois", [A, D, A, D],
            "Compte quatre pulsations, à volume constant. Laisse la main détendue."),
        ]),
      StudyLesson(
        "Les trois doigts", "Associer index, majeur et annulaire aux aigus",
        "hand.raised.fingers.spread",
        [
          .ask(
            "Dans le doigté p i m a, quelle lettre indique le majeur ?", "m", "i", "a",
            "p indique le pouce, i l’index, m le majeur et a l’annulaire."),
          .find(
            "Index puis majeur", [G, B, G, B],
            "L’index joue sol et le majeur joue si. Fléchis chaque doigt vers la paume."),
          .find(
            "Ajoute l’annulaire sur le mi aigu", [G, B, e, B, G],
            "Garde les trois doigts proches de leurs cordes pour faciliter le retour."),
          .find(
            "Réunis les deux mains sur un do", [t(4, 3), G, t(1, 1), e],
            "Doigté p i m a. Vérifie que le doigt sur le si laisse vibrer le mi aigu."),
        ]),
      StudyLesson(
        "Basse alternée", "Garder le pouce régulier sous les aigus", "arrow.up.arrow.down",
        [
          .find(
            "Place le pouce sur les temps 1 et 3", [E, G, D, B],
            "Compte 1, 2, 3, 4. Le pouce joue mi et ré, l’index puis le majeur répondent."),
          .ask(
            "Que garder régulier quand la mélodie change ?", "La basse", "Le volume maximal",
            "Le même doigt sur toutes les cordes",
            "Le pouce sert de repère de pulsation aux autres doigts."),
          .find(
            "Basse alternée sur mi mineur", [E, G, t(3, 2), B, E, e],
            "Garde la deuxième case du ré enfoncée. Le pouce revient au mi sur la cinquième note."),
          .find(
            "Basse alternée sur la mineur", [A, t(2, 2), t(3, 2), t(1, 1)],
            "Pose le la mineur avant de commencer. Vérifie les quatre sons individuellement."),
        ]),
      StudyLesson(
        "Changer d’accord", "Passer de Em à Am sans interrompre le geste", "arrow.left.arrow.right",
        [
          .find(
            "Mi mineur · basse puis deux aigus", [E, G, B],
            "Prépare les deux doigts de Em. Repère les cordes à vide dans les aigus."),
          .find(
            "La mineur · même mouvement", [A, t(2, 2), t(1, 1)],
            "Le pouce change de basse. L’index et le majeur gardent leurs cordes."),
          .find(
            "Enchaîne les deux arpèges", [E, G, B, A, t(2, 2), t(1, 1)],
            "Prépare la main gauche pendant la dernière corde à vide de Em."),
          .find(
            "Reviens de Am vers Em", [A, t(2, 2), t(1, 1), E, G, B],
            "Sur ta guitare, fais ensuite une minute d’allers-retours. Compte uniquement les changements nets."
          ),
        ]),
    ]
  }()
  private static let electricGuitar: [StudyLesson] = {
    let E = t(5)
    let A = t(4)
    let D = t(3)
    return [
      StudyLesson(
        "Aller et retour", "Alterner les coups de médiator sur une corde", "arrow.up.arrow.down",
        [
          .find(
            "Deux allers-retours sur le la", [A, A, A, A],
            "Sur ta guitare, joue bas, haut, bas, haut. Laisse dépasser peu de pointe."),
          .ask(
            "Après bas, haut, bas, dans quel sens repartir ?", "Vers le haut", "Vers le bas",
            "Dans les deux sens", "Garde un mouvement court et continu, sans serrer le médiator."),
          .find(
            "Aller à vide, retour en case 2", [A, t(4, 2), A, t(4, 2)],
            "Frette juste avant le retour, sans accélérer sur la note à vide."),
          .find(
            "Quatre cases sur une corde", [t(4, 2), t(4, 3), t(4, 4), t(4, 5)],
            "Un doigt par case, de l’index à l’auriculaire. Commence en son clair."),
        ]),
      StudyLesson(
        "Sauter une corde", "Viser la corde et contrôler les résonances", "arrow.turn.right.up",
        [
          .find(
            "Mi et la en alternance", [E, A, E, A],
            "Réduis l’amplitude du geste pour éviter les cordes voisines."),
          .find(
            "Saute le la pour atteindre le ré", [E, D, E, D],
            "Regarde le ré avant de partir du mi. Pose la paume sur les basses inutilisées."),
          .hear(
            [E, D], "Entends-tu un mouvement vers l’aigu ?", "Oui", "Non, vers le grave",
            "Même note", "Ré à vide est dix demi-tons plus haut que mi grave."),
          .find(
            "Même case sur deux cordes éloignées", [t(5, 3), t(3, 3), t(5, 3), t(3, 3)],
            "Relâche juste assez la première corde pour l’arrêter avant le saut."),
        ]),
      StudyLesson(
        "Arrêts nets", "Contrôler le son entre deux attaques", "speaker.slash.fill",
        [
          .ask(
            "Pour un palm mute léger, où pose-t-on la paume ?", "Près du chevalet",
            "Au milieu de la corde", "Au sillet de tête",
            "Avance légèrement la tranche de la main sur les cordes jusqu’au son recherché."),
          .find(
            "Trois mi courts puis un mi tenu", [E, E, E, E],
            "Joue les trois premières notes très courtes et laisse vibrer la dernière. Écoute la différence."
          ),
          .find(
            "Arrête les cordes frettées", [t(5, 3), t(5, 3), t(4, 3), t(4, 3)],
            "Garde le contact avec la corde en relâchant la pression entre les attaques."),
          .ask(
            "Que vérifier avant d’augmenter le gain ?", "Le silence entre les attaques",
            "La longueur du délai", "Le volume du Mac",
            "Essaie ensuite un léger crunch sur ton ampli pour repérer les résonances."),
        ]),
      StudyLesson(
        "Jouer lié", "Glissés, hammer-ons et pull-offs", "arrow.right.to.line",
        [
          .find(
            "Glisse de la case 3 à la case 5", [t(4, 3), t(4, 5)],
            "Sur la guitare, attaque la première note puis glisse sans lever le doigt. Ici, indique les deux cases."
          ),
          .ask(
            "Que fait la main sur le manche pour un hammer-on ?", "Elle frappe la case suivante",
            "Elle gratte toutes les cordes", "Elle étouffe la note",
            "Pose le doigt d’un geste précis juste derrière la frette, sans deuxième coup de médiator."
          ),
          .find(
            "Monte puis reviens en pull-off", [t(3, 5), t(3, 7), t(3, 5)],
            "Garde l’index en case 5. En retirant l’annulaire, effleure la corde pour relancer le son."
          ),
          .find(
            "Même geste sur deux cordes", [t(4, 5), t(4, 7), t(4, 5), t(3, 5), t(3, 7), t(3, 5)],
            "Compare le volume des trois notes sur chaque corde. La correction automatique vérifie les hauteurs."
          ),
        ]),
    ]
  }()
}
