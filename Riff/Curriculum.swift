import Foundation

struct Drill: Encodable {
  let title: String
  let tip: String
  let answers: [String]  // First is the key, display order is randomized for each attempt.
  let notes: [Tone]
  var keys: [Int]?  // Absolute MIDI, no dependency on guitar fingerings.
  var fingers: String?
  var together: Bool?
  var readStaff: Bool?
  var alternatives: [Drill]?
  func variant(_ index: Int?) -> Drill {
    guard let index, index > 0, let alternatives, index <= alternatives.count else { return self }
    return alternatives[index - 1]
  }
  var pitches: [Int] { keys ?? notes.map(\.midi) }
  var play: Bool { answers.isEmpty }
  var byEar: Bool { !play && !pitches.isEmpty }
  var category: String { play ? "À toi de jouer" : byEar ? "À l’oreille" : "Repères" }
  static func ask(_ title: String, _ correct: String, _ a: String, _ b: String, _ tip: String)
    -> Drill
  {
    Drill(title: title, tip: tip, answers: [correct, a, b], notes: [])
  }
  static func hear(
    _ tones: [Tone], _ title: String, _ correct: String, _ a: String, _ b: String, _ tip: String
  )
    -> Drill
  {
    Drill(title: title, tip: tip, answers: [correct, a, b], notes: tones)
  }
  static func find(_ title: String, _ tones: [Tone], _ tip: String) -> Drill {
    Drill(title: title, tip: tip, answers: [], notes: tones)
  }
}

struct StudyLesson {
  let title: String
  let detail: String
  let icon: String
  let drills: [Drill]
  let song: RiffData?
  let bar: Int
  init(
    _ title: String, _ detail: String, _ icon: String, _ drills: [Drill], song: RiffData? = nil,
    bar: Int = 0
  ) {
    self.title = title
    self.detail = detail
    self.icon = icon
    self.drills = drills
    self.song = song
    self.bar = bar
  }
}

