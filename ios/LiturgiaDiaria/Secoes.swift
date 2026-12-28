import SwiftUI

// As partes da página do dia além das leituras: o nome da celebração com "Saiba mais" e o
// compartilhar do santo, o resumo das leituras, as leituras alternativas ("ou …") e o comentário
// dos Padres (Catena Aurea) com os §§ do Catecismo.

// MARK: Nome do dia

struct NomeDoDia: View {
    let nome: String
    let santo: SantosFrases.Frase?
    /// Santo de devoção lembrado na data, sem frase nem card.
    var lembrado: String? = nil
    let saibaMais: Bool
    var saibaMaisLembrado = false
    var abrirSobre: () -> Void
    var abrirLembrado: () -> Void = {}
    var compartilharSanto: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !nome.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    titulo(nome, 16, Estilo.tinta, saibaMais, abrirSobre)
                    if santo != nil && (santo?.nome ?? nome) == nome { botao }
                }
            }
            if let s = santo, let n = s.nome, n != nome {
                // santo lembrado na data, em dia comum ou domingo (porData)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    titulo(n, nome.isEmpty ? 16 : 14, nome.isEmpty ? Estilo.tinta : Estilo.suave, saibaMaisLembrado, abrirLembrado)
                    botao
                }
            } else if let lembrado {
                titulo(lembrado, nome.isEmpty ? 16 : 14, nome.isEmpty ? Estilo.tinta : Estilo.suave, saibaMaisLembrado, abrirLembrado)
            }
        }
    }

    /// O nome e, quando há texto, "SAIBA MAIS" na mesma linha; tocar em qualquer um dos dois abre.
    private func titulo(_ n: String, _ tamanho: CGFloat, _ cor: Color, _ mais: Bool, _ abrir: @escaping () -> Void) -> some View {
        (Text(n).font(Estilo.leituraItalicoD(tamanho)).foregroundColor(cor)
         + (mais ? Text("  SAIBA MAIS").font(Estilo.sans(9, .semibold)).foregroundColor(Estilo.vermelho).kerning(0.72)
            .baselineOffset(1.5) : Text("")))
            .lineSpacing(5)
            .contentShape(Rectangle())
            .onTapGesture { if mais { abrir() } }
            .accessibilityAddTraits(mais ? .isButton : [])
            .accessibilityHint(mais ? "Abre o resumo da Wikipédia" : "")
    }

    private var botao: some View {
        Button(action: compartilharSanto) {
            IconeCompartilhar()
                .stroke(style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                .foregroundStyle(Estilo.vermelho)
                .frame(width: 17, height: 17)
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(Afunda())
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 9 }
        .accessibilityLabel("Compartilhar uma frase de \(santo?.nome ?? nome)")
    }
}

// MARK: Resumo das leituras (.lp-resumo)

struct ResumoView: View {
    let texto: String
    let hoje: Bool
    let cor: String
    @State private var aberto = Depuracao.ligado("abrirResumo")   // depuração

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("RESUMO DAS LEITURAS").font(Estilo.sans(9.5, .semibold)).kerning(0.8).foregroundStyle(Estilo.suave)
                Spacer()
                Text(aberto ? "OCULTAR" : "MOSTRAR").font(Estilo.sans(9.5, .semibold)).kerning(0.8).foregroundStyle(Estilo.tinta)
            }
            .frame(minHeight: 22)
            if aberto {
                Text("\(hoje ? "Hoje" : "Neste dia"), \(texto)")
                    .font(Estilo.leituraD(15)).foregroundStyle(Estilo.texto).lineSpacing(15 * 0.6)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, aberto ? 17 : 11)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(CorLiturgica.titulo(cor).opacity(0.1)))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { aberto.toggle() } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(aberto ? "Oculta o resumo" : "Mostra o resumo")
    }
}

// MARK: Outra missa do dia (.missa-extra)

/// Missa além da principal (Vigília, Noite, Aurora…): o nome em Times itálico, recolhida;
/// aberta, mostra as leituras no mesmo desenho, sem voz nem compartilhar.
struct MissaExtra: View {
    let missa: Missa
    let dia: Dia
    @State private var aberta = false

