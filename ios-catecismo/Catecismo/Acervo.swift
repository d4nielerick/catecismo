import Foundation
import Observation

/// Um parágrafo do Catecismo, como está em data/catecismo.json.
struct Paragrafo: Decodable, Identifiable, Hashable {
    let numero: Int
    let texto: String
    let parte: String
    let secao: String
    let capitulo: String
    let artigo: String
    var id: Int { numero }
}

/// Um tema do índice analítico (data/indice_analitico.json).
struct Tema: Decodable, Identifiable, Hashable {
    let id: Int
    let nome: String
    let subtemas: [Subtema]
}

struct Subtema: Decodable, Identifiable, Hashable {
    let id: Int
    let nome: String
    let paragrafos: [Int]
}

/// Tudo o que o app lê: vem de dentro do próprio app, sem rede.
@Observable
final class Acervo {
    private(set) var paragrafos: [Paragrafo] = []
    /// notas[§][marcador] = texto da nota de rodapé (data/notas.json).
    private(set) var notas: [String: [String: String]] = [:]
    private(set) var temas: [Tema] = []
    /// Os trechos de leitura, na ordem do livro, e o sumário montado sobre eles.
    private(set) var grupos: [Grupo] = []
    private(set) var partes: [ParteSumario] = []
    /// Em que grupo está cada parágrafo (posição em `grupos`), pelo número.
    private var grupoDoNumero: [Int: Int] = [:]
    private(set) var pronto = false
    private(set) var erro: String?

    private struct ArquivoCatecismo: Decodable { let paragrafos: [Paragrafo] }

    /// Lê os três arquivos fora da tela principal, para o app abrir sem engasgar.
    func carregar() async {
        guard !pronto else { return }
        do {
            let (p, n, t) = try await Task.detached(priority: .userInitiated) {
                (try Self.ler("catecismo", ArquivoCatecismo.self).paragrafos,
                 try Self.ler("notas", [String: [String: String]].self),
                 try Self.ler("indice_analitico", [Tema].self))
            }.value
            paragrafos = p; notas = n; temas = t
            grupos = Sumario.grupos(p)
            partes = Sumario.partes(grupos)
            for g in grupos { for i in g.faixa { grupoDoNumero[p[i].numero] = g.id } }
            pronto = true
        } catch {
            erro = "Não foi possível abrir o texto do Catecismo."
        }
    }

    func grupo(do numero: Int) -> Grupo? { grupoDoNumero[numero].map { grupos[$0] } }

    /// O nome do trecho como aparece no sumário (artigo, capítulo, seção ou parte, o que houver de mais perto).
    func titulo(de g: Grupo) -> String {
        [g.artigo, g.capitulo, g.secao, g.parte].first { !$0.isEmpty } ?? ""
    }

    func nota(_ marcador: String, paragrafo: Int) -> String? { notas[String(paragrafo)]?[marcador] }

    private static func ler<T: Decodable>(_ nome: String, _ tipo: T.Type) throws -> T {
        guard let url = Bundle.main.url(forResource: nome, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(tipo, from: Data(contentsOf: url))
    }
}
