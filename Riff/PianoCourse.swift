import Foundation

enum PianoKey {
  static func name(_ midi: Int) -> String { Guitar.name(midi) + String(midi / 12 - 1) }
  static func black(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(midi % 12) }
  // ISO AZERTY keyboard, diatonic home row. Two octaves with no modifier changes.
  static let shortcuts = [
    "W", "S", "X", "D", "C", "V", "G", "B", "H", "N", "J", ",", "A", "2", "Z", "3", "E", "R", "5",
    "T", "6", "Y", "7", "U", "I",
  ]
  static let codes: [UInt16] = [
    6, 1, 7, 2, 8, 9, 5, 11, 4, 45, 38, 46, 12, 19, 13, 20, 14, 15, 23, 17, 22, 16, 26, 32, 34,
  ]
  static func shortcut(_ midi: Int) -> String? {
    let i = midi - 48
    return shortcuts.indices.contains(i) ? shortcuts[i] : nil
  }
}

enum PianoCourse {
  private static func play(
    _ title: String, _ keys: [Int], _ fingers: String, _ tip: String, chord: Bool = false,
    read: Bool = false
  ) -> Drill {
    Drill(
      title: title, tip: tip, answers: [], notes: [], keys: keys, fingers: fingers, together: chord,
      readStaff: read)
  }
  private static func ear(
    _ keys: [Int], _ title: String, _ right: String, _ b: String, _ c: String, _ tip: String,
    chord: Bool = false
  ) -> Drill {
    Drill(title: title, tip: tip, answers: [right, b, c], notes: [], keys: keys, together: chord)
  }
  static let lessons: [StudyLesson] = [
    StudyLesson(
      "Le do central", "Retrouver do, ré et mi avec trois doigts", "pianokeys",
      [
        play(
          "Trouve le do central", [60], "Droite · pouce (1)",
          "Le do est la blanche juste à gauche d’un groupe de deux noires. Ici le do central est Do4, numéro MIDI 60."
        ),
        .ask(
          "Où se trouve le ré ?", "Entre deux noires du groupe de deux",
          "Juste avant les trois noires", "À droite des trois noires",
          "Do, ré et mi entourent les deux touches noires."),
        play(
          "Fais marcher les doigts 1, 2 et 3", [60, 62, 64], "Droite · 1 2 3",
          "Le pouce vaut 1, l’index 2 et le majeur 3. Garde le poignet souple."),
        play(
          "Reviens au do sans regarder ta main", [64, 62, 60], "Droite · 3 2 1",
          "Sur ton piano, laisse les doigts en contact avec les touches entre les attaques."),
      ]),
    StudyLesson(
      "Position à cinq doigts", "Du pouce au petit doigt sans décaler la main",
      "hand.raised.fingers.spread",
      [
        play(
          "Étends la main jusqu’au sol", [60, 62, 64, 65, 67], "Droite · 1 2 3 4 5",
          "Avec une blanche par doigt, l’annulaire joue fa et l’auriculaire sol."),
        play(
          "Descends en gardant un son égal", [67, 65, 64, 62, 60], "Droite · 5 4 3 2 1",
          "Écoute surtout le passage de l’annulaire au majeur."),
        ear(
          [60, 67, 64], "Quand sonne la note la plus haute ?", "Au milieu", "Au début", "À la fin",
          "Sol est plus haut que do et mi."),
        play(
          "Saute un doigt sur deux", [60, 64, 67, 64, 60], "Droite · 1 3 5 3 1",
          "Tu viens de décomposer l’accord de do majeur."),
      ]),
    StudyLesson(
      "Touches noires", "Trouver les demi-tons sur le clavier", "circle.lefthalf.filled",
      [
        play(
          "Monte depuis do par demi-tons", [60, 61, 62, 63, 64], "Droite · 1 3 1 3 2",
          "Do dièse est la première noire du groupe de deux. Ré dièse est la suivante."),
        .ask(
          "Entre mi et fa, combien de touches noires ?", "Aucune", "Une", "Deux",
          "Mi et fa sont déjà séparés par un demi-ton, comme si et do."),
        play(
          "Trouve la première noire du groupe de trois", [65, 66, 67], "Droite · 1 3 2",
          "Fa dièse est aussi appelé sol bémol."),
        ear(
          [64, 65], "Quel écart entends-tu ?", "Un demi-ton", "Une octave", "La même note",
          "Mi et fa sont deux touches voisines."),
      ]),
    StudyLesson(
      "Écouter les écarts", "Reconnaître répétition, pas et saut", "ear",
      [
        ear(
          [60, 60], "Que fait la deuxième note ?", "Elle se répète", "Elle descend", "Elle monte",
          "Les deux attaques sont sur le même do."),
        ear(
          [60, 67], "Le deuxième son est…", "Plus aigu", "Plus grave", "Identique",
          "Du do au sol on monte d’une quinte."),
        play(
          "Compare un pas et un saut", [60, 62, 60, 67], "Droite · 1 2 1 5",
          "Le ré est voisin du do. Pour le sol, saute trois blanches."),
        play(
          "Un saut puis un retour conjoint", [60, 65, 64, 62, 60], "Droite · 1 4 3 2 1",
          "Chante le trajet avant de le rejouer."),
      ]),
    StudyLesson(
      "Main gauche", "Retrouver une octave sous le do central", "hand.point.left.fill",
      [
        play(
          "Place l’auriculaire sur le do grave", [48], "Gauche · 5",
          "Repère le groupe de deux noires situé une octave sous le do central."),
        play(
          "Monte vers le pouce", [48, 50, 52, 53, 55], "Gauche · 5 4 3 2 1",
          "Le pouce de la main gauche se trouve côté aigu. Les chiffres diminuent en montant."),
        .ask(
          "Quel numéro porte le pouce gauche ?", "1", "5", "3",
          "Pour les deux mains le pouce vaut toujours 1."),
        play(
          "Reviens au petit doigt", [55, 53, 52, 50, 48], "Gauche · 1 2 3 4 5",
          "Évite de déplacer le coude entre chaque note."),
      ]),
    StudyLesson(
      "Basse et réponse", "Isoler chaque main puis les alterner", "arrow.left.arrow.right",
      [
        play(
          "Basse seule", [48, 55, 48], "Gauche · 5 1 5",
          "Laisse les doigts s’ouvrir pour couvrir do à sol."),
        play(
          "Réponse seule", [64, 67, 64], "Droite · 3 5 3",
          "Garde le pouce sur le do central comme repère."),
        play(
          "Passe d’une main à l’autre", [48, 64, 55, 67], "G5 · D3 · G1 · D5",
          "G indique la gauche et D la droite. Prépare les deux mains avant de jouer."),
        play(
          "Rassemble les deux lignes", [48, 64, 55, 67, 48, 64], "G5 · D3 · G1 · D5 · G5 · D3",
          "Compte à voix haute. Garde le même intervalle entre toutes les attaques."),
      ]),
    StudyLesson(
      "Deux sons ensemble", "Former des octaves et des quintes", "square.stack.3d.up",
      [
        play(
          "Deux do à l’octave", [48, 60], "Gauche 5 + droite 1",
          "Pose les deux mains à une octave d’écart. Essaie une attaque simultanée puis écoute les deux sons.",
          chord: true),
        ear(
          [48, 60], "Quel intervalle sépare ces do ?", "Octave", "Tierce", "Seconde",
          "Une octave contient douze demi-tons."),
        play(
          "Joue une quinte à droite", [60, 67], "Droite · 1 + 5",
          "Enfonce les touches ensemble, sans crisper les autres doigts.", chord: true),
        play(
          "Fais la même chose à gauche", [48, 55], "Gauche · 5 + 1",
          "Vérifie à l’oreille que les deux sons commencent ensemble.", chord: true),
      ]),
    StudyLesson(
      "Passage du pouce", "Parcourir une octave de do majeur", "arrow.right",
      [
        play(
          "Prépare le passage sous le majeur", [60, 62, 64, 65], "Droite · 1 2 3 1",
          "Amène le pouce sous la paume pendant le mi, puis pose-le sur fa."),
        play(
          "Poursuis depuis fa", [65, 67, 69, 71, 72], "Droite · 1 2 3 4 5",
          "Anticipe le do aigu et relâche le poignet."),
        play(
          "Monte la gamme complète", [60, 62, 64, 65, 67, 69, 71, 72], "Droite · 1 2 3 1 2 3 4 5",
          "Le changement de position doit être aussi régulier que les autres pas."),
        play(
          "Redescends avec le majeur au-dessus du pouce", [72, 71, 69, 67, 65, 64, 62, 60],
          "Droite · 5 4 3 2 1 3 2 1",
          "Quand le pouce arrive sur fa, prépare le majeur au-dessus pour mi."),
      ]),
    StudyLesson(
      "Clé de sol", "Lire les hauteurs sur la portée du haut", "music.note",
      [
        play(
          "Repère le mi sur la première ligne", [64], "Droite · 3",
          "En clé de sol les cinq lignes donnent mi, sol, si, ré, fa du bas vers le haut."),
        play(
          "Lis les deux premières lignes", [64, 67], "Droite",
          "Mi puis sol. La clé de sol repère la deuxième ligne.", read: true),
        play(
          "Lis les deux premiers interlignes", [65, 69], "Droite",
          "Les espaces donnent fa, la, do, mi, du bas vers le haut.", read: true),
        play(
          "Trouve la note sur la petite ligne sous la portée", [60], "Droite",
          "Le do central se place sur une ligne supplémentaire sous la portée de sol.", read: true),
      ]),
    StudyLesson(
      "Clé de fa", "Lire la main gauche et retrouver le do central", "music.quarternote.3",
      [
        play(
          "Repère fa entre les deux points de la clé", [53], "Gauche · 2",
          "En clé de fa, les lignes donnent sol, si, ré, fa, la du bas vers le haut."),
        play(
          "Lis deux interlignes en clé de fa", [48, 52], "Gauche",
          "Dans les interlignes on lit la, do, mi, sol du bas vers le haut.", read: true),
        play(
          "Monte de ligne en ligne", [50, 53, 57], "Gauche",
          "Ré, fa, la occupent les trois lignes du haut.", read: true),
        play(
          "Retrouve ces deux do", [48, 60], "Gauche puis droite",
          "Le do central sert de pont entre les deux portées.", read: true),
      ]),
    StudyLesson(
      "Majeur et mineur", "Entendre et changer la tierce", "pianokeys",
      [
        play(
          "Construis do majeur", [60, 64, 67], "Droite · 1 + 3 + 5",
          "Do, mi et sol forment une triade majeure.", chord: true),
        play(
          "Abaisse le mi d’un demi-ton", [60, 63, 67], "Droite · 1 + 3 + 5",
          "Le mi bémol, affiché Ré♯, transforme do majeur en do mineur.", chord: true),
        ear(
          [60, 63, 67], "Quel accord entends-tu ?", "Do mineur", "Do majeur", "Une note isolée",
          "La tierce est à trois demi-tons du do.", chord: true),
        play(
          "Garde do et sol, retrouve l’accord majeur", [60, 64, 67], "Droite",
          "Écoute comme le retour au mi naturel change la couleur.", chord: true),
      ]),
    StudyLesson(
      "Renversements", "Changer d’accord avec de petits déplacements", "repeat",
      [
        play(
          "Décompose do majeur", [60, 64, 67], "Droite · 1 3 5",
          "Repère les deux notes do et mi, communes à la mineur."),
        play(
          "Garde do et mi, monte sol à la", [60, 64, 69], "Droite · 1 + 3 + 5",
          "Tu obtiens un renversement de la mineur.", chord: true),
        .ask(
          "Quelles notes restent communes à ces deux accords ?", "Do et mi", "Sol et la",
          "Ré et fa", "Garde les doigts proches du do et du mi pendant le changement."),
        play(
          "Déplace seulement la voix du haut", [60, 64, 67, 60, 64, 69], "Droite · 1 3 5 1 3 5",
          "Essaie ensuite les deux accords plaqués sur ton piano en gardant la pulsation."),
      ]),
    StudyLesson(
      "Mélodie sur basse", "Préparer les changements de registre", "moon.stars.fill",
      [
        play(
          "Installe une basse de mi", [52, 52, 52, 52], "Gauche · 3",
          "Répète à intervalles réguliers, sans pédale."),
        play(
          "Entre avec la droite", [67, 64, 62, 64], "Droite · 5 3 2 3",
          "Garde une dynamique plus forte que la basse."),
        play(
          "Change de registre", [52, 67, 52, 64], "G3 · D5 · G3 · D3",
          "Cherche à faire chanter la note supérieure."),
        play(
          "Ajoute une tierce au-dessus de la basse", [52, 64, 67], "G3 + D3 + D5",
          "Dans le morceau, commence par jouer uniquement la note la plus grave de chaque attaque.",
          chord: true),
      ], song: RiffData.lessons[2]),
    StudyLesson(
      "Accents et répétitions", "Préparer les attaques courtes au clavier", "bolt.fill",
      [
        play(
          "Répète avec des doigts alternés", [62, 62, 62, 62], "Droite · 3 2 3 2",
          "Relâche juste assez pour laisser remonter la touche."),
        play(
          "Une quinte grave", [50, 57], "Gauche · 5 + 1",
          "Joue les deux sons ensemble puis relâche-les ensemble.", chord: true),
        .ask(
          "Comment rendre une attaque brève sur un piano acoustique ?", "Relâcher vite sans pédale",
          "Garder la pédale", "Jouer plus fort seulement",
          "La durée dépend notamment du moment où tu relâches la touche."),
        play(
          "Détache le grave et l’aigu", [50, 62, 50, 62], "G4 · D2 · G4 · D2",
          "Dans la bibliothèque, écoute les accords puis essaie la note repère en mode pas à pas."),
      ], song: RiffData.lessons[1]),
    StudyLesson(
      "Lire avant de jouer", "Anticiper des notes voisines puis un saut", "eye",
      [
        play(
          "Lis ce mouvement conjoint", [64, 65, 67], "Droite",
          "La portée monte d’un degré à la fois.", read: true),
        play(
          "Regarde la ligne suivante", [67, 64, 60], "Droite",
          "Sol, mi, do forment un arpège descendant.", read: true),
        play(
          "Prépare la main gauche", [55, 52, 48], "Gauche",
          "La même forme descend une octave plus bas.", read: true),
        play(
          "Change de main à la troisième note", [48, 52, 64, 67], "Gauche puis droite",
          "Pour le morceau, isole une mesure et commence lentement.", read: true),
      ], song: RiffData.lessons[4]),
    StudyLesson(
      "Garder les voix distinctes", "Passer d’une main à l’autre puis jouer ensemble", "sparkles",
      [
        play(
          "Installe la quinte gauche", [48, 55, 48, 55], "Gauche · 5 1 5 1",
          "Le pouce reste au-dessus du sol."),
        play(
          "Réponds avec la droite", [64, 65, 67, 65], "Droite · 3 4 5 4",
          "Écoute le mouvement par degrés voisins."),
        play(
          "Entrelace les deux mains", [48, 64, 55, 65, 48, 67, 55, 65], "G5 D3 G1 D4 G5 D5 G1 D4",
          "Ralentis au premier accroc puis reprends seulement les deux notes qui l’entourent."),
        play(
          "Résous sur l’accord de do", [48, 64, 67], "G5 + D3 + D5",
          "Ouvre le morceau et travaille une mesure, d’abord avec le repère puis sans lui.",
          chord: true),
      ], song: RiffData.lessons[5]),
    StudyLesson(
      "Délier les doigts", "Préparer les deux mains", "pianokeys",
      [
        play(
          "Prépare la main droite", [60, 64, 62, 65, 64, 67], "Droite · 1 3 2 4 3 5",
          "Joue lentement et à volume égal."),
        play(
          "Prépare la main gauche", [48, 52, 50, 53, 52, 55], "Gauche · 5 3 4 2 3 1",
          "Évite de lever les doigts très haut."),
        play(
          "Réponds à l’octave", [48, 60, 50, 62, 52, 64], "G5 D1 G4 D2 G3 D3",
          "Écoute la même note dans deux registres."),
        play(
          "Réunis les deux mains", [48, 60, 64, 67], "G5 + D1 + D3 + D5",
          "Pose les mains avant d’attaquer. Laisse ensuite les quatre notes sonner.", chord: true),
      ]),
  ]
}
