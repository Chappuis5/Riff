import Foundation
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
try encoder.encode(PortableCatalog()).write(to:URL(fileURLWithPath:CommandLine.arguments[1]),options:.atomic)
