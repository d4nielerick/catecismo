import Foundation
import UIKit

/// Lê o que o site já publica. O app não tem servidor próprio: tudo vem de santadoutrina.com.
actor Servidor {
    static let compartilhado = Servidor()
    static let base = URL(string: "https://santadoutrina.com")!

    private let sessao: URLSession
    private let pasta: URL
    private var memoria: [String: Dia] = [:]

    init(sessao: URLSession = .shared) {
        self.sessao = sessao
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        pasta = caches.appendingPathComponent("liturgia-v2", isDirectory: true)   // v2: descarta dias guardados antes de 13/10 (São Carlo Acutis)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
    }

    /// Leituras de um dia ("AAAA-MM-DD"). A rede vem primeiro (uma correção feita no site chega a quem
    /// já tinha o dia guardado, como no site desde 13/10); a cópia do aparelho cobre a falta de conexão.
    /// Na mesma sessão do app, o dia já lido fica na memória.
    func dia(_ chave: String) async throws -> Dia {
        if let d = memoria[chave] { return d }
        do {
            if let d = try await baixar(chave) { return d }
        } catch {
            if let d = guardado(chave) { return d }
            throw error
        }
        if let d = guardado(chave) { return d }
        throw URLError(.badServerResponse)
    }

    /// O dia que o aparelho já tem (memória ou disco), sem rede: a página abre na hora com ele.
    func guardado(_ chave: String) -> Dia? {
        if let d = memoria[chave] { return d }
        let arquivo = pasta.appendingPathComponent("\(chave).json")
        guard let dados = try? Data(contentsOf: arquivo), let d = try? JSONDecoder().decode(Dia.self, from: dados) else { return nil }
        memoria[chave] = d
        return d
    }

    /// Pergunta ao site pelo dia já mostrado a partir da cópia: devolve o dia novo só se o arquivo
    /// mudou (correção no site); nil se é igual ou se não há rede.
    func renovar(_ chave: String) async -> Dia? {
        let antes = try? Data(contentsOf: pasta.appendingPathComponent("\(chave).json"))
        guard let (d, dados) = try? await baixarComDados(chave), dados != antes else { return nil }
        return d
    }

    private func baixar(_ chave: String) async throws -> Dia? { try await baixarComDados(chave)?.0 }

    /// Baixa o dia do site e guarda no disco e na memória. nil se o site não respondeu 200.
    private func baixarComDados(_ chave: String) async throws -> (Dia, Data)? {
        var req = URLRequest(url: Self.base.appendingPathComponent("data/liturgia/\(chave).json"))
        req.cachePolicy = .reloadRevalidatingCacheData
        req.timeoutInterval = 8
        let (dados, resp) = try await sessao.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let d = try JSONDecoder().decode(Dia.self, from: dados)
        try? dados.write(to: pasta.appendingPathComponent("\(chave).json"), options: .atomic)
        memoria[chave] = d
        return (d, dados)
    }

    /// Pontinhos do calendário (santos e Nossa Senhora). Cache em disco: muda pouco.
    func indice() async -> Indice? {
        let arquivo = pasta.appendingPathComponent("indice.json")
        let url = Self.base.appendingPathComponent("data/liturgia/indice.json")
        if let (dados, resp) = try? await sessao.data(from: url), (resp as? HTTPURLResponse)?.statusCode == 200,
           let i = try? JSONDecoder().decode(Indice.self, from: dados) {
            try? dados.write(to: arquivo, options: .atomic)
            return i
        }
        return (try? Data(contentsOf: arquivo)).flatMap { try? JSONDecoder().decode(Indice.self, from: $0) }
    }

    // MARK: Outros arquivos do site (resumo, trechos, santos, comentário, pinturas)

    private var json: [String: Data] = [:]
    private var imagens: [String: UIImage] = [:]

    private func arquivoCache(_ caminho: String) -> URL {
        pasta.appendingPathComponent(caminho.replacingOccurrences(of: "/", with: "_"))
    }

    /// Um JSON do site. `fixo`: o arquivo não muda (ou muda pouco), então o disco basta e a rede
    /// só é usada na falta dele; senão a rede vem primeiro e o disco cobre a falta de conexão.
    /// 404 vira nil (dia sem resumo, sem trecho…), e o nil não fica guardado.
    func dados(_ caminho: String, fixo: Bool = false) async -> Data? {
        if let d = json[caminho] { return d }
        let arquivo = arquivoCache(caminho)
        if Self.soDisco { return try? Data(contentsOf: arquivo) }
        if fixo, let d = try? Data(contentsOf: arquivo) { json[caminho] = d; return d }
        var req = URLRequest(url: Self.base.appendingPathComponent(caminho))
        req.timeoutInterval = 12
        if let (d, resp) = try? await sessao.data(for: req), let http = resp as? HTTPURLResponse {
            if http.statusCode == 200 {
                try? d.write(to: arquivo, options: .atomic)
                json[caminho] = d
                return d
            }
            if http.statusCode == 404 { try? FileManager.default.removeItem(at: arquivo); return nil }
        }
        return try? Data(contentsOf: arquivo)
    }

    func objeto<T: Decodable>(_ tipo: T.Type, _ caminho: String, fixo: Bool = false) async -> T? {
        guard let d = await dados(caminho, fixo: fixo) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    /// Imagem (as pinturas dos cards são .webp; a do santo vem da Wikipédia, com URL inteira).
    func imagem(_ caminhoOuURL: String) async -> UIImage? {
        if let i = imagens[caminhoOuURL] { return i }
        let externo = caminhoOuURL.hasPrefix("http")
        let arquivo = arquivoCache(externo ? "ext-\(abs(caminhoOuURL.hashValue))" : caminhoOuURL)
        var dados = try? Data(contentsOf: arquivo)
        if dados == nil {
            guard let url = externo ? URL(string: caminhoOuURL) : Self.base.appendingPathComponent(caminhoOuURL) else { return nil }
            var req = URLRequest(url: url)
            req.setValue("LiturgiaDiaria-iOS/1.0 (santadoutrina.com)", forHTTPHeaderField: "User-Agent")
            if let (d, r) = try? await sessao.data(for: req), (r as? HTTPURLResponse)?.statusCode == 200 {
                dados = d
                if !externo { try? d.write(to: arquivo, options: .atomic) }
            }
        }
        guard let dados, let img = UIImage(data: dados) else { return nil }
        imagens[caminhoOuURL] = img
        return img
    }

    static func urlAudio(dia: String, nome: String) -> URL {
        base.appendingPathComponent("data/liturgia-audio/\(dia)/\(nome).mp3")
    }

    /// O áudio só existe para os dias em que a voz já foi gerada.
    /// Ligado (com `$soDisco.withValue(true)`), as leituras de JSON não vão à rede: só memória e disco.
    /// É o que deixa a página abrir na hora com o que o aparelho já tem.
    @TaskLocal static var soDisco = false

    /// Quais leituras do dia têm voz, da última vez que o site foi consultado (abre na hora, sem rede).
    nonisolated static func audiosGuardados(_ dia: String) -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: "audios-\(dia)") ?? [])
    }
    nonisolated static func guardarAudios(_ a: Set<String>, _ dia: String) {
        UserDefaults.standard.set(a.sorted(), forKey: "audios-\(dia)")
    }

    func temAudio(dia: String, nome: String) async -> Bool {
        var req = URLRequest(url: Self.base.appendingPathComponent("data/liturgia-audio/\(dia)/\(nome).json"))
        req.httpMethod = "HEAD"
        return ((try? await sessao.data(for: req).1) as? HTTPURLResponse)?.statusCode == 200
    }
}
