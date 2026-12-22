import Foundation
import UIKit

/// O site respondeu que o dia não existe (404): não é falta de internet, e tentar de novo não adianta.
enum ErroDia: Error { case semLeituras }

/// Lê o que o site já publica. O app não tem servidor próprio: tudo vem de santadoutrina.com.
actor Servidor {
    static let compartilhado = Servidor()
    static let base = URL(string: "https://santadoutrina.com")!

    private let sessao: URLSession
    /// Os dias e os textos: em Application Support, que o iOS não esvazia (fora do backup: dá para baixar de novo).
    private let pasta: URL
    /// As pinturas: em Caches, que o sistema pode limpar se faltar espaço.
    private let pastaImagens: URL
    private var memoria: [String: Dia] = [:]

    init(sessao: URLSession = .shared) {
        var sessao = sessao
        #if DEBUG
        // Depuração: `-semRede YES` finge que não há internet (o simulador não tem modo avião).
        if UserDefaults.standard.bool(forKey: "semRede") {
            let c = URLSessionConfiguration.ephemeral
            c.connectionProxyDictionary = ["HTTPSEnable": 1, "HTTPSProxy": "127.0.0.1", "HTTPSPort": 9]
            sessao = URLSession(configuration: c)
        }
        #endif
        self.sessao = sessao
        let fm = FileManager.default
        pastaImagens = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("liturgia-v2", isDirectory: true)
        var dias = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("liturgia", isDirectory: true)
        try? fm.createDirectory(at: pastaImagens, withIntermediateDirectories: true)
        try? fm.createDirectory(at: dias, withIntermediateDirectories: true)
        var v = URLResourceValues()
        v.isExcludedFromBackup = true
        try? dias.setResourceValues(v)
        pasta = dias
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
        let arquivo = arquivoDia(chave)
        guard let dados = try? Data(contentsOf: arquivo), let d = try? JSONDecoder().decode(Dia.self, from: dados) else { return nil }
        memoria[chave] = d
        return d
    }

    /// Pergunta ao site pelo dia já mostrado a partir da cópia: devolve o dia novo só se o arquivo
    /// mudou (correção no site); nil se é igual ou se não há rede.
    func renovar(_ chave: String) async -> Dia? {
        let antes = try? Data(contentsOf: arquivoDia(chave))
        guard let (d, dados) = try? await baixarComDados(chave), dados != antes else { return nil }
        return d
    }

    private func baixar(_ chave: String) async throws -> Dia? { try await baixarComDados(chave)?.0 }

    /// Baixa o dia do site e guarda no disco e na memória. nil se o site não respondeu 200;
    /// no 404 (dia que o site não tem) lança ErroDia.semLeituras.
    private func baixarComDados(_ chave: String) async throws -> (Dia, Data)? {
        var req = URLRequest(url: Self.base.appendingPathComponent("data/liturgia/\(chave).json"))
        req.cachePolicy = .reloadRevalidatingCacheData
        req.timeoutInterval = 8
        let (dados, resp) = try await sessao.data(for: req)
        if (resp as? HTTPURLResponse)?.statusCode == 404 { throw ErroDia.semLeituras }
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let d = try JSONDecoder().decode(Dia.self, from: dados)
        try? dados.write(to: arquivoDia(chave), options: .atomic)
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

    func arquivoDia(_ chave: String) -> URL { pasta.appendingPathComponent("\(chave).json") }

    /// Um arquivo já guardado, sem rede e sem ocupar a memória (para o download dos próximos dias).
    func doDisco<T: Decodable>(_ tipo: T.Type, _ caminho: String) -> T? {
        (try? Data(contentsOf: arquivoCache(caminho))).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    /// Guarda um arquivo do site no disco se falta ou se a cópia tem mais de uma semana (abrir o dia com
    /// internet já o confere na hora). false só se a rede falhou: um 404 é um dia sem aquele texto.
    func guardar(_ caminho: String, em destino: URL? = nil) async -> Bool {
        let arquivo = destino ?? arquivoCache(caminho)
        if let d = (try? FileManager.default.attributesOfItem(atPath: arquivo.path))?[.modificationDate] as? Date,
           Date().timeIntervalSince(d) < 7 * 86400 { return true }
        var req = URLRequest(url: Self.base.appendingPathComponent(caminho))
        req.timeoutInterval = 12
        req.allowsConstrainedNetworkAccess = false   // "Modo de Dados Reduzidos": não adianta nada
        guard let (d, r) = try? await sessao.data(for: req), let http = r as? HTTPURLResponse else { return false }
        if http.statusCode == 404 { return true }
        guard http.statusCode == 200 else { return false }
        return (try? d.write(to: arquivo, options: .atomic)) != nil
    }

    /// Tira do aparelho os dias com mais de um mês.
    func limparAntigos() {
        guard let limite = Calendar.current.date(byAdding: .day, value: -31, to: Date()).map(Datas.chave) else { return }
        for nome in (try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? [] {
            guard let r = nome.range(of: #"\d{4}-\d{2}-\d{2}(?=\.json$)"#, options: .regularExpression), nome[r] < limite else { continue }
            try? FileManager.default.removeItem(at: pasta.appendingPathComponent(nome))
        }
    }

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
        let arquivo = pastaImagens.appendingPathComponent(
            externo ? "ext-\(abs(caminhoOuURL.hashValue))" : caminhoOuURL.replacingOccurrences(of: "/", with: "_"))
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
