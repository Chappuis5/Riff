import Foundation

/// Technical studies. Guitar positions use string number (1 = high E) × 100 + fret.
/// Piano keys use MIDI pitch. Both interfaces consume the same generated drills.
enum AdvancedCourse {
  struct Study {
    let title: String
    let cue: String
    let a: [Int]
    let b: [Int]
    let chord: Bool
    init(_ title: String, _ cue: String, _ a: [Int], _ b: [Int], chord: Bool = false) {
      self.title = title
      self.cue = cue
      self.a = a
      self.b = b
      self.chord = chord
    }
  }

  static func chapters(_ instrument: StudyInstrument) -> [String] {
    switch instrument {
    case .acoustic:
      ["Basse et mélodie", "Accords mobiles", "Indépendance des voix", "Couleurs harmoniques",
       "Contrepoint aux doigts", "Voicings étendus"]
    case .electric:
      ["Précision du médiator", "Déplacements du manche", "Sauts et articulations", "Modes et arpèges",
       "Subdivisions et démanchés", "Tensions et résolution"]
    case .piano:
      ["Doigtés et intervalles", "Renversements", "Indépendance des mains", "Accords de septième",
       "Conduite des voix", "Harmonie moderne"]
    }
  }

  private static let intervals = [
    "Unisson", "Seconde mineure", "Seconde majeure", "Tierce mineure", "Tierce majeure",
    "Quarte juste", "Triton", "Quinte juste", "Sixte mineure", "Sixte majeure",
    "Septième mineure", "Septième majeure", "Octave",
  ]

  static func lessons(_ instrument: StudyInstrument) -> [StudyLesson] {
    let keyboard = instrument == .piano
    let studies = keyboard ? piano : instrument == .electric ? electric : acoustic
    func positions(_ line: [Int]) -> [Tone] {
      keyboard ? [] : line.map { Tone(string: $0 / 100 - 1, fret: $0 % 100) }
    }
    func pitches(_ line: [Int]) -> [Int] {
      keyboard ? line : positions(line).map(\.midi)
    }
    return studies.enumerated().map { index, study in
      func play(_ label: String, _ line: [Int], _ cue: String, together: Bool = false) -> Drill {
        Drill(title: label, tip: cue, answers: [], notes: positions(line),
              keys: keyboard ? line : nil,
              fingers: keyboard ? (together ? "Accord" : "Clavier · deux octaves") : nil,
              together: together ? true : nil)
      }
      // Choose a non-unison interval from the actual positions. Use close distractors.
      let candidates = study.a + study.b
      let notes = pitches(candidates)
      let pairs = notes.indices.flatMap { i in
        notes.indices.compactMap { j -> [Int]? in
          let d = abs(notes[i] - notes[j])
          return i < j && (1...12).contains(d) ? [i,j] : nil
        }
      }
      var earDrills = [Drill]()
      var seen = Set<Int>()
      for offset in pairs.indices {
        let pair = pairs[(index * 7 + 1 + offset) % pairs.count]
        let distance = abs(notes[pair[0]] - notes[pair[1]])
        guard seen.insert(distance).inserted else { continue }
        let ear = pair.map { candidates[$0] }
        let choices = [distance, distance == 1 ? 3 : distance-1, distance == 12 ? 10 : distance+1]
        earDrills.append(Drill(
          title: "Quel intervalle sépare ces deux notes ?",
          tip: "L’écart est de \(distance) demi-ton\(distance == 1 ? "" : "s"). Chante la deuxième note puis vérifie-la.",
          answers: choices.map { intervals[$0] }, notes: positions(ear), keys: keyboard ? ear : nil))
        if earDrills.count == 6 { break }
      }
      var listen = earDrills.removeFirst()
      if !earDrills.isEmpty { listen.alternatives = earDrills }

      // Each new attempt changes key. Stay inside the visible keyboard or the same strings.
      let shifts = [2, -2, 1, -1, 3, -3, 5, -5, 4, -4, 6, -6, 7, -7, 8, -8, 9, -9, 10, -10, 11, -11]
      var trials = [Drill]()
      for shift in shifts where study.b.allSatisfy({
        keyboard ? (48...72).contains($0 + shift) : (0...12).contains($0 % 100 + shift)
      }) {
        let rule = "Transposition de \(shift > 0 ? "+" : "")\(shift) demi-ton\(abs(shift) == 1 ? "" : "s")"
        trials.append(play("À l’oreille · " + study.title, study.b.map { $0 + shift },
                           rule + ". Compare avec la variante, puis rejoue-la sans les repères."))
      }
      if trials.count < 2 {
        trials.append(play("À l’oreille · " + study.title, study.b.reversed(),
                           "Ordre inversé. Pars de la dernière note de la variante."))
      }
      var trial = trials.removeFirst()
      if !trials.isEmpty { trial.alternatives = trials }
      return StudyLesson(study.title, study.cue, keyboard ? "pianokeys" : "guitars", [
        play("Mise en place · " + study.title, study.a, study.cue),
        listen,
        play(study.chord ? "Plaque l’accord" : "Variante · " + study.title, study.b, study.cue, together: study.chord),
        trial,
      ])
    }
  }

