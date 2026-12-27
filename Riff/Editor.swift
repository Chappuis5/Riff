import SwiftUI

struct Editor: View {
    let model: Session
    @State private var draft: RiffData
    @State private var tick = 0
    @State private var advance = true
    init(model: Session, editing: RiffData?) {
        self.model = model
        _draft = State(initialValue: editing ?? RiffData(title: "", artist: "", tempo: 100, bars: 1, hits: []))
    }
    private var current: Hit? { draft.hits.first { $0.tick == tick } }
    private var previous: Hit? { draft.hits.last { $0.tick < tick } }
    private var result: RiffData {
        var item = draft
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        item.artist = item.artist.trimmingCharacters(in: .whitespacesAndNewlines)
        item.hits.removeAll { $0.bar >= item.bars }
        return item
    }
    private var allowSlide: Bool {
        guard let h = current else { return false }
        return draft.canSlide(from: previous, to: h)
    }
    private func replace(_ tone: Tone?) {
        draft.hits.removeAll { $0.tick == tick }
        if let tone { draft.hits.append(Hit(tick: tick, tone: tone)) }
        draft.hits.sort { $0.tick < $1.tick }
        for i in draft.hits.indices where draft.hits[i].slide {
            if i == 0 || !draft.canSlide(from: draft.hits[i - 1], to: draft.hits[i]) { draft.hits[i].slide = false }
        }
        if let tone {
            model.preview(tone)
            if advance { tick = min(tick + 1, draft.bars * 8 - 1) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                Text(model.editing == nil ? "Nouveau riff" : "Modifier le riff").font(.label(22, .bold))
                Spacer()
                Stepper("\(draft.tempo) BPM", value: $draft.tempo, in: 40...220).monospacedDigit().fixedSize()
                Picker("Mesures", selection: $draft.bars) {
                    ForEach(1...3, id: \.self) { i in Text("\(i)").tag(i) }
                }.pickerStyle(.segmented).frame(width: 174)
                    .onChange(of: draft.bars) { _, bars in tick = min(tick, bars * 8 - 1) }
            }
            HStack(spacing: 14) {
                TextField("Titre du morceau", text: $draft.title)
                TextField("Artiste (facultatif)", text: $draft.artist)
            }.textFieldStyle(.roundedBorder).controlSize(.large)
            Divider()
            Text("Choisis un demi-temps, puis clique sur une corde du manche. La note dure jusqu’à la suivante.")
                .font(.label(13)).foregroundStyle(Color.dim)
            VStack(spacing: 7) {
                ForEach(0..<draft.bars, id: \.self) { bar in
                    HStack(spacing: 7) {
                        Text("Mes. \(bar+1)").font(.digits(12)).foregroundStyle(Color.dim)
                        ForEach(0..<8, id: \.self) { offset in
                            cell(bar * 8 + offset)
                        }
                    }
                }
            }
            HStack(spacing: 18) {
                Toggle("Avancer après la saisie", isOn: $advance)
                Toggle(
                    "Glissé depuis la note précédente",
                    isOn: Binding(
                        get: { current?.slide ?? false },
                        set: { value in
                            if let i = draft.hits.firstIndex(where: { $0.tick == tick }) { draft.hits[i].slide = value }
                        })
                ).disabled(!allowSlide).help("Choisis deux cases différentes de la même corde dans la mesure.")
                Spacer()
                Button("Effacer la note") { replace(nil) }.disabled(current == nil)
            }.font(.label(12))
            Fretboard(tone: current?.tone, pick: { replace($0) }).frame(height: 157)
            HStack {
                Text(
                    result.title.isEmpty
                        ? "Donne un titre au riff."
                        : (!result.valid
                            ? "Place au moins une note dans chaque mesure."
                            : "\(result.hits.count) notes · Accordage standard")
                )
                .font(.label(12)).foregroundStyle(Color.dim)
                Spacer()
                Button {
                    model.panel = nil
                } label: {
                    Text("Annuler").actionLabel()
                }
                .buttonStyle(Press()).keyboardShortcut(.cancelAction)
                Button {
                    model.save(result)
                } label: {
                    Text("Enregistrer").actionLabel(primary: true)
                }
                .buttonStyle(Press()).disabled(!result.valid)
            }
        }.padding(24).frame(width: 790)
    }
    private func cell(_ index: Int) -> some View {
        let hit = draft.hits.first { $0.tick == index }
        let selected = tick == index
        return Button {
            tick = index
            if let h = hit { model.preview(h.tone, from: h.slide ? previous?.tone : nil) }
        } label: {
            VStack(spacing: 4) {
                Text(index % 2 == 0 ? "\(index%8/2+1)" : "et")
                    .font(.digits(11)).opacity(0.7)
                Text(
                    hit.map { ($0.slide ? "↝ " : "") + Guitar.labels[$0.tone.string] + " " + String($0.tone.fret) }
                        ?? "–"
                )
                .font(.digits(14, .bold))
            }.frame(maxWidth: .infinity).frame(height: 51)
                .foregroundStyle(selected ? Color.base : hit == nil ? .dim : .ink)
                .background(
                    selected ? Color.peach : hit == nil ? Color.base : .raised, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(Press())
    }
}
