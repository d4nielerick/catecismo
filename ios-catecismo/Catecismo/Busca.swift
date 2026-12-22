import Foundation

/// Texto pronto para comparar: sem acento e em minúsculas. É o `normalizar` de assets/js/search.js.
enum Normal {
    static func texto(_ s: String) -> String {
        var limpo = String.UnicodeScalarView()
        for e in s.decomposedStringWithCanonicalMapping.unicodeScalars where !(0x300...0x36F).contains(e.value) {
            limpo.append(e)
        }
        return String(limpo).lowercased()
    }

    static func bytes(_ s: String) -> [UInt8] { Array(texto(s).utf8) }

    /// A consulta como o site a lê: sem espaço nas pontas, normalizada. Com menos de 2 letras não há busca.
    static func consulta(_ s: String) -> [UInt8]? {
        let q = texto(s.trimmingCharacters(in: .whitespacesAndNewlines))
        return q.utf16.count < 2 ? nil : Array(q.utf8)
    }

    /// Onde `agulha` aparece em `palheiro` como palavra ou começo de palavra, nunca no meio de outra:
    /// "oracao" acha "oracao" e "oracoes", não "coracao". É o `contemPalavra` do site (a letra de antes não pode ser a–z).
    static func posicoes(_ palheiro: [UInt8], _ agulha: [UInt8], soAPrimeira: Bool = false) -> [Int] {
        guard !agulha.isEmpty, palheiro.count >= agulha.count else { return [] }
        return palheiro.withUnsafeBytes { p in
            agulha.withUnsafeBytes { a in
                var achadas: [Int] = []
                var de = 0
                let base = p.baseAddress!
                while de + a.count <= p.count,
                      let onde = memmem(base + de, p.count - de, a.baseAddress!, a.count) {
                    let i = base.distance(to: UnsafeRawPointer(onde))
                    if i == 0 || !(UInt8(ascii: "a")...UInt8(ascii: "z")).contains(p[i - 1]) {
                        achadas.append(i)
                        if soAPrimeira { break }
                    }
                    de = i + 1
                }
                return achadas
            }
        }
    }

    static func contem(_ palheiro: [UInt8], _ agulha: [UInt8]) -> Bool {
        !posicoes(palheiro, agulha, soAPrimeira: true).isEmpty
    }
}

/// O que a busca devolve: quantos parágrafos casam e quais são mostrados (no máximo 200, na ordem do livro).
struct ResultadoBusca: Equatable, Sendable {
    let total: Int
    let numeros: [Int]
    static let vazio = ResultadoBusca(total: 0, numeros: [])
}

/// Um pedaço do trecho mostrado na lista; `marcado` é o termo buscado.
struct Pedaco: Hashable, Sendable {
    let texto: String
    let marcado: Bool
}

struct LinhaResultado: Identifiable, Hashable, Sendable {
    let numero: Int
    let trecho: [Pedaco]
    var id: Int { numero }
}

/// Os resultados de um mesmo lugar do livro (parte, seção, capítulo e artigo iguais).
struct BlocoResultado: Identifiable, Hashable, Sendable {
    let id: Int
    let parte: String
    /// Só o primeiro bloco de cada parte mostra o nome da parte.
    let abreParte: Bool
    /// O título mais próximo: artigo, capítulo ou seção.
    let titulo: String
    let linhas: [LinhaResultado]
}

/// Uma busca pronta para a tela.
struct Achado: Sendable {
    let consulta: String
    let total: Int
    let blocos: [BlocoResultado]
    var mostrados: Int { blocos.reduce(0) { $0 + $1.linhas.count } }
}

/// A busca do site (assets/js/search.js), refeita em Swift. Tudo em memória, sem rede.
/// O texto é normalizado uma vez, na criação; cada busca só percorre os bytes.
final class MotorBusca: Sendable {
    static let teto = 200

    private struct Item: Sendable {
        let numero: Int
        let texto: [UInt8]
        /// Tamanho do texto original em unidades UTF-16 (o `texto.length` do JavaScript), para a densidade.
        let tamanho: Int
        let artigo: Int
        let capitulo: Int
    }

    private let paragrafos: [Paragrafo]
    private let itens: [Item]
    /// Os títulos de artigo e capítulo, sem repetição: cada um é testado uma vez por busca.
    private let titulos: [[UInt8]]

