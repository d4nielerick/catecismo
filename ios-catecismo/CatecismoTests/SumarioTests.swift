import XCTest
@testable import Catecismo

final class SumarioTests: XCTestCase {
    private func partes() throws -> [ParteSumario] {
        struct Arquivo: Decodable { let paragrafos: [Paragrafo] }
        let url = try XCTUnwrap(Bundle(for: Acervo.self).url(forResource: "catecismo", withExtension: "json"))
        let lidos = try JSONDecoder().decode(Arquivo.self, from: Data(contentsOf: url)).paragrafos
        return Sumario.partes(Sumario.grupos(lidos))
    }

    /// O Prólogo é uma linha só e não ganha cabeçalho repetido; as quatro partes continuam com o delas.
    func testSoOPrologoEUmTrechoSo() throws {
        let partes = try partes()
        XCTAssertEqual(partes.count, 5)
        XCTAssertEqual(partes.filter(\.eUmTrechoSo).map(\.titulo), ["PRÓLOGO"])
    }
}
