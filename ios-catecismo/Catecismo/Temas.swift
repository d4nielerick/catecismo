import Foundation

/// Um "ver também" de um tema: o texto da remissão e, quando existe, o tema para onde ela leva.
struct Remissao: Hashable, Sendable {
    let texto: String
    let tema: Int?
}

/// Uma entrada de um tema, já sem a remissão colada no nome e só com parágrafos de verdade.
struct SubtemaDoIndice: Identifiable, Hashable, Sendable {
    let id: Int
    let nome: String
    let paragrafos: [Int]
}

/// Um tema do índice analítico como o app o mostra.
struct TemaDoIndice: Identifiable, Hashable, Sendable {
    let id: Int
    let nome: String
    let verTambem: [Remissao]
    let subtemas: [SubtemaDoIndice]
    /// A letra do atalho (sem acento, maiúscula).
    let letra: String
    /// O nome normalizado, para o filtro e a busca.
    let chave: [UInt8]
    var paragrafos: Int { subtemas.reduce(0) { $0 + $1.paragrafos.count } }
}

/// O índice analítico (data/indice_analitico.json) pronto para a tela.
///
/// A fonte traz remissões coladas nos nomes ("Advento vide também: espera consumação", "Bom conforme bem").
/// A separação é a de scripts/build-paginas-cic.mjs: o nome fica só com a cabeça e o resto vira "ver também",
/// com ligação para o tema quando ele existe. Aqui a mesma regra vale também para "cf." e para o
/// "conforme" dos subtemas, que o site ainda mostra.
final class IndiceTemas: Sendable {
    /// Os temas em ordem alfabética.
    let temas: [TemaDoIndice]
    /// Os temas por letra, na ordem do alfabeto.
    let letras: [(letra: String, temas: [TemaDoIndice])]
    private let porId: [Int: TemaDoIndice]

    func tema(_ id: Int) -> TemaDoIndice? { porId[id] }

    /// Monta o índice fora da tela principal.
    static func montar(_ crus: [Tema]) async -> IndiceTemas { IndiceTemas(crus) }

    /// Os temas cujo nome traz a consulta como palavra ou começo de palavra (a regra da busca).
    func casam(_ consulta: String, minimo: Int = 2) -> [TemaDoIndice] {
        let q = Normal.bytes(consulta.trimmingCharacters(in: .whitespacesAndNewlines))
        guard q.count >= minimo else { return [] }
        return temas.filter { Normal.contem($0.chave, q) }
    }

    init(_ crus: [Tema]) {
        // 1. Nome limpo, remissão à parte, subtemas com parágrafos.
        let limpos = crus.map { t -> (id: Int, nome: String, veja: String, subtemas: [SubtemaDoIndice]) in
            let (nome, veja) = Self.separar(t.nome)
            let subtemas = t.subtemas.filter { !$0.paragrafos.isEmpty }
                .map { SubtemaDoIndice(id: $0.id, nome: Self.limparSubtema($0.nome), paragrafos: $0.paragrafos) }
            return (t.id, nome, veja, subtemas)
        }
        // 2. Para onde as remissões podem levar: só temas com parágrafos, como no site. Nome repetido fica com o primeiro.
        var porNome: [String: Int] = [:]
        for t in limpos where !t.subtemas.isEmpty {
            let s = Self.slug(t.nome)
            if !s.isEmpty, porNome[s] == nil { porNome[s] = t.id }
        }
        let pt = Locale(identifier: "pt_BR")
        let prontos = limpos.map { t in
            TemaDoIndice(id: t.id, nome: t.nome,
                         verTambem: Self.remissoes(t.veja, porNome).filter { $0.tema != t.id },
                         subtemas: t.subtemas, letra: Self.letra(t.nome), chave: Normal.bytes(t.nome))
        }.sorted {
            let ordem = $0.nome.compare($1.nome, options: [.caseInsensitive, .diacriticInsensitive], locale: pt)
            return ordem == .orderedSame ? $0.id < $1.id : ordem == .orderedAscending
        }
        temas = prontos
        porId = Dictionary(uniqueKeysWithValues: prontos.map { ($0.id, $0) })
        var grupos: [(letra: String, temas: [TemaDoIndice])] = []
        for t in prontos {
            if grupos.last?.letra == t.letra { grupos[grupos.count - 1].temas.append(t) } else { grupos.append((t.letra, [t])) }
        }
        letras = grupos
    }

