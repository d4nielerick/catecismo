import BackgroundTasks
import Foundation

/// Os próximos 30 dias ficam no aparelho (leituras, resumo, trechos, comentário, santo; menos de 2 MB),
/// para abrir na hora e sem internet. As vozes não entram: são grandes e continuam só com conexão.
enum Guardados {
    static let dias = 30
    /// O mesmo nome está em BGTaskSchedulerPermittedIdentifiers (project.yml).
    static let tarefa = "com.danielerick.liturgia.renovar"
    private static let chaveFeito = "guardadosEm"

    /// Baixa o que falta (uma vez por dia do calendário) e refaz os avisos das 6h com o que há guardado.
    static func renovar() async {
        // Primeiro os avisos, com o que o aparelho já tem: sem internet eles também se renovam.
        await Avisos.reagendar()
        let hoje = Datas.chave(Date())
        guard UserDefaults.standard.string(forKey: chaveFeito) != hoje else { return }
        let completo = await Servidor.compartilhado.guardarProximos(dias)
        guard !Task.isCancelled else { return }
        if completo { UserDefaults.standard.set(hoje, forKey: chaveFeito) }
        await Avisos.reagendar()
    }

    /// Pede ao iOS para acordar o app uma vez por dia. Quem decide a hora (e se acontece) é o sistema.
    static func pedirProxima() {
        let p = BGAppRefreshTaskRequest(identifier: tarefa)
        p.earliestBeginDate = Date().addingTimeInterval(20 * 3600)
        try? BGTaskScheduler.shared.submit(p)
    }
}

extension Servidor {
    /// Guarda os próximos `n` dias. true se nada ficou para trás por falta de rede.
    func guardarProximos(_ n: Int) async -> Bool {
        limparAntigos()
        var completo = true
        func pegar(_ caminho: String, _ arquivo: URL? = nil) async {
            if await !guardar(caminho, em: arquivo) { completo = false }
        }
        for c in ["data/cards-imagens.json", "data/santos-frases.json", "data/santos/indice.json",
                  "data/catena-publicados.json", "data/catena-autores.json"] { await pegar(c) }
        let santos = doDisco([String: String].self, "data/santos/indice.json") ?? [:]
        let marcados = Dictionary((await indice()?.destaques ?? []).map { ($0.data, $0.nome) }, uniquingKeysWith: { a, _ in a })
        let porData = doDisco(SantosFrases.self, "data/santos-frases.json")?.porData ?? [:]
        let inicio = Calendar.current.startOfDay(for: Date())
        for i in 0..<n {
            guard !Task.isCancelled, let data = Calendar.current.date(byAdding: .day, value: i, to: inicio) else { return false }
            let k = Datas.chave(data)
            await pegar("data/liturgia/\(k).json", arquivoDia(k))
            for p in ["resumos", "trechos", "comentario"] { await pegar("data/liturgia-\(p)/\(k).json") }
            if let r = doDisco(Comentario.self, "data/liturgia-comentario/\(k).json")?.catena?.first {
                await pegar("data/catena/\(r.ev)/\(String(format: "%02d", r.cap)).json")
            }
            let nomes = [guardado(k)?.celebracao, porData[String(k.suffix(5))]?.nome, marcados[k]]
            for slug in Set(nomes.compactMap { $0.flatMap { santos[$0] } }) { await pegar("data/santos/\(slug).json") }
        }
        return completo
    }
}
