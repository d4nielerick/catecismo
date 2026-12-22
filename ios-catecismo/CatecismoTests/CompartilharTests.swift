import XCTest
@testable import Catecismo

/// O texto que sai ao compartilhar um parágrafo. Os textos daqui são inventados só para o teste.
final class CompartilharTests: XCTestCase {
    private func paragrafo(_ numero: Int, _ texto: String) -> Paragrafo {
        Paragrafo(numero: numero, texto: texto, parte: "", secao: "", capitulo: "", artigo: "")
    }

    func testTiraAChamadaQueTemNota() {
        let saida = Compartilhar.semMarcadores("Primeira frase (12). Segunda frase (13).", notas: ["12": "a", "13": "b"])
        XCTAssertEqual(saida, "Primeira frase. Segunda frase.")
    }

    func testDeixaOParentesesQueNaoENota() {
        let saida = Compartilhar.semMarcadores("São três: (1) um, (2) dois (7).", notas: ["7": "nota"])
        XCTAssertEqual(saida, "São três: (1) um, (2) dois.")
    }

    func testSemNotasOTextoFicaIgual() {
        let texto = "Linha um (3).\nLinha dois."
        XCTAssertEqual(Compartilhar.semMarcadores(texto, notas: [:]), texto)
    }

    func testTextoCompartilhado() {
        let p = paragrafo(1075, "Primeira linha (5).\nSegunda linha (6) com fim.\n")
        let saida = Compartilhar.texto(p, notas: ["5": "x", "6": "y"])
        XCTAssertEqual(saida, """
            Primeira linha.
            Segunda linha com fim.

            Catecismo da Igreja Católica, § 1075
            https://santadoutrina.com/cic/1075/
            """)
    }

    func testNumeroSemPontoDeMilhar() {
        let saida = Compartilhar.texto(paragrafo(2865, "Texto."), notas: [:])
        XCTAssertTrue(saida.hasSuffix("Catecismo da Igreja Católica, § 2865\nhttps://santadoutrina.com/cic/2865/"))
        XCTAssertFalse(saida.contains("2.865"))
    }

    /// Com o texto de verdade: nenhuma chamada com nota sobra, e a referência vem no fim.
    func testComOsDadosDoApp() throws {
        struct Arquivo: Decodable { let paragrafos: [Paragrafo] }
        let pacote = Bundle(for: Marcados.self)
        let paragrafos = try JSONDecoder().decode(
            Arquivo.self, from: Data(contentsOf: XCTUnwrap(pacote.url(forResource: "catecismo", withExtension: "json")))).paragrafos
        let notas = try JSONDecoder().decode(
            [String: [String: String]].self, from: Data(contentsOf: XCTUnwrap(pacote.url(forResource: "notas", withExtension: "json"))))
        XCTAssertEqual(paragrafos.count, 2865)

        var comNota = 0
        for p in paragrafos {
            let dele = notas[String(p.numero)] ?? [:]
            let saida = Compartilhar.texto(p, notas: dele)
            XCTAssertTrue(saida.hasSuffix("\n\nCatecismo da Igreja Católica, § \(p.numero)\nhttps://santadoutrina.com/cic/\(p.numero)/"))
            for marcador in dele.keys where p.texto.contains("(\(marcador))") {
                comNota += 1
                XCTAssertFalse(saida.contains("(\(marcador))"), "§ \(p.numero) ainda traz a chamada (\(marcador))")
            }
        }
        XCTAssertGreaterThan(comNota, 1000)
    }
}
