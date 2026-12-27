import AppKit
import UniformTypeIdentifiers

extension Session {
    func importRiff() {
        stopAll()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.prompt = "Importer"
        panel.message = "Choisis un riff au format JSON créé avec Riff."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 512_000 else {
                throw RiffFile.Issue.invalid
            }
            let song = try RiffFile.read(Data(contentsOf: url))
            save(song)
        } catch {
            self.error =
                "Ce fichier ne contient pas de riff valide. Choisis un export JSON de Riff de 1 à 3 mesures en accordage standard."
        }
    }
    func exportRiff(_ song: RiffData) {
        guard !song.builtIn else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = song.title.replacingOccurrences(of: "/", with: "-") + ".json"
        panel.prompt = "Exporter"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try RiffFile(song).encode().write(to: url, options: .atomic) } catch {
            self.error = error.localizedDescription
        }
    }
}