    // MARK: Limpeza dos nomes

    private static func re(_ padrao: String, _ opcoes: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression {
        try! NSRegularExpression(pattern: padrao, options: opcoes)
    }
    /// "… vide também: …", "… conforme …", "… cf. …" no nome de um tema.
    private static let corteTema = re(#"\s+(?:-\s+)?(?:vide\b(?:\s+também\b)?|conforme\b|cf\b\.?)\s*:?\s*"#)
    /// No subtema a remissão vai até o fim: "Inferno vide Inferno", "… (Vide Deveres dos Pais)", "… cf. Deus".
    private static let cortesSubtema = [
        re(#"\s*(?:-\s+|\()?\bvide\b.*$"#),
        re(#"\s+(?:-\s+)?\bcf\b\.?\s.*$"#),
        // "conforme Deus" é remissão; "conforme a tradição da Igreja" é o próprio texto: só corta antes de nome próprio.
        re(#"\s+(?:-\s+)?\bconforme\s+(?=[\p{Lu}"]).*$"#, []),
    ]

    /// O nome de um tema e a sua remissão, separados.
    static func separar(_ bruto: String) -> (nome: String, veja: String) {
        let tudo = NSRange(bruto.startIndex..., in: bruto)
        guard let m = corteTema.firstMatch(in: bruto, range: tudo), let corte = Range(m.range, in: bruto) else {
            return (bruto.trimmingCharacters(in: .whitespaces), "")
        }
        var resto = String(bruto[corte.upperBound...])
        if let outro = corteTema.firstMatch(in: resto, range: NSRange(resto.startIndex..., in: resto)),
           let r = Range(outro.range, in: resto) {
            resto = String(resto[..<r.lowerBound])
        }
        return (bruto[..<corte.lowerBound].trimmingCharacters(in: .whitespaces), resto.trimmingCharacters(in: .whitespaces))
    }

    static func limparSubtema(_ bruto: String) -> String {
        var nome = bruto
        for corte in cortesSubtema {
            nome = corte.stringByReplacingMatches(in: nome, range: NSRange(nome.startIndex..., in: nome), withTemplate: "")
        }
        return nome.trimmingCharacters(in: .whitespaces)
    }

    /// O `slugDe` do site: sem acento, minúsculas, o resto vira hífen.
    static func slug(_ s: String) -> String {
        Normal.texto(s).split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
    }

    /// A fonte não separa os termos da remissão ("advento Natal quaresma"): acha os temas que existem,
    /// a sequência mais longa primeiro, e deixa como texto o que não casar (o `vejaHtml` do site).
    static func remissoes(_ veja: String, _ porNome: [String: Int]) -> [Remissao] {
        let palavras = veja.split { $0.isWhitespace || $0 == "," || $0 == ";" }.map(String.init)
            .filter { !["e", "ou"].contains($0.lowercased()) }
        var saida: [Remissao] = []
        var solto: [String] = []
        func fecha() {
            if !solto.isEmpty { saida.append(Remissao(texto: solto.joined(separator: " "), tema: nil)) }
            solto = []
        }
        var i = 0
        while i < palavras.count {
            var achou = false
            var j = min(palavras.count, i + 5)
            while j > i {
                let texto = palavras[i..<j].joined(separator: " ")
                if let id = porNome[slug(texto)] {
                    fecha()
                    saida.append(Remissao(texto: texto, tema: id))
                    i = j
                    achou = true
                    break
                }
                j -= 1
            }
            if !achou { solto.append(palavras[i]); i += 1 }
        }
        fecha()
        return saida
    }

    private static func letra(_ nome: String) -> String {
        guard let primeira = Normal.texto(nome).first(where: { $0.isLetter || $0.isNumber }) else { return "#" }
        return String(primeira).uppercased()
    }
}

extension Acervo {
    /// O parágrafo de número dado. Os parágrafos vêm na ordem do livro, então a procura vai pela metade.
    func paragrafo(_ numero: Int) -> Paragrafo? {
        var a = 0, b = paragrafos.count - 1
        while a <= b {
            let meio = (a + b) / 2
            if paragrafos[meio].numero == numero { return paragrafos[meio] }
            if paragrafos[meio].numero < numero { a = meio + 1 } else { b = meio - 1 }
        }
        return paragrafos.first { $0.numero == numero }
    }
}
