import Foundation

// The compact offline bank contains individual DI plucks, string releases and kit hits, all mono 32 kHz.
enum SampleBank {
    static let waves = load("SpiritKit")
    static func load(_ resource: String) -> [String: [Float]] {
        #if RIFF_RENDER
            let url = URL(fileURLWithPath: "Riff/Assets/\(resource).bin")
        #else
            guard let url = Bundle.main.url(forResource: resource, withExtension: "bin") else { return [:] }
        #endif
        guard let data = try? Data(contentsOf: url) else { return [:] }
        return data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> [String: [Float]] in
            var table = [String: [Float]]()
            var pos = 0
            while pos + 20 <= bytes.count {
                let key = String(decoding: bytes[pos..<pos + 16].prefix(while: { $0 != 0 }), as: UTF8.self)
                let size = Int(UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: pos + 16, as: UInt32.self)))
                pos += 20
                guard size > 1, pos + 2 * size <= bytes.count else { return [:] }
                table[key] = UnsafeRawBufferPointer(rebasing: bytes[pos..<pos + size * 2]).bindMemory(to: Int16.self)
                    .map { Float(Int16(littleEndian: $0)) / 32768 }
                pos += 2 * size
            }
            return table
        }
    }
    static let ratio = 32000 / Phrase.rate
}