    var body: some View {
        let bs = missa.blocos
        VStack(alignment: .leading, spacing: 0) {
            Divisor()
            Button { withAnimation(.easeInOut(duration: 0.3)) { aberta.toggle() } } label: {
                HStack(alignment: .center, spacing: 10) {
                    Text(missa.nome ?? "Outra missa").font(Estilo.titulo(32)).foregroundStyle(Estilo.tinta)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: aberta ? "minus" : "plus").font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Estilo.vermelho).accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberta ? "Recolhe as leituras desta missa" : "Mostra as leituras desta missa")
            if aberta {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(bs.enumerated()), id: \.offset) { i, b in
                        if i > 0 { Divisor() }
                        LeituraView(leitura: b.leitura, dia: dia, audio: nil)
                        ForEach(b.alternativas) { l in Alternativa(leitura: l, dia: dia) }
                    }
                }
                .padding(.top, 40)
                .transition(.opacity)
            }
        }
    }
}

// MARK: Leitura alternativa (.leitura-alt)

struct Alternativa: View {
    let leitura: Leitura
    let dia: Dia
    @State private var aberta = Depuracao.ligado("abrirAlternativas")   // depuração

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Line().stroke(style: StrokeStyle(lineWidth: 1, dash: [1, 3])).foregroundStyle(Estilo.tinta.opacity(0.28))
                .frame(height: 1)
            Button { withAnimation(.easeInOut(duration: 0.3)) { aberta.toggle() } } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(aberta ? 90 : 0)).foregroundStyle(Estilo.suave)
                    (Text("ou ").font(Estilo.leituraItalicoD(15)).foregroundColor(Estilo.vermelho)
                     + Text(leitura.rotulo + (leitura.referencia.isEmpty ? "" : " · \(leitura.referencia)"))
                        .font(Estilo.leituraD(14.5)).foregroundColor(Estilo.suave))
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberta ? "Recolhe a leitura" : "Mostra esta leitura à escolha")
            if aberta {
                LeituraView(leitura: leitura, dia: dia, audio: nil, soCorpo: true)
                    .padding(.top, 6)
                    .transition(.opacity)
            }
        }
        .padding(.top, 28)
    }
}

struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

// MARK: Comentário dos Padres (.lp-comentario)

enum Glosa {
    /// comLema: as palavras do Evangelho entre aspas ficam em itálico (sem as aspas), como na glosa.
    static func texto(_ s: String, tamanho t: CGFloat) -> Text {
        var saida = Text("")
        var resto = Substring(s)
        while let a = resto.firstIndex(of: "\""), let b = resto[resto.index(after: a)...].firstIndex(of: "\""),
              resto.distance(from: a, to: b) > 3 {
            saida = saida + Text(String(resto[..<a])).font(Estilo.leituraD(t))
                + Text(String(resto[resto.index(after: a)..<b])).font(Estilo.leituraItalicoD(t))
            resto = resto[resto.index(after: b)...]
        }
        return saida + Text(String(resto)).font(Estilo.leituraD(t))
    }

    /// Nome do Padre em versalete (a 1ª letra de cada palavra grande, o resto em maiúsculas menores).
    static func versalete(_ nome: String, _ t: CGFloat) -> Text {
        var saida = Text("")
        for (i, palavra) in nome.split(separator: " ").enumerated() {
            if i > 0 { saida = saida + Text(" ").font(Estilo.sans(t)) }
            let p = String(palavra)
            let primeira = String(p.prefix(1)), resto = String(p.dropFirst())
            if primeira == primeira.uppercased() && primeira != primeira.lowercased() {
                saida = saida + Text(primeira).font(.custom("InriaSerif-Bold", fixedSize: t))
                    + Text(resto.uppercased()).font(.custom("InriaSerif-Bold", fixedSize: t * 0.78))
            } else {
                saida = saida + Text(p.uppercased()).font(.custom("InriaSerif-Bold", fixedSize: t * 0.78))
            }
        }
        return saida.foregroundColor(Estilo.vermelho).kerning(0.6)
    }
}