    init(_ paragrafos: [Paragrafo]) {
        var titulos: [[UInt8]] = []
        var lugar: [String: Int] = [:]
        func indice(_ t: String) -> Int {
            if let i = lugar[t] { return i }
            titulos.append(Normal.bytes(t))
            lugar[t] = titulos.count - 1
            return titulos.count - 1
        }
        self.itens = paragrafos.map {
            Item(numero: $0.numero, texto: Normal.bytes($0.texto), tamanho: $0.texto.utf16.count,
                 artigo: indice($0.artigo), capitulo: indice($0.capitulo))
        }
        self.titulos = titulos
        self.paragrafos = paragrafos
    }

    /// Monta o motor fora da tela principal.
    static func montar(_ paragrafos: [Paragrafo]) async -> MotorBusca { MotorBusca(paragrafos) }

    /// O mesmo que `buscar(query, paragrafos)` do site: total e os números mostrados.
    func buscar(_ consulta: String) -> ResultadoBusca {
        guard let q = Normal.consulta(consulta), let (total, mostrados) = achados(q) else { return .vazio }
        return ResultadoBusca(total: total, numeros: mostrados.map { itens[$0].numero })
    }

    /// Posições (em `itens`) dos parágrafos mostrados e o total que casa. `nil` se a tarefa foi cancelada.
    private func achados(_ q: [UInt8]) -> (total: Int, mostrados: [Int])? {
        let noTitulo = titulos.map { Normal.contem($0, q) }
        var encontrados: [Int] = []
        for (i, item) in itens.enumerated() {
            if i & 255 == 0, Task.isCancelled { return nil }
            if noTitulo[item.artigo] || noTitulo[item.capitulo] || Normal.contem(item.texto, q) {
                encontrados.append(i)
            }
        }
        guard encontrados.count > Self.teto else { return (encontrados.count, encontrados) }

        // Passou do teto: ficam os 200 mais relevantes, e a exibição volta à ordem do livro.
        let pontuados = encontrados.map { (i: $0, s: pontuar(itens[$0], q, noTitulo)) }
            .sorted { $0.s != $1.s ? $0.s > $1.s : itens[$0.i].numero < itens[$1.i].numero }
        let escolhidos = pontuados.prefix(Self.teto).map(\.i).sorted { itens[$0].numero < itens[$1].numero }
        return (encontrados.count, escolhidos)
    }

    /// A relevância do site (`pontuar`): título de artigo vale 6, de capítulo 3; no texto, a contagem
    /// entra com log e a densidade desempata, com teto de 2.
    private func pontuar(_ item: Item, _ q: [UInt8], _ noTitulo: [Bool]) -> Double {
        let noTexto = Normal.posicoes(item.texto, q).count
        var nota = 0.0
        if noTitulo[item.artigo] { nota += 6 }
        if noTitulo[item.capitulo] { nota += 3 }
        if noTexto > 0 {
            nota += 1 + log2(Double(noTexto))
            nota += min(2, (Double(noTexto) / Double(max(1, item.tamanho))) * 800)
        }
        return nota
    }

    /// A busca pronta para a tela: agrupada pela estrutura do livro, cada parágrafo com o seu trecho.
    /// Roda fora da tela principal e devolve `nil` se outra busca a cancelou.
    func achar(_ consulta: String) async -> Achado? {
        guard let q = Normal.consulta(consulta) else { return Achado(consulta: consulta, total: 0, blocos: []) }
        guard let (total, mostrados) = achados(q), !Task.isCancelled else { return nil }
        let blocos = Self.agrupar(mostrados.map { paragrafos[$0] }).enumerated().map { n, grupo in
            BlocoResultado(id: n, parte: grupo.parte, abreParte: grupo.abreParte, titulo: grupo.titulo,
                           linhas: grupo.paragrafos.map { LinhaResultado(numero: $0.numero, trecho: Trecho.montar($0.texto, q)) })
        }
        return Task.isCancelled ? nil : Achado(consulta: consulta, total: total, blocos: blocos)
    }

    struct Grupo {
        let parte: String
        let abreParte: Bool
        let titulo: String
        var paragrafos: [Paragrafo]
    }

