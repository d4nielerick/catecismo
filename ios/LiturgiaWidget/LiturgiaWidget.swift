import CoreText
import SwiftUI
import WidgetKit

/// O que o widget mostra de um dia: a celebração, a cor litúrgica, a referência do Evangelho e, quando
/// o site tem, a frase escolhida para o card daquele Evangelho (citação exata, de data/liturgia-trechos).
struct ResumoDoDia {
    let cor: String
    let celebracao: String
    let referencia: String
    let frase: String?
}

/// data/liturgia-trechos/AAAA-MM-DD.json (só o que o widget usa).
private struct TrechosDoDia: Decodable {
    let leituras: String
    let trechos: [String: String]?
}

/// O widget lê o site por conta própria e guarda o que leu: não depende de o app ter sido aberto, e
/// mostra os dias guardados quando não há internet. São dois arquivos pequenos por dia.
enum Loja {
    static let base = URL(string: "https://santadoutrina.com")!
    private static let pasta: URL = {
        let p = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: p, withIntermediateDirectories: true)
        return p
    }()

    /// A cópia guardada vale por meio dia; depois o site é consultado de novo (uma correção chega em horas).
    /// Sem rede, a cópia serve com qualquer idade. 404 (dia sem trecho) devolve nil.
    private static func dados(_ caminho: String) async -> Data? {
        let arquivo = pasta.appendingPathComponent(caminho.replacingOccurrences(of: "/", with: "_"))
        let guardado = try? Data(contentsOf: arquivo)
        if guardado != nil, let d = (try? FileManager.default.attributesOfItem(atPath: arquivo.path))?[.modificationDate] as? Date,
           Date().timeIntervalSince(d) < 12 * 3600 { return guardado }
        var req = URLRequest(url: base.appendingPathComponent(caminho))
        req.timeoutInterval = 8
        guard let (d, r) = try? await URLSession.shared.data(for: req), let http = r as? HTTPURLResponse else { return guardado }
        if http.statusCode == 200 { try? d.write(to: arquivo, options: .atomic); return d }
        if http.statusCode == 404 { try? FileManager.default.removeItem(at: arquivo); return nil }
        return guardado
    }

    static func resumo(_ chave: String) async -> ResumoDoDia? {
        async let a = dados("data/liturgia/\(chave).json")
        async let b = dados("data/liturgia-trechos/\(chave).json")
        guard let bruto = await a, let dia = try? JSONDecoder().decode(Dia.self, from: bruto),
              let ev = dia.leituras.first(where: { $0.tipo == "evangelho" && !$0.alternativa }) else { _ = await b; return nil }
        // O trecho só vale se foi escolhido para as leituras que o dia tem hoje (a mesma regra do app).
        let assinatura = dia.leituras.filter { !$0.alternativa && ["leitura", "salmo", "evangelho"].contains($0.tipo) }
            .map(\.referencia).joined(separator: " | ")
        var frase: String?
        if let t = (await b).flatMap({ try? JSONDecoder().decode(TrechosDoDia.self, from: $0) }), t.leituras == assinatura {
            frase = t.trechos?[ev.referencia]?.trimmingCharacters(in: .whitespacesAndNewlines).capitalizedFirst
        }
        return ResumoDoDia(cor: dia.cor, celebracao: dia.celebracao, referencia: ev.referencia,
                           frase: frase?.isEmpty == false ? frase : nil)
    }

    /// Tira os dias que já passaram há mais de uma semana.
    static func limpar() {
        guard let limite = Calendar.current.date(byAdding: .day, value: -7, to: Date()).map(Datas.chave) else { return }
        for nome in (try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? [] {
            guard let r = nome.range(of: #"\d{4}-\d{2}-\d{2}(?=\.json$)"#, options: .regularExpression), nome[r] < limite else { continue }
            try? FileManager.default.removeItem(at: pasta.appendingPathComponent(nome))
        }
    }
}

struct Entrada: TimelineEntry {
    let date: Date
    let resumo: ResumoDoDia?

    /// Para a galeria de widgets e enquanto o primeiro dia não chega: o Evangelho de 19/12/2026.
    static let exemplo = Entrada(date: Date(), resumo: ResumoDoDia(
        cor: "roxo", celebracao: "Sábado da 3ª Semana do Advento", referencia: "Lc 1,5-25",
        frase: "Não tenhas medo, Zacarias, porque Deus ouviu tua súplica."))
}

struct Provedor: TimelineProvider {
    /// Quantos dias a linha do tempo leva de uma vez: o widget vira o dia sozinho mesmo sem internet.
    static let dias = 7

    func placeholder(in context: Context) -> Entrada { .exemplo }

    func getSnapshot(in context: Context, completion: @escaping (Entrada) -> Void) {
        if context.isPreview { completion(.exemplo); return }
        Task { completion(Entrada(date: Date(), resumo: await Loja.resumo(Datas.chave(Date())))) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        Task {
            Loja.limpar()
            let cal = Calendar.current
            let hoje = cal.startOfDay(for: Date())
            var entradas: [Entrada] = []
            for i in 0..<Self.dias {
                guard let d = cal.date(byAdding: .day, value: i, to: hoje) else { break }
                // Um dia futuro sem leituras guardadas encerra a linha: o próximo pedido tenta de novo.
                guard let r = await Loja.resumo(Datas.chave(d)) else {
                    if i == 0 { entradas.append(Entrada(date: Date(), resumo: nil)) }
                    break
                }
                entradas.append(Entrada(date: i == 0 ? Date() : d, resumo: r))
            }
            // Com o dia de hoje em mãos, volta logo depois da meia-noite; sem ele, tenta de novo em meia hora.
            let amanha = cal.date(byAdding: .day, value: 1, to: hoje)!.addingTimeInterval(5 * 60)
            let volta = entradas.first?.resumo == nil ? Date().addingTimeInterval(30 * 60) : amanha
            completion(Timeline(entries: entradas, policy: .after(volta)))
        }
    }
}

// MARK: Desenho

/// As cores do app (Cores.swift): papel claro e papel noturno.
private struct Tinta {
    let escuro: Bool
    private func cor(_ claro: UInt32, _ noturno: UInt32, _ a: Double = 1, _ aNoturno: Double? = nil) -> Color {
        let h = escuro ? noturno : claro
        return Color(red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255,
                     blue: Double(h & 0xFF) / 255, opacity: escuro ? (aNoturno ?? a) : a)
    }
    var fundo: Color { cor(0xfcfaf7, 0x17140f) }
    var texto: Color { cor(0x000000, 0xf2ebdf) }
    var suave: Color { cor(0x000000, 0xf2ebdf, 0.6) }
    var vermelho: Color { cor(0xcb2e2e, 0xe8665c) }
    /// O tom pastel do tempo litúrgico, o mesmo do título do app (CorLiturgica.titulo).
    func titulo(_ c: String) -> Color {
        switch c {
        case "roxo": return cor(0x9585b3, 0xb9aad8)
        case "verde": return cor(0x7ba287, 0x9cc4a8)
        case "vermelho": return cor(0xcc8b82, 0xe3a79e)
        case "rosa": return cor(0xd7a3b5, 0xe8bccb)
        case "preto": return cor(0x8a837c, 0xaba49a)
        default: return cor(0xc9b27a, 0xdcc892)
        }
    }
}

private enum Letra {
    /// A Inria Serif vai dentro do widget e é registrada na primeira vez que ele desenha.
    static let registrada: Bool = {
        for nome in ["inria-serif-400", "inria-serif-400-italic"] {
            if let u = Bundle.main.url(forResource: nome, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil)
            }
        }
        return true
    }()
    static func leitura(_ t: CGFloat) -> Font { _ = registrada; return .custom("InriaSerif-Regular", fixedSize: t) }
    static func titulo(_ t: CGFloat) -> Font { .custom("TimesNewRomanPS-ItalicMT", fixedSize: t) }
    static func miuda(_ t: CGFloat = 11) -> Font { .system(size: t) }
}

private let dataCurta: DateFormatter = {
    let f = DateFormatter()
    f.calendar = Datas.calendario
    f.locale = Locale(identifier: "pt_BR")
    f.dateFormat = "EEE, d 'de' MMM"
    return f
}()

/// No widget pequeno o dia da semana já está na data: "Sábado da 3ª Semana do Advento" vira "3ª Semana do Advento".
private func celebracaoCurta(_ c: String) -> String {
    c.replacingOccurrences(of: #"^(?:Segunda|Terça|Quarta|Quinta|Sexta)-feira d[ao] (?=\d)|^Sábado d[ao] (?=\d)"#,
                           with: "", options: .regularExpression)
}

struct LiturgiaWidgetView: View {
    let entrada: Entrada
    @Environment(\.widgetFamily) private var familia
    @Environment(\.colorScheme) private var esquema

    var body: some View {
        let t = Tinta(escuro: esquema == .dark)
        Group {
            if let r = entrada.resumo {
                if familia == .systemSmall { pequeno(r, t) } else { medio(r, t) }
            } else { vazio(t) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { t.fundo }
        .widgetURL(URL(string: "liturgia://evangelho"))
    }

    private func cabeca(_ r: ResumoDoDia?, _ t: Tinta) -> some View {
        Text("Liturgia Diária").font(Letra.titulo(16)).foregroundStyle(t.titulo(r?.cor ?? "")).lineLimit(1)
    }
    private func data(_ t: Tinta) -> some View {
        Text(dataCurta.string(from: entrada.date)).font(Letra.miuda()).foregroundStyle(t.suave).lineLimit(1)
    }
    /// O L do ícone, na cor do tempo litúrgico: a assinatura do app no canto.
    private func marca(_ r: ResumoDoDia, _ t: Tinta) -> some View {
        Image("Marca").resizable().scaledToFit().frame(width: 22, height: 22)
            .foregroundStyle(t.titulo(r.cor)).accessibilityHidden(true)
    }
    /// As aspas grandes e apagadas atrás da frase.
    private func aspas(_ t: Tinta, _ tamanho: CGFloat) -> some View {
        Text("“").font(.custom("TimesNewRomanPSMT", fixedSize: tamanho)).foregroundStyle(t.texto.opacity(0.07))
            .frame(height: tamanho * 0.52, alignment: .top).accessibilityHidden(true)
    }

    /// A frase é o widget: grande, com a referência embaixo. Sem frase, a referência toma o lugar dela.
    private func pequeno(_ r: ResumoDoDia, _ t: Tinta) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let f = r.frase {
                Text(f).font(Letra.leitura(17)).foregroundStyle(t.texto)
                    .lineSpacing(1.5).lineLimit(5).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .topLeading) { aspas(t, 96).offset(x: -6, y: -26) }
            } else {
                data(t)
                Spacer(minLength: 4)
                Text("Evangelho").font(Letra.miuda()).foregroundStyle(t.vermelho)
                Text(r.referencia).font(Letra.leitura(24)).foregroundStyle(t.texto).lineLimit(1).minimumScaleFactor(0.6)
            }
            Spacer(minLength: 6)
            HStack(alignment: .bottom) {
                Text(r.frase == nil ? celebracaoCurta(r.celebracao) : r.referencia)
                    .font(Letra.miuda(12)).foregroundStyle(r.frase == nil ? t.suave : t.vermelho)
                    .lineLimit(r.frase == nil ? 2 : 1).minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                marca(r, t)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func medio(_ r: ResumoDoDia, _ t: Tinta) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                data(t)
                Spacer(minLength: 8)
                marca(r, t)
            }
            Spacer(minLength: 4)
            if let f = r.frase {
                Text(f).font(Letra.leitura(22)).foregroundStyle(t.texto)
                    .lineSpacing(2).lineLimit(3).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .topLeading) { aspas(t, 120).offset(x: -7, y: -36) }
            } else {
                // Dia ainda sem frase escolhida: só a referência, como no pequeno.
                Text("Evangelho").font(Letra.miuda()).foregroundStyle(t.vermelho)
                Text(r.referencia).font(Letra.leitura(26)).foregroundStyle(t.texto).lineLimit(1).minimumScaleFactor(0.6)
            }
            Spacer(minLength: 6)
            HStack(alignment: .firstTextBaseline) {
                if r.frase != nil {
                    Text(r.referencia).font(Letra.miuda(12)).foregroundStyle(t.vermelho).lineLimit(1).layoutPriority(1)
                    Spacer(minLength: 10)
                }
                Text(r.celebracao).font(Letra.miuda()).foregroundStyle(t.suave).lineLimit(1).truncationMode(.tail)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func vazio(_ t: Tinta) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            cabeca(nil, t)
            data(t).padding(.top, 2)
            Spacer(minLength: 4)
            Text("Abra o app para ver as leituras de hoje.").font(Letra.leitura(15)).foregroundStyle(t.texto)
                .lineLimit(3).minimumScaleFactor(0.8)
        }
    }
}

@main
struct LiturgiaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "evangelho-do-dia", provider: Provedor()) { LiturgiaWidgetView(entrada: $0) }
            .configurationDisplayName("Evangelho do dia")
            .description("A frase do Evangelho de hoje e a celebração do dia.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
