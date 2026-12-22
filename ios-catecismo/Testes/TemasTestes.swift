import XCTest
@testable import Catecismo

/// O índice de temas como a tela o mostra: nomes sem remissão colada e parágrafos que existem.
final class TemasTestes: XCTestCase {
    private static let indice = IndiceTemas(Dados.temas)
    private var indice: IndiceTemas { Self.indice }

    private func casa(_ padrao: String, _ texto: String, _ opcoes: NSRegularExpression.Options = [.caseInsensitive]) -> Bool {
        let re = try! NSRegularExpression(pattern: padrao, options: opcoes)
        return re.firstMatch(in: texto, range: NSRange(texto.startIndex..., in: texto)) != nil
    }

    func testOs588TemasAparecem() {
        XCTAssertEqual(Dados.temas.count, 588)
        XCTAssertEqual(indice.temas.count, 588)
        XCTAssertEqual(Set(indice.temas.map(\.id)), Set(Dados.temas.map(\.id)))
        XCTAssertEqual(indice.letras.reduce(0) { $0 + $1.temas.count }, 588)
        XCTAssertEqual(indice.letras.map(\.letra), indice.letras.map(\.letra).sorted())
    }

    func testNenhumNomeMostraRemissao() {
        for t in indice.temas {
            XCTAssertFalse(t.nome.isEmpty, "tema \(t.id) sem nome")
            XCTAssertFalse(casa(#"\bvide\b|\bconforme\b|\bcf\b"#, t.nome), "tema: \(t.nome)")
            for s in t.subtemas {
                XCTAssertFalse(s.nome.isEmpty, "subtema \(s.id) sem nome")
                XCTAssertFalse(casa(#"\bvide\b|\bcf\b"#, s.nome), "subtema: \(s.nome)")
                // "conforme" só fica quando é o próprio texto ("Juramento conforme a tradição da Igreja").
                XCTAssertFalse(casa(#"\bconforme\s+[\p{Lu}"]"#, s.nome, []), "subtema: \(s.nome)")
            }
        }
        // As palavras que só parecem remissão continuam inteiras.
        let subtemas = indice.temas.flatMap(\.subtemas).map(\.nome)
        XCTAssertTrue(indice.temas.contains { $0.nome == "Vinho/vinha/videira" })
        XCTAssertTrue(subtemas.contains("Juramento conforme a tradição da Igreja"))
        XCTAssertTrue(subtemas.contains("Textos dos cantos sacros conformes com a doutrina católica"))
        XCTAssertTrue(subtemas.contains("Dever de educar e ajudar os filhos"))
    }

    func testTodoParagrafoDoIndiceExiste() {
        let existentes = Set(Dados.paragrafos.map(\.numero))
        var vistos = 0
        for t in indice.temas {
            for s in t.subtemas {
                XCTAssertFalse(s.paragrafos.isEmpty, "subtema vazio: \(s.nome)")
                for n in s.paragrafos {
                    XCTAssertTrue(existentes.contains(n), "§ \(n) em \(t.nome) › \(s.nome)")
                    vistos += 1
                }
            }
        }
        // Nenhum parágrafo da fonte se perde na limpeza.
        XCTAssertEqual(vistos, Dados.temas.reduce(0) { $0 + $1.subtemas.reduce(0) { $0 + $1.paragrafos.count } })
    }

    func testRemissaoViraLigacao() throws {
        func tema(_ nome: String) throws -> TemaDoIndice { try XCTUnwrap(indice.temas.first { $0.nome == nome }, nome) }
        XCTAssertEqual(IndiceTemas.separar("Advento vide também: espera consumação").nome, "Advento")
        XCTAssertEqual(IndiceTemas.separar("Advento vide também: espera consumação").veja, "espera consumação")
        XCTAssertEqual(IndiceTemas.separar("Arte - vide também ícone(s) e imagens sacras").nome, "Arte")
        XCTAssertEqual(IndiceTemas.separar("Fé cf crer").nome, "Fé")

        let amor = try tema("Amor")
        XCTAssertEqual(amor.verTambem, [Remissao(texto: "caridade", tema: try tema("Caridade").id)])
        let bom = try tema("Bom")
        XCTAssertEqual(bom.verTambem, [Remissao(texto: "bem", tema: try tema("Bem").id)])

        // Toda ligação leva a um tema que existe, tem parágrafos e não é o próprio.
        var ligadas = 0
        for t in indice.temas {
            for r in t.verTambem {
                guard let id = r.tema else { continue }
                let destino = try XCTUnwrap(indice.tema(id))
                XCTAssertNotEqual(id, t.id)
                XCTAssertGreaterThan(destino.paragrafos, 0)
                XCTAssertEqual(IndiceTemas.slug(destino.nome), IndiceTemas.slug(r.texto))
                ligadas += 1
            }
        }
        XCTAssertGreaterThan(ligadas, 50)
    }

    func testTemasQueCasamComABusca() {
        XCTAssertTrue(indice.casam("oracao").contains { $0.nome == "Oração" })
        XCTAssertFalse(indice.casam("oracao").contains { $0.nome.lowercased().contains("coração") })
        XCTAssertTrue(indice.casam("a").isEmpty)
        XCTAssertTrue(indice.casam("a", minimo: 1).contains { $0.nome == "Abba" })
    }
}
