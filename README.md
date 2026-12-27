# Riff

Riff est un atelier pour apprendre la guitare acoustique, la guitare électrique et le piano. L’interface est en français. Les leçons, les sons et les exercices restent disponibles hors connexion.

## Windows

[Voir les téléchargements et les empreintes des fichiers](https://github.com/Chappuis5/Riff/releases/latest)

- [**Riff-Setup-Windows-x64.exe**](https://github.com/Chappuis5/Riff/releases/latest/download/Riff-Setup-Windows-x64.exe) installe Riff pour ton compte et ajoute un raccourci au menu Démarrer.
- [**Riff-Portable-Windows-x64.zip**](https://github.com/Chappuis5/Riff/releases/latest/download/Riff-Portable-Windows-x64.zip) peut être décompressé dans le dossier de ton choix. Extrais toute l’archive, puis lance `Riff.exe`.
- [**index.html**](https://github.com/Chappuis5/Riff/releases/latest/download/index.html) permet de s’entraîner directement dans un navigateur récent.

Cible Windows 10 ou 11 sur processeur x64 avec .NET Framework 4.8 et [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/). Si WebView2 manque, Riff propose de télécharger le composant auprès de Microsoft. Les exécutables ne sont pas signés. Windows peut donc afficher un avertissement. Les empreintes des fichiers sont fournies dans `SHA256SUMS.txt`.

## Une première séance

1. Choisis l’instrument dans la barre du haut. Dans **Parcours**, sélectionne ton niveau et ouvre une leçon.
2. Écoute le modèle, puis joue sur le manche ou le clavier. Pour travailler avec un instrument réel, active **Jouer au micro** sur un exercice de notes séparées. Utilise un casque, un son clair et laisse un petit silence entre deux notes identiques.
3. Essaie le **Défi rythme**. Reprends les passages difficiles dans **Morceaux** à 60 % avant de remonter le tempo.
4. Retrouve les exercices à revoir lors de ta prochaine séance. Riff garde tes objectifs, tes révisions et tes résultats séparément pour chaque instrument.

## Aller plus loin

Chaque instrument propose **40 leçons et un atelier** de quatre exercices chacun, soit 492 exercices au total. Tu peux commencer directement en Expert. Changer de niveau ne valide aucune leçon. Après les Fondations, tu peux choisir librement l’ordre des leçons.

| Niveau | Leçons | Guitare acoustique | Guitare électrique | Piano |
| --- | ---: | --- | --- | --- |
| Fondations | 16 | Pouce, basse et accords | Médiator, étouffés et accords | Clavier, lecture et deux mains |
| Intermédiaire | 8 | Basse alternée, barrés et sixtes | Legato, octaves et changements de position | Doigtés et renversements |
| Avancé | 8 | Voix indépendantes et notes de passage | Sauts de cordes, modes et arpèges diminués | Croisements de mains et accords de septième |
| Expert | 8 | Contrepoint, trémolo et accords en quartes | Quintolets, dominante altérée et substitution tritonique | Polyrhythmie, conduite des voix et accords de treizième |

Dès le niveau Intermédiaire, écoute deux notes et identifie l’intervalle qui les sépare. Le dernier exercice te fait retrouver une variante transposée à l’oreille. Si tu te trompes ou si tu quittes la séance, tu pourras réessayer la même phrase. Refaire une leçon terminée change l’intervalle et la transposition.

Pour valider un niveau, gagne une étoile dans chaque leçon en réussissant les quatre exercices sans aide ni erreur. Atteins aussi les objectifs du **Défi rythme**. Les 12 figures se travaillent de 40 à 200 BPM. En Expert, réussis au moins 95 % des attaques deux fois de suite au même tempo pour chaque figure cible.

- **Quatre contre trois** à 120 BPM. Répartis quatre attaques régulièrement sur trois clics.
- **Quintolets** à 100 BPM. Divise la pulsation en cinq et respecte les silences.
- **Clic muet** à 135 BPM. Garde la pulsation pendant toute la deuxième mesure sans le métronome.

Le bilan montre les attaques en trop et l’écart moyen en millisecondes. Sur Windows et le Web, utilise la touche Espace ou le bouton à l’écran pour le défi rythmique. Sur Mac, tu peux aussi le faire en MIDI ou au micro.

Le micro analyse une hauteur à la fois. Il ne valide ni le doigté exact, ni la propreté d’un accord. Le compteur d’XP mesure les séances réalisées. [Lire la démarche d’apprentissage](Apprentissage.md).

## Jouer et créer

Sur Windows et sur le Web, **Jeu libre** permet de glisser sur une corde, d’en traverser plusieurs et de jouer des accords. Les touches de la rangée **1 à 8** choisissent un accord, **↓** et **↑** le grattent et **Échap** revient aux notes libres. Le clavier du piano affiche les raccourcis physiques d’un clavier AZERTY.

Six études techniques sont incluses. Dans **Morceaux**, crée un riff de une à trois mesures ou importe un fichier JSON au format `riff.v1`. Le séquenceur utilise huit positions par mesure. Les cordes sont numérotées de 0 pour le mi aigu à 5 pour le mi grave. Les cases vont de 0 à 12. Un glissé relie deux cases frettées différentes sur la même corde, dans la même mesure. [Ouvrir un exemple](Web/Exemple.json).

Les fichiers JSON permettent de transférer tes riffs entre appareils. Les profils de progression sont locaux et indépendants. Sur Windows, l’application installée et l’édition portable partagent le dossier `%LOCALAPPDATA%\Riff\Profile`, conservé en cas de désinstallation. Le micro s’active à la demande. Riff ne sauvegarde ni ne transmet son signal.

## Construire le projet

### Windows

Installe le SDK .NET 10, Python 3.10 ou plus récent et NSIS 3. Node.js 24 permet de lancer les tests. À la racine du dépôt, exécute

```sh
node Tools/test-web.cjs
python Tools/windows.py
```

Le script assemble la page autonome, vérifie le catalogue, restaure les dépendances NuGet verrouillées, construit l’exécutable x64 et prépare les deux distributions dans `dist/`. Sur Windows, `dist\Riff\Riff.exe --self-test` ouvre un profil temporaire et vérifie que le parcours Expert s’ouvre pour les trois instruments et que la bibliothèque et le stockage sont accessibles. Le code de sortie 0 indique une réussite.

### macOS

La version native SwiftUI utilise AVFoundation et CoreMIDI. Elle propose une entrée MIDI, un accordeur, le jeu multipoint au trackpad et un éditeur de tablatures. Elle requiert macOS 15 ou ultérieur, Xcode et XcodeGen.

```sh
xcodegen generate
xcodebuild -project Riff.xcodeproj -scheme Riff -destination 'platform=macOS' test
open Riff.xcodeproj
```

### Web

```sh
python3 Tools/Portable/package.py
python3 Tools/Portable/check.py
node Tools/test-web.cjs
```

Ouvre `dist/index.html` ou sers le dossier `dist/` en local. Pour le micro sur un site, utilise HTTPS ou localhost. La version Web et l’application Windows partagent les mêmes fichiers JS et CSS. Le catalogue `Web/catalog.json` est versionné pour permettre les compilations sur PC. Après modification des leçons Swift, régénère-le sur Mac avec `bash Tools/Portable/build.sh`.

Le workflow [Windows](.github/workflows/windows.yml) construit les deux distributions et lance les tests d’ouverture sur Windows. Pour publier les fichiers après réussite des tests, lance ce workflow sur `main` avec l’option **Publier la version testée depuis main**, ou pousse un tag de version commençant par `v`.

## Crédits audio

Les banques contiennent des prises individuelles en mono à 32 kHz sous CC0.

- [FreePats, Spanish Classical Guitar](https://freepats.zenvoid.org/Guitar/acoustic-guitar.html) pour les cordes nylon.
- [FreePats, piano droit Kawai](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html), enregistré par Gonzalo et Roberto.
- [Karoryfer, Black and Green Guitars](https://github.com/sfzinstruments/karoryfer.black-and-green-guitars), [Growlybass](https://github.com/sfzinstruments/karoryfer.growlybass) et [Big Rusty Drums](https://github.com/sfzinstruments/karoryfer.big-rusty-drums) pour les prises électriques et le kit instrumental.

Les distributions Windows contiennent les notices de Microsoft WebView2. Aucun enregistrement de chanson commerciale ni aucune partition de reprise n’est fourni.
