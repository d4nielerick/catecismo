import Foundation

/// O texto que sai do app quando a pessoa compartilha um parágrafo.
enum Compartilhar {
    /// A chamada de nota no texto: "(578)", com o espaço de antes.
    static let marcador = try! NSRegularExpression(pattern: #" ?\((\d+)\)"#)

    /// O parágrafo sem as chamadas de nota. Só some o "(N)" que tem nota, como na leitura:
    /// um "(1)" que faz parte do texto fica.
    static func semMarcadores(_ texto: String, notas: [String: String]) -> String {
        var saida = ""
        var cursor = texto.startIndex
        for m in marcador.matches(in: texto, range: NSRange(texto.startIndex..., in: texto)) {
            guard let tudo = Range(m.range, in: texto), let num = Range(m.range(at: 1), in: texto),
                  notas[String(texto[num])] != nil else { continue }
            saida += texto[cursor..<tudo.lowerBound]
            cursor = tudo.upperBound
        }
        return saida + texto[cursor...]
    }

    static func endereco(_ numero: Int) -> String { "https://santadoutrina.com/cic/\(numero)/" }

    /// O parágrafo, a referência e o endereço da página dele no site.
    static func texto(_ p: Paragrafo, notas: [String: String]) -> String {
        let corpo = semMarcadores(p.texto, notas: notas).trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(corpo)\n\nCatecismo da Igreja Católica, § \(p.numero)\n\(endereco(p.numero))"
    }
}
