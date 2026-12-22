import XCTest
@testable import Catecismo

/// O armazenamento dos parágrafos guardados: guardar, tirar, ordem, gravar e reler.
final class MarcadosTests: XCTestCase {
    private var arquivo: URL!

    override func setUp() {
        arquivo = FileManager.default.temporaryDirectory
            .appending(path: "marcados-\(UUID().uuidString)")
            .appending(path: "guardados.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: arquivo.deletingLastPathComponent())
    }

    private func dia(_ n: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + n * 86_400) }

    func testComecaVazio() {
        let m = Marcados(arquivo: arquivo)
        XCTAssertTrue(m.lista.isEmpty)
        XCTAssertFalse(m.tem(1))
    }

    func testGuardarETirar() {
        let m = Marcados(arquivo: arquivo)
        m.guardar(27, em: dia(1))
        XCTAssertTrue(m.tem(27))
        m.tirar(27)
        XCTAssertFalse(m.tem(27))
        XCTAssertTrue(m.lista.isEmpty)
        m.tirar(27) // tirar o que não está não quebra
        XCTAssertTrue(m.lista.isEmpty)
    }

    func testOrdemDoMaisRecenteAoMaisAntigo() {
        let m = Marcados(arquivo: arquivo)
        m.guardar(1075, em: dia(2))
        m.guardar(27, em: dia(1))
        m.guardar(2558, em: dia(3))
        XCTAssertEqual(m.lista.map(\.numero), [2558, 1075, 27])
    }

    func testGuardarDeNovoNaoDuplicaNemMudaAData() {
        let m = Marcados(arquivo: arquivo)
        m.guardar(27, em: dia(1))
        m.guardar(1075, em: dia(2))
        m.guardar(27, em: dia(3))
        XCTAssertEqual(m.lista.map(\.numero), [1075, 27])
        XCTAssertEqual(m.lista.last?.quando, dia(1))
    }

    func testAlternar() {
        let m = Marcados(arquivo: arquivo)
        m.alternar(27)
        XCTAssertTrue(m.tem(27))
        m.alternar(27)
        XCTAssertFalse(m.tem(27))
    }

    func testPersisteERele() {
        let m = Marcados(arquivo: arquivo)
        m.guardar(27, em: dia(1))
        m.guardar(1075, em: dia(2))
        m.guardar(2558, em: dia(3))
        m.tirar(1075)

        // Outro objeto sobre o mesmo arquivo: é o que acontece ao fechar e abrir o app.
        let relido = Marcados(arquivo: arquivo)
        XCTAssertEqual(relido.lista.map(\.numero), [2558, 27])
        XCTAssertEqual(relido.lista.map(\.quando), [dia(3), dia(1)])
    }

    func testArquivoEstragadoAbreVazioEVoltaAGravar() throws {
        try FileManager.default.createDirectory(at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("isto não é json".utf8).write(to: arquivo)
        let m = Marcados(arquivo: arquivo)
        XCTAssertTrue(m.lista.isEmpty)
        m.guardar(27, em: dia(1))
        XCTAssertEqual(Marcados(arquivo: arquivo).lista.map(\.numero), [27])
    }
}