struct ComentarioView: View {
    let comentario: ComentarioPronto
    var abrirInteiro: () -> Void
    @Environment(\.openURL) private var abrir

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ornamento.padding(.bottom, 36)
            if !comentario.destaques.isEmpty {
                rotulo("Os Padres sobre o Evangelho")
                (Text("Da ") + Text("Catena Aurea").font(Estilo.leituraItalicoD(14.7)) + Text(" de São Tomás de Aquino sobre \(comentario.evangelho)"))
                    .font(Estilo.leituraD(14.7)).italic().foregroundStyle(Estilo.suave)
                    .padding(.bottom, 4)
                if let tema = comentario.tema {
                    Text(tema).font(Estilo.titulo(21.6)).foregroundStyle(Estilo.tinta).tracking(-0.2)
                        .padding(.bottom, 16)
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(comentario.destaques) { f in
                        (Glosa.versalete(f.autor, 14.5) + Text(". ").font(Estilo.leituraD(14.5)) + Glosa.texto(f.texto, tamanho: 14.5))
                            .foregroundStyle(Estilo.texto).lineSpacing(14.5 * 0.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    if !comentario.inteiro.isEmpty {
                        Button(action: abrirInteiro) { linkRotulo("Ler o comentário inteiro") }.buttonStyle(.plain)
                    }
                    if let cap = comentario.capitulo {
                        Button { abrir(cap.url) } label: {
                            Text("Ler \(cap.nome) inteiro comentado pelos Padres →")
                                .font(Estilo.sans(11.2, .semibold)).kerning(1.1).foregroundStyle(Estilo.vermelho)
                                .textCase(.uppercase).multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 6)
            }
            if !comentario.catecismo.isEmpty || !comentario.padres.isEmpty {
                rotulo("No Catecismo").padding(.top, comentario.destaques.isEmpty ? 0 : 32)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(comentario.catecismo) { g in
                        VStack(alignment: .leading, spacing: 10) {
                            if !g.rotulo.isEmpty { subtitulo(g.rotulo) }
                            ForEach(g.itens, id: \.numero) { p in itemCatecismo(p, chave: "\(g.id)-\(p.numero)") }
                        }
                    }
                    if !comentario.padres.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            subtitulo("Os Padres de hoje no Catecismo")
                            ForEach(comentario.padres) { p in
                                Button { abrir(Self.pagina(p.numero)) } label: { linhaCatecismo(p.nome, p.numero, p.frase) }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("Abre o parágrafo no Catecismo")
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Os §§ abertos (grupo + número: o mesmo § pode servir a duas leituras).
    @State private var abertos: Set<String> = []

    private static func pagina(_ n: Int) -> URL { URL(string: "https://santadoutrina.com/cic/\(n)/")! }

    /// .lp-cic-grupo: "1ª Leitura", "Salmo", "Os Padres de hoje no Catecismo".
    private func subtitulo(_ t: String) -> some View {
        Text(t).font(Estilo.titulo(17)).foregroundStyle(Estilo.suave).accessibilityAddTraits(.isHeader)
    }

    /// "Is 61,1 · § 436  frase": o que cada § mostra fechado.
    private func linhaCatecismo(_ ref: String?, _ numero: Int, _ frase: String) -> some View {
        (Text([ref, "§ \(numero)"].compactMap { $0 }.joined(separator: " · ") + "  ")
            .font(Estilo.sans(12.5, .semibold)).foregroundColor(Estilo.vermelho)
         + Text(Self.curta(frase)).font(Estilo.leituraD(14.5)).foregroundColor(Estilo.texto))
            .lineSpacing(14.5 * 0.5).multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }

    /// Um § do Catecismo (render.mjs → cicItem): com o texto inteiro no arquivo, o toque abre o parágrafo
    /// ali mesmo; sem ele (arquivos antigos), o toque leva à página do § em /cic/.
    @ViewBuilder
    private func itemCatecismo(_ p: Comentario.Paragrafo, chave: String) -> some View {
        let pagina = Self.pagina(p.numero)
        let aberto = abertos.contains(chave)
        VStack(alignment: .leading, spacing: 10) {
            Button {
                guard p.texto != nil else { abrir(pagina); return }
                withAnimation(.easeOut(duration: 0.2)) {
                    if aberto { abertos.remove(chave) } else { abertos.insert(chave) }
                }
            } label: {
                linhaCatecismo(p.ref, p.numero, p.frase)
            }
            .buttonStyle(.plain)
            .accessibilityHint(p.texto == nil ? "Abre o parágrafo no Catecismo" : (aberto ? "Fecha o parágrafo" : "Mostra o parágrafo inteiro"))
            if aberto, let texto = p.texto {
                VStack(alignment: .leading, spacing: 8) {
                    if let local = p.local, !local.isEmpty {
                        Text(local).font(Estilo.leituraItalicoD(13)).foregroundStyle(Estilo.suave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(texto).font(Estilo.leituraD(14.5)).foregroundStyle(Estilo.texto)
                        .lineSpacing(14.5 * 0.5).fixedSize(horizontal: false, vertical: true)
                    Button { abrir(pagina) } label: {
                        Text("Abrir o § \(p.numero) no Catecismo →")
                            .font(Estilo.sans(11.2, .semibold)).kerning(1.1).foregroundStyle(Estilo.vermelho)
                            .textCase(.uppercase)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 14)
                .overlay(alignment: .leading) { Rectangle().fill(Estilo.vermelho.opacity(0.35)).frame(width: 1.5) }
                .transition(.opacity)
            }
        }
    }

    /// A frase do § cortada como no site (curta, 220 letras, termina em "[…]").
    static func curta(_ t: String, max: Int = 220) -> String {
        guard t.count > max else { return t }
        let corte = t.prefix(max)
        let ate = corte.lastIndex(of: " ").map { String(corte[..<$0]) } ?? String(corte)
        return ate.trimmingCharacters(in: CharacterSet(charactersIn: ",;:")) + " […]"
    }

    private func rotulo(_ t: String) -> some View {
        Text(t.uppercased()).font(Estilo.sans(10.5, .semibold)).kerning(1.5).foregroundStyle(Estilo.vermelho)
            .padding(.bottom, 8).accessibilityAddTraits(.isHeader)
    }

    private func linkRotulo(_ t: String) -> some View {
        Text(t.uppercased()).font(Estilo.sans(11.2, .semibold)).kerning(1.1).foregroundStyle(Estilo.vermelho)
            .padding(.bottom, 2)
            .overlay(alignment: .bottom) { Rectangle().fill(Estilo.vermelho.opacity(0.35)).frame(height: 1) }
    }

    /// O divisor de antes do comentário (liturgia-divisor.svg): fios finos e a cruz.
    private var ornamento: some View {
        HStack(spacing: 14) {
            Rectangle().fill(Estilo.vermelho.opacity(0.4)).frame(width: 70, height: 1)
            Text("✠").font(.system(size: 22, weight: .bold)).foregroundStyle(Estilo.vermelho)
            Rectangle().fill(Estilo.vermelho.opacity(0.4)).frame(width: 70, height: 1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

/// O comentário inteiro das perícopes do dia (o modal do site), com o latim recolhido.
struct ComentarioInteiroView: View {
    let comentario: ComentarioPronto
    @Environment(\.dismiss) private var fechar

    var body: some View {
        Folhinha(sobre: "Catena Aurea · os Padres sobre", titulo: comentario.evangelho, fechar: { fechar() }) {
            ForEach(comentario.inteiro) { f in
                VStack(alignment: .leading, spacing: 4) {
                    (Text(f.autor.uppercased()).font(Estilo.sans(11.8, .semibold)).kerning(0.7)
                     + Text(f.obra.map { ", \($0)" } ?? "").font(Estilo.leituraItalicoD(13)))
                        .foregroundStyle(Estilo.vermelho)
                    Text(f.texto).font(Estilo.leituraD(15)).foregroundStyle(Estilo.texto).lineSpacing(15 * 0.6)
                        .fixedSize(horizontal: false, vertical: true)
                    if let la = f.latim, !la.isEmpty { Latim(texto: la) }
                }
                .padding(.bottom, 20)
            }
            Text("Catena Aurea de São Tomás de Aquino (séc. XIII), traduzida do latim a partir do texto do Corpus Thomisticum. Tradução em revisão.")
                .font(Estilo.sans(12)).foregroundStyle(Estilo.suave).padding(.top, 8)
        }
    }
}

struct Latim: View {
    let texto: String
    @State private var aberto = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { withAnimation(.easeInOut(duration: 0.2)) { aberto.toggle() } } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).rotationEffect(.degrees(aberto ? 90 : 0))
                    Text("LATIM").font(Estilo.sans(10.5, .semibold)).kerning(1.1)
                }
                .foregroundStyle(Estilo.suave).padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            if aberto {
                Text(texto).font(Estilo.leituraItalicoD(13.5)).foregroundStyle(Estilo.suave)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: Sobre a celebração (Wikipédia, CC BY-SA 4.0)

/// A pintura abre a folha de ponta a ponta e some no papel; depois o nome, o texto com a capitular das
/// leituras, a frase do santo (quando há, com compartilhar) e o crédito.
struct SobreView: View {
    let slug: String
    let celebracao: String
    let data: Date
    var santo: SantosFrases.Frase? = nil
    var compartilhar: (() -> Void)? = nil
    @State private var dados: Sobre?
    @State private var falhou = false
    @State private var imagens: [String: UIImage] = [:]
    @State private var semImagem: Set<String> = []
    @Environment(\.dismiss) private var fechar
    @Environment(\.openURL) private var abrir
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let capa = dados?.artigos.first?.imagem.flatMap { semImagem.contains($0.src) ? nil : $0 }
                    if let capa { pintura(capa, largura: g.size.width, capa: true) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Datas.longa(data).uppercased()).font(Estilo.sans(11, .semibold)).kerning(1.2).foregroundStyle(Estilo.vermelho)
                        Text(celebracao).font(Estilo.titulo(38)).tracking(-0.6).foregroundStyle(Estilo.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 6).padding(.bottom, 22)
                        corpo(largura: g.size.width - 52)
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, capa == nil ? 34 : 4)
                    .padding(.trailing, capa == nil ? 30 : 0)
                    .padding(.bottom, 40)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Estilo.fundo.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { BotaoFechar { fechar() }.padding(.top, 16).padding(.trailing, 16) }
        .voltarPelaBorda(acompanha: false) { fechar() }
        .presentationDragIndicator(.visible)
        .task {
            dados = await Servidor.compartilhado.objeto(Sobre.self, "data/santos/\(slug).json")
            falhou = dados == nil
        }
    }

    @ViewBuilder private func corpo(largura: CGFloat) -> some View {
        if let dados {
            ForEach(Array(dados.artigos.enumerated()), id: \.element.id) { k, a in
                VStack(alignment: .leading, spacing: 14) {
                    if k > 0 {
                        if let i = a.imagem, !semImagem.contains(i.src) { pintura(i, largura: largura, capa: false).padding(.top, 12) }
                    }
                    if dados.artigos.count > 1 {
                        Text(a.titulo).font(Estilo.titulo(24)).foregroundStyle(Estilo.tinta).accessibilityAddTraits(.isHeader)
                    }
                    let ps = a.resumo.map(Sobre.semNomesEstrangeiros)
                    ForEach(Array(ps.enumerated()), id: \.offset) { i, p in
                        // a capitular ocupa 4 linhas: só em parágrafo que a contorne
                        if i == 0, k == 0, p.count > 220 {
                            ProsaCapitular(texto: p, tamanho: Estilo.corpo * Estilo.fator(letra))
                        } else {
                            Text(p).font(Estilo.leituraD(Estilo.corpo)).foregroundStyle(Estilo.texto).lineSpacing(Estilo.corpo * 0.42)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Button { if let u = URL(string: a.url) { abrir(u) } } label: {
                        HStack(spacing: 7) {
                            Text("Ler na Wikipédia").font(Estilo.sans(15, .semibold))
                            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(Estilo.tinta)
                    }
                    .modifier(BotaoVidro())
                    .accessibilityHint("Abre o artigo \(a.titulo) no navegador")
                    .padding(.top, 6)
                    if let i = a.imagem, !semImagem.contains(i.src), let c = creditoDaImagem(i) {
                        Text(c).font(Estilo.sans(12)).foregroundStyle(Estilo.suave).tint(Estilo.suave)
                    }
                }
                .padding(.bottom, 28)
                if k == 0 { frase }
            }
            Text(credito).font(Estilo.sans(12)).foregroundStyle(Estilo.suave).tint(Estilo.suave)
        } else if falhou {
            Text("Não foi possível carregar agora.").font(Estilo.leituraItalicoD(17)).foregroundStyle(Estilo.suave)
        } else {
            Text("Carregando…").font(Estilo.leituraItalicoD(17)).foregroundStyle(Estilo.suave)
        }
    }

    /// Uma frase do santo, com a fonte, e o atalho para o card dele.
    @ViewBuilder private var frase: some View {
        if let santo {
            VStack(spacing: 12) {
                Text("“\(santo.frase)”").font(Estilo.titulo(23)).foregroundStyle(Estilo.tinta).lineSpacing(4)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let f = santo.fonte {
                    Text(f.capitalizedFirst).font(Estilo.sans(12)).foregroundStyle(Estilo.suave).multilineTextAlignment(.center)
                }
                if let compartilhar {
                    Button { compartilhar() } label: {
                        Label("Compartilhar a frase", systemImage: "square.and.arrow.up").font(Estilo.sans(15, .semibold))
                            .foregroundStyle(Estilo.vermelho)
                    }
                    .modifier(BotaoVidro())
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20).padding(.vertical, 26)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Estilo.pelicula(0.05)))
            .padding(.bottom, 28)
        }
    }

    /// O lugar da pintura já nasce do tamanho certo, para o texto não pular quando ela chega.
    private func pintura(_ i: Sobre.Artigo.Imagem, largura: CGFloat, capa: Bool) -> some View {
        let razao = (i.altura ?? 1) / max(i.largura ?? 1, 1)
        let altura = largura * min(max(razao, 0.7), capa ? 1.15 : 1.3)
        return Color.clear.frame(width: largura, height: altura)
            .background(Estilo.pelicula(0.07))
            .overlay(alignment: .top) {
                if let img = imagens[i.src] {
                    // pintura em pé perde um pouco embaixo, nunca em cima, onde está o rosto
                    Image(uiImage: img).resizable().scaledToFill().frame(width: largura, height: altura, alignment: .top)
                        .transition(.opacity)
                }
            }
            .clipped()
            .overlay(alignment: .bottom) {
                if capa {
                    LinearGradient(colors: [Estilo.fundo.opacity(0), Estilo.fundo], startPoint: .top, endPoint: .bottom).frame(height: 110)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: capa ? 0 : 14, style: .continuous))
            .accessibilityHidden(true)
            .task(id: i.src) {
                guard imagens[i.src] == nil else { return }
                var img = await Servidor.compartilhado.imagem(i.grande)
                if img == nil { img = await Servidor.compartilhado.imagem(i.src) }
                withAnimation(.easeOut(duration: 0.25)) {
                    if let img { imagens[i.src] = img } else { semImagem.insert(i.src) }
                }
            }
    }

    /// O crédito da foto: autor (com o arquivo no Wikimedia Commons) e licença, ou o aviso de pintura feita com IA.
    private func creditoDaImagem(_ i: Sobre.Artigo.Imagem) -> AttributedString? {
        if let n = i.nota { return AttributedString(n) }
        guard let autor = i.autor, let licenca = i.licenca else { return nil }
        var a = AttributedString(autor); a.link = i.fonte.flatMap(URL.init(string:)); a.underlineStyle = .single
        var l = AttributedString(licenca); l.link = i.licencaUrl.flatMap(URL.init(string:)); l.underlineStyle = .single
        return AttributedString("Imagem: ") + a + AttributedString(", ") + l + AttributedString(".")
    }

    /// O crédito que a licença pede, com os dois links. "Adaptado" porque o texto vem resumido e corrigido.
    private var credito: AttributedString {
        var a = AttributedString("Texto adaptado da ")
        var w = AttributedString("Wikipédia"); w.link = URL(string: "https://pt.wikipedia.org/"); w.underlineStyle = .single
        var c = AttributedString("CC BY-SA 4.0"); c.link = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/deed.pt_BR"); c.underlineStyle = .single
        a += w; a += AttributedString(", a enciclopédia livre, sob a licença "); a += c; a += AttributedString(".")
        return a
    }
}

/// O X das folhas: 44 pt, de vidro, parado no canto enquanto o texto rola.
struct BotaoFechar: View {
    var acao: () -> Void
    var body: some View {
        Button(action: acao) {
            let x = Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Estilo.tinta)
                .frame(width: 44, height: 44).contentShape(Circle())
            if #available(iOS 26, *) { x.glassEffect(.regular.interactive(), in: Circle()) }
            else { x.background(Circle().fill(.regularMaterial)) }
        }
        .buttonStyle(Afunda())
        .accessibilityLabel("Fechar")
    }
}

/// A folha clara dos modais do site (.lp-modal): rótulo pequeno, título em Times itálico e o corpo.
struct Folhinha<Corpo: View>: View {
    let sobre: String
    let titulo: String
    var fechar: () -> Void
    @ViewBuilder let corpo: () -> Corpo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sobre.uppercased()).font(Estilo.sans(10.5, .semibold)).kerning(1.3).foregroundStyle(Estilo.vermelho)
                        Text(titulo).font(Estilo.titulo(30)).foregroundStyle(Estilo.tinta).tracking(-0.4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 56)   // o lugar do X
                }
                .padding(.bottom, 20)
                corpo()
            }
            .padding(.horizontal, 26).padding(.top, 28).padding(.bottom, 40)
        }
        .background(Estilo.fundo.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { BotaoFechar(acao: fechar).padding(.top, 16).padding(.trailing, 16) }
        .voltarPelaBorda(acompanha: false, fechar)
        .presentationDragIndicator(.visible)
    }
}
