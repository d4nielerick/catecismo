import XCTest
@testable import Catecismo

/// Lê o Catecismo que vai dentro do app, o mesmo arquivo de data/ que o site usa.
enum Dados {
    private struct Arquivo: Decodable { let paragrafos: [Paragrafo] }

    static let paragrafos: [Paragrafo] = try! ler("catecismo", Arquivo.self).paragrafos
    static let temas: [Tema] = try! ler("indice_analitico", [Tema].self)
    static let motor = MotorBusca(paragrafos)

    static func ler<T: Decodable>(_ nome: String, _ tipo: T.Type, em pacote: Bundle = .main) throws -> T {
        let url = try XCTUnwrap(pacote.url(forResource: nome, withExtension: "json"), "falta \(nome).json")
        return try JSONDecoder().decode(tipo, from: Data(contentsOf: url))
    }
}

/// A busca em Swift tem de dar o mesmo que `buscar()` de assets/js/search.js.
/// Os valores esperados saem de CatecismoTests/gera-esperados.mjs, que roda o search.js de verdade.
final class BuscaTests: XCTestCase {
    private struct Esperados: Decodable {
        struct Caso: Decodable { let consulta: String; let total: Int; let numeros: [Int] }
        let paragrafos: Int
        let consultas: [Caso]
    }

    private func esperados() throws -> Esperados {
        try Dados.ler("esperados-busca", Esperados.self, em: Bundle(for: BuscaTests.self))
    }

    func testIgualAoSite() throws {
        let esperados = try esperados()
        XCTAssertEqual(Dados.paragrafos.count, esperados.paragrafos, "o Catecismo mudou: rode CatecismoTests/gera-esperados.mjs")
        XCTAssertGreaterThanOrEqual(esperados.consultas.count, 15)
        for caso in esperados.consultas {
            let r = Dados.motor.buscar(caso.consulta)
            XCTAssertEqual(r.total, caso.total, "total de “\(caso.consulta)”")
            XCTAssertEqual(r.numeros, caso.numeros, "parágrafos de “\(caso.consulta)”")
        }
    }

    /// Os casos que a Issue pede estão mesmo no arquivo de esperados.
    func testCasosPedidos() throws {
        let casos = try esperados().consultas
        for pedida in ["eucaristia", "sacramentos", "oração", "oracao", "Trindade", "trindade", "a", "", "Espírito Santo"] {
            XCTAssertTrue(casos.contains { $0.consulta == pedida }, "falta “\(pedida)”")
        }
        XCTAssertTrue(casos.contains { $0.total > MotorBusca.teto && $0.numeros.count == MotorBusca.teto })
    }

    func testRegrasDaBusca() {
        let motor = Dados.motor
        XCTAssertEqual(motor.buscar("oração"), motor.buscar("ORACAO"))
        XCTAssertEqual(motor.buscar("a"), .vazio)
        XCTAssertEqual(motor.buscar("  "), .vazio)
        // Começo de palavra: "oracao" não acha "coracao".
        XCTAssertTrue(Normal.contem(Normal.bytes("A oração e as Orações"), Normal.bytes("oracao")))
        XCTAssertFalse(Normal.contem(Normal.bytes("de todo o coração"), Normal.bytes("oracao")))
        XCTAssertEqual(Normal.posicoes(Normal.bytes("oração, coração, orações"), Normal.bytes("orac")).count, 2)
        // O que passa do teto volta na ordem do livro.
        let muitos = motor.buscar("deus")
        XCTAssertEqual(muitos.numeros.count, MotorBusca.teto)
        XCTAssertEqual(muitos.numeros, muitos.numeros.sorted())
    }

    func testTrecho() {
        let q = Normal.consulta("oração")!
        let texto = String(repeating: "palavra ", count: 40) + "de coração, a Oração cristã é dom" + String(repeating: " final", count: 40)
        let pedacos = Trecho.montar(texto, q)
        XCTAssertEqual(pedacos.filter(\.marcado).map(\.texto), ["Oração"])
        XCTAssertTrue(pedacos.first!.texto.hasPrefix("…"))
        XCTAssertTrue(pedacos.last!.texto.hasSuffix("…"))
        XCTAssertLessThanOrEqual(pedacos.map(\.texto).joined().count, 162)
        // Termo só no título: mostra o começo do parágrafo, sem marca.
        let semMarca = Trecho.montar("Texto curto.", q)
        XCTAssertEqual(semMarca, [Pedaco(texto: "Texto curto.", marcado: false)])
    }

    func testAgrupaPelaEstruturaDoLivro() async {
        let achado = await Dados.motor.achar("eucaristia")
        let blocos = achado?.blocos ?? []
        XCTAssertEqual(achado?.total, Dados.motor.buscar("eucaristia").total)
        XCTAssertEqual(blocos.flatMap { $0.linhas.map(\.numero) }.sorted(), Dados.motor.buscar("eucaristia").numeros)
        // Cada parte abre uma vez só, e todo resultado traz trecho.
        let abertas = blocos.filter(\.abreParte).map(\.parte)
        XCTAssertEqual(abertas.count, Set(blocos.map(\.parte)).count)
        XCTAssertTrue(blocos.allSatisfy { $0.linhas.allSatisfy { !$0.trecho.isEmpty } })
    }

    func testBuscaRapida() {
        measure { _ = Dados.motor.buscar("deus") }
    }

    /// A busca inteira, com agrupamento e trechos, como a tela pede a cada letra.
    func testBuscaComTrechosRapida() {
        let relogio = ContinuousClock()
        var tempos: [Duration] = []
        for consulta in ["deus", "oração", "de", "sacramentos"] {
            let pronto = expectation(description: consulta)
            Task {
                let inicio = relogio.now
                _ = await Dados.motor.achar(consulta)
                tempos.append(relogio.now - inicio)
                pronto.fulfill()
            }
            wait(for: [pronto], timeout: 10)
        }
        print("TEMPOS achar:", tempos)
        XCTAssertLessThan(tempos.max()!, .milliseconds(400))
    }
}