  static let acoustic: [Study] = [
    // Independent thumb, changing bass and finger assignment.
    Study("Basse alternée", "Alterne mi et si au pouce. Garde index et majeur sur sol et si.",
          [600,300,502,200,600,300,502,200], [502,200,600,300,502,100,600,200]),
    Study("Mélodie sur pédale", "Maintiens la basse de la. Fais ressortir chaque note de la chanterelle.",
          [500,100,500,101,500,103], [500,105,500,103,500,101,500,100]),
    Study("Pouce en mouvement", "Laisse résonner les deux cordes aiguës pendant la descente de basse.",
          [503,200,502,100,500,200,603,100], [505,100,503,200,502,100,500,200]),
    Study("Roulement à trois doigts", "Répète la note aiguë avec annulaire, majeur puis index. Garde le pouce discret.",
          [600,100,100,100,502,100,100,100], [500,105,105,105,402,105,105,105]),
    // Inversions and movable shapes.
    Study("Barré partiel", "Barre les deux cordes fines avec l’index. Vérifie chaque note séparément.",
          [302,201,101,201,302,101], [304,203,103,203,304,103]),
    Study("Triades de do", "Repère la même triade sur les trois cordes aiguës et change de renversement.",
          [300,201,100,201,300], [305,205,103,205,305]),
    Study("Sixtes parallèles", "Forme les deux notes ensemble, puis pince-les séparément. Évite la corde intermédiaire.",
          [300,100,302,101,304,103], [305,105,307,107,309,108]),
    Study("Basses inversées", "Joue do majeur avec mi puis sol à la basse. Prépare la position avant l’attaque.",
          [600,503,402,300,201,100], [603,503,402,300,201,100]),
    // Voice work.
    Study("Pouce et contretemps", "Travaille en croches. Le pouce joue sur les temps et les doigts répondent entre les clics.",
          [600,302,502,201,600,100,502,201], [500,105,402,203,500,201,402,200]),
    Study("Mouvement contraire", "La voix basse monte pendant que l’aigu descend. Équilibre les deux lignes.",
          [500,107,502,105,503,103,505,101], [505,101,503,103,502,105,500,107]),
    Study("Cordes croisées", "Cherche deux fois la même hauteur sur des cordes voisines. Laisse la première vibrer.",
          [205,100,207,102,208,103], [304,200,305,201,307,203]),
    Study("Voix intérieure", "Maintiens la basse et le sommet de l’accord. Déplace seulement la voix du milieu.",
          [503,402,100,503,403,100], [503,405,100,503,403,100,402,100]),
    Study("Septième majeure", "Dans do majeur septième, écoute le si naturel tout près du do supérieur.",
          [503,402,300,200,100], [503,405,304,205,304,405]),
    Study("Neuvième ajoutée", "Sur un do majeur, distingue le ré de la tierce mi. Prolonge les résonances.",
          [503,402,300,203,100], [503,405,307,205,103,205]),
    Study("Accord suspendu", "Sur ré, résous la quarte sol sur la tierce fa dièse sans relâcher les autres doigts.",
          [400,302,203,103,102], [400,103,203,302,102,203,302]),
    Study("Basse de passage", "Conserve la note aiguë. Fais progresser la basse par demi-tons sans la couvrir.",
          [603,103,604,103,605,103,606,103], [507,105,506,105,505,105,504,105]),
    // Concert studies: independence must also be checked on the instrument.
    Study("Canon à deux voix", "La voix du haut reprend le dessin grave une octave plus haut, avec un temps de retard.",
          [503,505,201,507,203,508,205,206], [505,507,203,508,205,510,206,208]),
    Study("Deux voix en dixièmes", "Pince pouce et annulaire ensemble après avoir contrôlé chaque hauteur séparément.",
          [503,100,505,101,507,103,508,105], [508,105,507,103,505,101,503,100]),
    Study("Hémioles aux doigts", "Compte six croches. Accentue d’abord deux groupes de trois, puis trois groupes de deux.",
          [500,302,201,402,302,201], [500,201,402,201,500,201]),
    Study("Trémolo et ligne grave", "Garde trois attaques aiguës régulières entre les déplacements chromatiques du pouce.",
          [503,103,103,103,502,103,103,103], [502,105,105,105,501,105,105,105]),
    Study("Voicing sans quinte", "Décompose do neuf en do, mi, si bémol puis ré. Garde la tierce et la septième audibles.",
          [503,402,303,203], [503,203,303,402,503,303,203,402]),
    Study("Accords en quartes", "Empile des quartes justes. Compense le changement d’accordage entre sol et si.",
          [505,405,305,206,106], [507,407,307,208,108,208,307,407]),
    Study("Résolution du triton", "Sur sol septième, fais descendre fa vers mi et monter si vers do. Isole chaque voix.",
          [603,403,200,402,201], [403,200,201,402,503,201,100]),
    Study("Note commune au sommet", "Garde le mi aigu pendant les changements de basse. Évite les ruptures entre positions.",
          [503,402,200,100,500,402,201,100], [401,302,203,100,402,300,200,100]),
  ]

