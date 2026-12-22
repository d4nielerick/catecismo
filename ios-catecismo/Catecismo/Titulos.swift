import Foundation

/// A fonte traz os títulos em CAIXA ALTA. Aqui eles voltam a "Primeira maiúscula", com os nomes próprios
/// de pé: a mesma regra de assets/js/leitor.js (_sentenceCase), mais quatro nomes que o site ainda deixa
/// em minúscula (Pai, Virgem Maria, Pôncio Pilatos, Santíssima Trindade). Só muda a caixa, nunca a palavra.
enum Titulos {
    private static let nomes = [
        "Espírito Santo", "Jesus Cristo", "Deus Pai", "Pai Nosso", "Virgem Maria", "Pôncio Pilatos",
        "Santíssima Trindade", "Deus", "Jesus", "Cristo", "Igreja", "Senhor", "Pai", "Filho", "Espírito",
    ]
    private static let regras: [(NSRegularExpression, String)] = nomes.map { n in
        let padrao = "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: n.lowercased()) + "(?![\\p{L}])"
        return (try! NSRegularExpression(pattern: padrao), n)
    }
    private static var feitos: [String: String] = [:]

    static func legivel(_ s: String) -> String {
        if let pronto = feitos[s] { return pronto }
        var saida = s.lowercased(with: Locale(identifier: "pt_BR"))
        if let i = saida.firstIndex(where: { $0.isLetter }) {
            saida.replaceSubrange(i...i, with: saida[i...i].uppercased())
        }
        for (re, nome) in regras {
            saida = re.stringByReplacingMatches(in: saida, range: NSRange(saida.startIndex..., in: saida),
                                                withTemplate: NSRegularExpression.escapedTemplate(for: nome))
        }
        // Depois de "Artigo 1:" ou de um travessão, a frase recomeça com maiúscula.
        saida = maiusculaDepois(saida, de: #"(?:: |– )«?(\p{Ll})"#)
        feitos[s] = saida
        return saida
    }

    private static func maiusculaDepois(_ s: String, de padrao: String) -> String {
        let re = try! NSRegularExpression(pattern: padrao)
        var saida = s
        for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
            guard let r = Range(m.range(at: 1), in: saida) else { continue }
            saida.replaceSubrange(r, with: saida[r].uppercased())
        }
        return saida
    }
}
