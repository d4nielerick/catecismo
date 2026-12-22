import Foundation

enum Texto {
    /// Mesma regra de render.mjs (VERSO): "12", "12b", "3,4a" ou uma letra solta ("b") são marcas de versículo.
    static let verso = try! NSRegularExpression(pattern: #"^(\d+[a-z]?|\d+,\d+[a-z]?|[a-z])$"#)

    static func ehVerso(_ s: String) -> Bool {
        verso.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }
}
