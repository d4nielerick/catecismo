import Foundation
import Observation

/// Um parágrafo guardado e quando foi guardado.
struct Marcado: Codable, Hashable, Identifiable {
    let numero: Int
    let quando: Date
    var id: Int { numero }
}

/// Os parágrafos que a pessoa guardou. Ficam só no aparelho, num arquivo do próprio app: sem conta e sem rede.
@Observable
final class Marcados {
    /// Do mais recente ao mais antigo.
    private(set) var lista: [Marcado] = []
    @ObservationIgnored private let arquivo: URL

    /// O arquivo de verdade fica em Application Support; os testes passam outro.
    init(arquivo: URL = Marcados.arquivoPadrao) {
        self.arquivo = arquivo
        if let dados = try? Data(contentsOf: arquivo),
           let lidos = try? JSONDecoder().decode([Marcado].self, from: dados) {
            lista = Self.emOrdem(lidos)
        }
    }

    static var arquivoPadrao: URL {
        URL.applicationSupportDirectory.appending(path: "guardados.json")
    }

    func tem(_ numero: Int) -> Bool { lista.contains { $0.numero == numero } }

    /// Guardar de novo o que já está guardado não muda nada (nem a data).
    func guardar(_ numero: Int, em quando: Date = .now) {
        guard !tem(numero) else { return }
        lista = Self.emOrdem(lista + [Marcado(numero: numero, quando: quando)])
        gravar()
    }

    func tirar(_ numero: Int) {
        guard tem(numero) else { return }
        lista.removeAll { $0.numero == numero }
        gravar()
    }

    func alternar(_ numero: Int) {
        if tem(numero) { tirar(numero) } else { guardar(numero) }
    }

    /// Mais recente primeiro; na mesma data, o número menor primeiro. Um número só aparece uma vez.
    private static func emOrdem(_ itens: [Marcado]) -> [Marcado] {
        var vistos = Set<Int>()
        return itens
            .sorted { $0.quando != $1.quando ? $0.quando > $1.quando : $0.numero < $1.numero }
            .filter { vistos.insert($0.numero).inserted }
    }

    private func gravar() {
        do {
            try FileManager.default.createDirectory(at: arquivo.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try JSONEncoder().encode(lista).write(to: arquivo, options: .atomic)
        } catch {
            // Sem espaço ou sem permissão: a lista vale até fechar o app.
        }
    }
}
