import SwiftUI

struct SongNavigation: View {
    @Bindable var model: Session

    var body: some View {
        Picker("Mesure", selection: Binding(
            get: { model.bar ?? -1 },
            set: { model.selectBar($0 < 0 ? nil : $0) }
        )) {
            Text("Tout").tag(-1)
            ForEach(0..<model.riff.bars, id: \.self) { i in
                Text("Mesure \(i + 1)").tag(i)
            }
        }
        .labelsHidden().pickerStyle(.segmented).frame(maxWidth: 250)
    }
}

struct Artwork: View {
    let riff: RiffData
    var body: some View {
        let n = RiffData.lessons.firstIndex(where: { $0.id == riff.id }) ?? 0
        let hues = [0x964D35,0x346E61,0x715086,0x9E6334,0x37658B,0x8B4259]
        let tint = Color(hues[n % hues.count])
        LinearGradient(colors: [Color(0x23212C), tint.opacity(0.65), tint],
                       startPoint: .leading, endPoint: .trailing)
        .overlay {
            Canvas { context, size in
                for i in 0..<6 {
                    var path = Path()
                    let y = size.height * (0.25 + 0.1 * CGFloat(i))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addCurve(to: CGPoint(x: size.width, y: size.height-y),
                        control1: CGPoint(x: size.width*0.52, y: y+size.height),
                        control2: CGPoint(x: size.width*0.7, y: -y))
                    context.stroke(path, with: .color(.white.opacity(0.12)), lineWidth: 1.6)
                }
            }
        }
    }
}