    /// O `agrupar` do site: Parte → Seção → Capítulo → Artigo, cada nível na ordem em que aparece.
    static func agrupar(_ lista: [Paragrafo]) -> [Grupo] {
        // A ordem de chegada de cada nível, dentro do nível de cima.
        var chegada: [String: Int] = [:]
        func ordem(_ caminho: String) -> Int {
            if let n = chegada[caminho] { return n }
            chegada[caminho] = chegada.count
            return chegada.count - 1
        }
        let sep = "\u{1}"
        let chaves = lista.map { p -> [Int] in
            let a = p.parte, b = a + sep + p.secao, c = b + sep + p.capitulo, d = c + sep + p.artigo
            return [ordem(a), ordem(b), ordem(c), ordem(d)]
        }
        let ordenados = lista.indices.sorted { chaves[$0].lexicographicallyPrecedes(chaves[$1]) || (chaves[$0] == chaves[$1] && $0 < $1) }

        var grupos: [Grupo] = []
        var anterior: [Int]?
        for i in ordenados {
            let p = lista[i]
            if chaves[i] == anterior {
                grupos[grupos.count - 1].paragrafos.append(p)
            } else {
                let titulo = [p.artigo, p.capitulo, p.secao].first { !$0.isEmpty } ?? ""
                grupos.append(Grupo(parte: p.parte, abreParte: grupos.last?.parte != p.parte, titulo: titulo, paragrafos: [p]))
                anterior = chaves[i]
            }
        }
        return grupos
    }
}

/// O trecho curto mostrado em cada resultado, com o termo marcado (o `trecho` e o `destacar` do site).
enum Trecho {
    /// Recorta `janela` letras em volta da primeira ocorrência e marca todas as que couberem.
    /// Se o termo só está no título do artigo ou do capítulo, mostra o começo do parágrafo.
    static func montar(_ texto: String, _ q: [UInt8], janela: Int = 160) -> [Pedaco] {
        let letras = Array(texto)
        // Cada letra normalizada à parte, para saber a que letra do original pertence cada byte.
        var bytes: [UInt8] = []
        var dona: [Int] = []
        bytes.reserveCapacity(letras.count)
        dona.reserveCapacity(letras.count)
        for (i, letra) in letras.enumerated() {
            if let a = letra.asciiValue {
                bytes.append((65...90).contains(a) ? a + 32 : a)
                dona.append(i)
            } else {
                for b in Normal.bytes(String(letra)) { bytes.append(b); dona.append(i) }
            }
        }
        // Cada ocorrência como faixa de letras do original.
        let marcas: [Range<Int>] = Normal.posicoes(bytes, q).map { dona[$0]..<(dona[$0 + q.count - 1] + 1) }

        var inicio = 0
        if let primeira = marcas.first { inicio = max(0, primeira.lowerBound - janela / 2) }
        var fim = min(letras.count, inicio + janela)
        // Não corta palavra ao meio: anda até o espaço mais perto, sem passar da primeira ocorrência.
        if inicio > 0, let espaco = letras[inicio..<(marcas.first?.lowerBound ?? inicio)].firstIndex(of: " ") { inicio = espaco + 1 }
        if fim < letras.count {
            let piso = max(inicio, marcas.first?.upperBound ?? inicio)
            if let espaco = letras[piso..<fim].lastIndex(of: " "), espaco > piso { fim = espaco }
        }

        var pedacos: [Pedaco] = []
        func junta(_ faixa: Range<Int>, _ marcado: Bool, antes: String = "", depois: String = "") {
            guard !faixa.isEmpty || !antes.isEmpty || !depois.isEmpty else { return }
            pedacos.append(Pedaco(texto: antes + String(letras[faixa]) + depois, marcado: marcado))
        }
        var cursor = inicio
        var primeiro = true
        for m in marcas where m.lowerBound >= cursor && m.upperBound <= fim {
            junta(cursor..<m.lowerBound, false, antes: primeiro && inicio > 0 ? "…" : "")
            primeiro = false
            junta(m, true)
            cursor = m.upperBound
        }
        junta(cursor..<fim, false, antes: primeiro && inicio > 0 ? "…" : "", depois: fim < letras.count ? "…" : "")
        return pedacos
    }
}