enum Curriculum {
  static let chapters = ["Prendre ses repères", "Faire sonner les accords", "Jouer des études"]
  static let pathCount = 12
  static let all: [StudyLesson] = {
    func t(_ s: Int, _ f: Int = 0) -> Tone { Tone(string: s, fret: f) }
    let low = t(5)
    let high = t(0)
    let a = t(4)
    let d = t(3)
    let g = t(2)
    let b = t(1)
    func study(_ index: Int, _ detail: String, _ tip: String, _ check: Drill) -> StudyLesson {
      let item = RiffData.lessons[index]
      let notes = item.hits.map(\.tone)
      return StudyLesson(item.title, detail, "music.note.list", [
        .find("Première mesure", Array(notes.prefix(4)), tip),
        check,
        .find("Deuxième mesure", Array(notes.suffix(4)), tip),
        .find("Enchaîne les deux mesures", notes, "Compte quatre temps par mesure. " + tip),
      ], song: item)
    }
    let em = ChordShape.open[0].notes(.standard)
    let am = ChordShape.open[4].notes(.standard)
    let fifths = ChordShape.power.map { $0.notes(.standard) }
    return [
      StudyLesson(
        "Tes premières cordes", "Distinguer les deux mi et jouer à vide", "guitars",
        [
          .find(
            "Fais sonner le mi grave", [low],
            "Le mi grave est la corde la plus épaisse. Sur le manche, elle est en bas. La colonne 0 la fait sonner à vide."
          ),
          .ask(
            "Que veut dire le chiffre 0 ?", "Jouer à vide", "Étouffer la corde", "Faire une pause",
            "À vide, tu pinces la corde sans appuyer sur une case."),
          .find(
            "Passe du grave à l’aigu", [low, high],
            "Les deux mi sont aux extrémités du manche, à deux octaves d’écart."),
          .hear(
            [high, low], "Quel mi entends-tu en premier ?", "Le mi aigu", "Le mi grave",
            "Deux fois le même", "La première note est plus haute. C’est le mi de la corde fine."),
        ]),
      StudyLesson(
        "Les six cordes", "Retrouver chaque corde sans compter", "music.note.list",
        [
          .find(
            "Pince les trois cordes graves", [low, a, d],
            "Du grave à l’aigu, les trois premières cordes sont mi, la et ré."),
          .ask(
            "Quelle corde est juste au-dessus du ré sur le dessin ?", "Sol", "Si", "La",
            "Les cordes vont de mi à la, ré, sol, si puis mi aigu en montant sur le dessin."),
          .find(
            "Remonte les trois cordes fines", [g, b, high],
            "Sur le manche, G désigne sol, B désigne si et e le mi aigu."),
          .find(
            "Traverse les six cordes à vide", [low, a, d, g, b, high],
            "Pars du bas et fais sonner une seule corde à la fois."),
        ]),
      StudyLesson(
        "Lire les cases", "Monter et descendre par demi-tons", "arrow.left.and.right",
        [
          .ask(
            "D’une case vers la droite, la note…", "Monte d’un demi-ton", "Baisse d’un ton",
            "Reste identique",
            "Une case vers le corps de la guitare fait monter la note d’un demi-ton."),
          .find(
            "Joue mi, fa, puis fa dièse", [low, t(5, 1), t(5, 2)],
            "Utilise la même corde. La première case donne fa, la deuxième fa dièse."),
          .hear(
            [t(1, 7), t(1, 3)], "Dans quel sens va la mélodie ?", "Elle descend", "Elle monte",
            "Elle reste stable", "La deuxième note est quatre demi-tons plus bas que la première."),
          .find(
            "Joue deux fois la même hauteur", [t(5, 5), a],
            "Le mi grave à la case 5 a la même hauteur que la corde de la à vide."),
        ]),
      StudyLesson(
        "À l’oreille", "Reconnaître le sens d’une mélodie", "ear",
        [
          .hear(
            [g, b, high], "Que font les trois notes ?", "Elles montent", "Elles descendent",
            "Elles se répètent", "Le son devient de plus en plus aigu."),
          .hear(
            [a, t(4, 3), a], "Où est la note la plus aiguë ?", "Au milieu", "Au début", "À la fin",
            "Le do de la case 3 est plus aigu que les deux la à vide."),
          .find(
            "Joue le même aller-retour", [a, t(4, 3), a],
            "Garde la main sur la corde de la et relâche le doigt après la case 3."),
          .hear(
            [t(2, 4), b], "Compare la hauteur des deux sons", "Même hauteur",
            "Le second est plus haut",
            "Le second est plus bas", "Le sol en case 4 et le si à vide produisent le même si."),
        ]),
      StudyLesson(
        "Deux accords mineurs", "Décomposer Em et Am corde par corde", "square.stack.3d.up",
        [
          .ask(
            "Dans Em, que signifie le petit m ?", "Mineur", "Majeur", "Muet",
            "E correspond à mi et m à mineur. Em se lit mi mineur."),
          .find(
            "Décompose Em du grave à l’aigu", em,
            "Joue 0 2 2 0 0 0. Seules les cordes de la et de ré sont frettées."),
          .ask(
            "Sur le diagramme × 0 2 2 1 0, quelle corde éviter ?", "Mi grave", "Mi aigu", "La",
            "On lit ce diagramme du grave vers l’aigu. La croix indique une corde muette."),
          .find(
            "Décompose Am en partant du la", am,
            "Le la mineur commence sur le la à vide. Laisse la corde de mi grave silencieuse."),
        ]),
      StudyLesson(
        "Les power chords", "Trouver la fondamentale, la quinte et l’octave", "bolt.fill",
        [
          .find(
            "Construis un F5", fifths[1],
            "Sur les trois cordes graves, joue les cases 1, 3 et 3. La première note donne le nom de l’accord."
          ),
          .ask(
            "Dans F5, quelle note est la fondamentale ?", "Fa", "Do", "Sol",
            "La lettre F désigne fa. La quinte de fa est do."),
          .find(
            "Décale la forme pour jouer B♭5", fifths[4],
            "Reprends la forme 1, 3, 3 en partant de la corde de la."),
          .hear(
            [fifths[1][0], fifths[1][2]], "Quel intervalle sépare ces deux fa ?", "Une octave",
            "Un demi-ton", "Une seconde", "Le fa de la corde de ré sonne douze demi-tons plus haut."
          ),
        ]),
      study(0, "Coordonner quatre doigts", "Un doigt par case, sans déplacer la main.",
        .ask("De la case 1 à la case 4, combien de demi-tons ?", "Trois", "Quatre", "Deux",
             "Chaque passage à la case voisine vaut un demi-ton.")),
      study(1, "Changer de registre", "Saute une corde et avance de deux cases.",
        .hear([low,t(3,2)], "Quel intervalle sépare les deux mi ?", "Une octave", "Un ton", "Une tierce",
              "Une octave contient douze demi-tons.")),
      study(2, "Faire résonner les notes d’un accord", "Maintiens les deux doigts sur la case 2.",
        .ask("Quelle note rend cet accord mineur ?", "Sol", "Si", "Mi",
             "Le sol est une tierce mineure au-dessus du mi.")),
      study(3, "Guider un doigt le long de la corde", "Glisse entre les notes de chaque paire sur ta guitare.",
        .hear([t(2,2), t(2,4)], "Quel est le sens du mouvement ?", "Ascendant", "Descendant", "Stable",
              "La case 4 sonne un ton plus haut que la case 2.")),
      study(4, "Jouer une octave de do à do", "Repère les demi-tons entre mi et fa, puis si et do.",
        .ask("Quelle note vient après mi dans cette gamme ?", "Fa", "Fa dièse", "Sol",
             "La gamme de do majeur ne comporte ni dièse ni bémol.")),
      study(5, "Redescendre sans accélérer", "Prépare chaque changement de corde un temps en avance.",
        .hear([t(1,1),b], "De combien descend la première note ?", "Un demi-ton", "Un ton", "Deux tons",
              "Tu passes de do à si sur la même corde.")),
      StudyLesson(
        "Acoustique · Premier arpège", "Pouce, index, majeur et annulaire",
        "hand.raised.fingers.spread",
        [
          .ask(
            "Pour cet arpège aux doigts, qui joue la basse ?", "Le pouce", "L’annulaire",
            "L’auriculaire",
            "Avec la main qui pince, réserve le pouce aux trois cordes graves et pose l’index sur le sol."
          ),
          .find(
            "Alterne basse et cordes fines", [a, g, b, high],
            "Joue le la avec le pouce, puis sol, si et mi avec l’index, le majeur et l’annulaire."),
          .hear(
            [a, high, b, g], "Après la basse, les trois notes…", "Descendent", "Montent",
            "Sont identiques",
            "Sur les cordes fines, tu entends le mi, puis le si, puis le sol."),
          .find(
            "Joue un arpège de la mineur", [a, t(2, 2), t(1, 1), high, t(1, 1), t(2, 2)],
            "Joue près de la rosace, avec une attaque régulière. Sur ta guitare, laisse résonner les notes entre elles."
          ),
        ]),
      StudyLesson(
        "Électrique · Attaque et silences", "Médiator, cordes muettes et gain", "bolt.fill",
        [
          .ask(
            "Quel son facilite le contrôle des bruits de corde ?", "Clair, peu de gain",
            "Fuzz au maximum",
            "Écho très long",
            "Commence en son clair sur ton ampli. Ajoute la saturation quand les arrêts sont nets."
          ),
          .find(
            "Joue quatre coups en aller-retour", [low, low, low, low],
            "Alterne bas et haut au médiator. Au micro, coupe brièvement le son entre les attaques."
          ),
          .ask(
            "Où poser la tranche de la main pour étouffer légèrement ?", "Près du chevalet",
            "Sur la tête",
            "Sous les cordes",
            "Pose doucement la tranche de la main qui tient le médiator sur les cordes, près du chevalet."
          ),
          .find(
            "Déplace la forme de E5 à G5", [low, t(4, 2), t(3, 2), t(5, 3), t(4, 5), t(3, 5)],
            "Après l’arpège, passe en jeu libre et essaie les deux accords en Crunch. Garde les cordes aiguës silencieuses."
          ),
        ]),
    ]
  }()
  static func ids(_ lesson: Int) -> [Int] { all[lesson].drills.indices.map { lesson * 10 + $0 } }
  static func drill(_ id: Int) -> Drill { all[id / 10].drills[id % 10] }
  static func valid(_ id: Int) -> Bool {
    id >= 0 && all.indices.contains(id / 10) && all[id / 10].drills.indices.contains(id % 10)
  }
}