  static let electric: [Study] = [
    Study("Aller-retour strict", "Alterne bas et haut sans réinitialiser le médiator au changement de corde.",
          [605,607,608,505,507,508], [505,507,508,405,407,409]),
    Study("Palm mute dosé", "Garde la tranche de la main au chevalet. Alterne deux attaques sourdes et deux ouvertes.",
          [600,600,600,600,603,603,603,603], [605,605,605,605,607,607,607,607]),
    Study("Legato par trois", "Une seule attaque au médiator par groupe. Égalise les hammer-ons et les pull-offs.",
          [305,307,309,309,307,305], [205,206,208,208,206,205]),
    Study("Pivots de corde", "Reviens au pivot de la corde de ré. Réduis le mouvement du médiator.",
          [407,305,407,307,407,309], [407,505,407,507,407,508]),
    Study("Pentatonique mineure", "Identifie les la en position V. Change de corde avec deux notes par corde.",
          [605,608,505,507,405,407,305,307], [305,307,205,208,105,108]),
    Study("Relier deux positions", "Déplace la main sur le glissé. Repose le pouce avant le saut suivant.",
          [305,307,309,208,210,108], [108,110,112,210,208,309,307]),
    Study("Octaves étouffées", "Effleure la corde intermédiaire avec l’index. Sur la guitare, fais sonner ensuite les paires.",
          [605,407,607,409,608,410], [405,208,407,210,409,212]),
    Study("Triades sur le manche", "Suis do, mi et sol à travers les renversements. Nomme la note la plus basse.",
          [300,201,100,305,205,103], [305,205,103,309,208,108]),
    Study("Saut d’une corde", "Laisse le poignet guider le saut. Coupe la corde quittée avant de jouer la suivante.",
          [605,405,607,407,608,409], [505,305,507,307,508,309]),
    Study("Attaque hybride", "Joue la note basse au médiator, puis utilise majeur et annulaire sur les aigus.",
          [505,307,207,505,307,207], [507,309,208,507,208,309]),
    Study("Balayage en triades", "Enchaîne trois cordes dans le même sens. Relâche chaque doigt dès la note suivante.",
          [405,305,205,205,305,405], [407,307,207,207,307,407]),
    Study("Demi-ton et ton", "Joue les cibles frettées, puis retrouve-les par un bend. Compare la justesse à l’oreille.",
          [207,208,207,209], [308,309,308,310]),
    Study("Ré dorien", "Entends le si naturel, sixte majeure du mode. Compare-le au si bémol du mineur naturel.",
          [505,507,508,405,407,409,305,307], [505,507,508,405,407,408,305,307]),
    Study("Sol mixolydien", "Repère la septième mineure fa avant le sol aigu, puis reviens par tierces.",
          [603,605,502,503,505,402,403,405], [405,402,403,505,402,503,505,502]),
    Study("La mineur harmonique", "Fais entendre le saut de fa à sol dièse, puis la résolution sur la.",
          [605,607,608,505,507,508,406,407], [407,406,508,507,505,508,406,407]),
    Study("Arpège diminué", "Répète des tierces mineures. Déplace la forme de trois cases et compare les notes communes.",
          [602,605,503,506,404], [605,608,506,509,407]),
    Study("Groupes de cinq", "Répète cinq attaques dans un temps. Travaille ensuite les quintolets au métronome.",
          [305,307,309,307,305], [208,205,307,205,208]),
    Study("Trois sur quatre", "Joue des doubles croches en accentuant toutes les trois attaques. Le premier accent se décale.",
          [405,407,409,305,307,309,205,207], [407,409,305,307,309,205,207,208]),
    Study("Saut de deux cordes", "Étouffe les deux cordes traversées. Utilise un aller-retour continu même dans la descente.",
          [605,305,608,307,605,309], [505,205,507,208,508,210,507,208]),
    Study("Démanché en octaves", "Glisse les deux doigts en bloc. Étouffe la corde médiane et contrôle chaque arrivée.",
          [603,405,605,407,608,410,610,412], [503,305,507,309,505,307,508,310]),
    Study("Dominante altérée", "Sur sol, compare la neuvième mineure et la neuvième augmentée, puis vise la tierce si.",
          [603,604,606,607,508,504], [603,604,606,607,603,607,508]),
    Study("Substitution tritonique", "Compare sol septième et ré bémol septième. Le triton si–fa est commun aux deux accords.",
          [603,502,403,300], [504,403,304,206]),
    Study("Encadrement chromatique", "Approche chaque cible par le demi-ton supérieur puis inférieur. Résous sans accent parasite.",
          [308,306,307,310,308,309], [209,207,208,211,209,210]),
    Study("Cycle par tierces majeures", "Déplace la fondamentale de quatre demi-tons. Écoute la symétrie de la triade augmentée.",
          [603,607,506,405,409,308], [505,509,408,307,207,106]),
  ]

  static let piano: [Study] = [
    Study("Passage du pouce", "En do majeur, la main droite monte avec 1 2 3 1 2 3 4 5. Descends avec le doigté inverse.",
          [60,62,64,65,67,69,71,72], [72,71,69,67,65,64,62,60]),
    Study("Main gauche en sol", "Pars du sol grave avec 5 4 3 2 1. Passe le majeur sur le pouce pour atteindre mi.",
          [55,57,59,60,62,64,66,67], [67,66,64,62,60,59,57,55]),
    Study("Tierces brisées", "Garde le poignet souple. Prépare la prochaine tierce avant de quitter la précédente.",
          [60,64,62,65,64,67,65,69], [69,65,67,64,65,62,64,60]),
    Study("Octaves alternées", "Confie la note basse à la gauche et la note haute à la droite. Évite les accents involontaires.",
          [48,60,50,62,52,64,53,65], [55,67,57,69,59,71,60,72]),
    Study("Premier renversement", "Décompose do majeur, puis plaque mi, sol et do avec 1 2 5 à droite.",
          [60,64,67,64,67,72], [64,67,72], chord: true),
    Study("Deuxième renversement", "Mets la quinte à la basse. En fa majeur, elle correspond à do.",
          [53,57,60,60,65,69], [60,65,69], chord: true),
    Study("Deux accords voisins", "Garde do et mi en place, déplace uniquement le sol vers le la.",
          [60,64,67,60,64,69], [60,64,69], chord: true),
    Study("Une main par registre", "Joue la basse à gauche et le reste à droite. Cherche un départ commun sans pédale.",
          [50,62,65,69,50,69,65,62], [50,62,65,69], chord: true),
    Study("Mouvement contraire", "Alterne gauche et droite. Sur un piano, rejoue ensuite les notes par paires simultanées.",
          [55,65,53,67,52,69,50,71], [50,71,52,69,53,67,55,65]),
    Study("Basse obstinée", "Immobilise la pulsation de gauche. Change l’accent de la droite sans durcir le pouce.",
          [48,64,55,65,48,67,55,69], [48,70,55,69,48,67,55,65]),
    Study("Notes répétées", "À droite, alterne les doigts 3 2 1. Laisse la touche remonter avant chaque attaque.",
          [64,64,64,65,65,65], [67,67,67,69,69,69,71,71]),
    Study("Croisement des mains", "Confie le do central et les notes aiguës à la gauche. Garde la droite sous la gauche.",
          [55,60,57,64,59,67], [59,69,57,65,55,62]),
    Study("Septième majeure", "Isole la septième majeure de do. Joue si un demi-ton sous le do supérieur.",
          [60,64,67,71,67,64], [60,64,67,71], chord: true),
    Study("Septième de dominante", "Sur sol septième, fais ressortir la tierce si et la septième fa.",
          [55,59,62,65,59,65], [55,59,62,65], chord: true),
    Study("Demi-diminué", "Compare la quinte diminuée de si à la quinte juste. Pose si, ré, fa et la.",
          [59,62,65,69,65,62], [59,62,65,69], chord: true),
    Study("Septième diminuée", "Superpose trois tierces mineures. Déplace la basse vers le haut pour renverser l’accord.",
          [54,57,60,63,57,60,63,66], [57,60,63,66], chord: true),
    Study("Résoudre les voix guides", "Sur sol septième, fais monter si à do et descendre fa à mi. Tiens chaque résolution.",
          [59,65,60,64], [55,65,59,48,64,60]),
    Study("Retard de quarte", "Tiens le sol commun. Dans do majeur, le fa retarde l’arrivée sur la tierce mi.",
          [48,60,65,67,48,60,64,67], [55,60,65,67,55,60,64,67]),
    Study("Canon par imitation", "Une main énonce trois notes, puis l’autre les reprend à l’octave. Décale ensuite les départs.",
          [48,50,52,60,62,64], [55,53,52,67,65,64]),
    Study("Trois contre deux", "À la main gauche, marque deux temps égaux. Superpose trois pulsations avec la droite dans le défi rythme.",
          [48,60,64,55,67,64], [50,62,65,57,69,65]),
    Study("Neuvième sans fondamentale", "Pour ré mineur neuf, laisse la basse de ré à un partenaire et pose fa, la, do et mi.",
          [50,53,57,60,64], [53,57,60,64], chord: true),
    Study("Treizième de dominante", "Sur sol treize, associe si, fa, la et mi. Répartis les quatre voix entre les deux mains.",
          [55,59,65,69,64], [59,64,65,69], chord: true),
    Study("Harmonie quartale", "Empile des quartes justes. Fais entendre la voix supérieure sans écraser les autres.",
          [50,55,60,65,70], [52,57,62,67,72], chord: true),
    Study("Dominante et neuvième mineure", "Sur sol septième, écoute le la bémol. Fais-le descendre sur sol et le si monter sur do.",
          [55,59,65,68,60,64,67], [59,65,68,60,64,67]),
  ]
}
