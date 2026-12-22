import SwiftUI

/// Uma nota de rodapé aberta na folha de baixo.
struct NotaAberta: Identifiable {
    let paragrafo: Int
    let marcador: String
    let texto: String
    var id: String { "\(paragrafo)/\(marcador)" }
}

/// A leitura de um trecho do Catecismo (um artigo, um capítulo ou uma abertura), parágrafo a parágrafo.
/// Abre no parágrafo pedido e lembra em qual a pessoa parou.
struct LeituraView: View {
    @Environment(Acervo.self) private var acervo
    @AppStorage(Retomada.chave) private var ultimo = 0
    @State private var grupoId: Int?
    /// O parágrafo no alto da tela.
    @State private var visivel: Int?
    /// O parágrafo para onde rolar ao abrir (ou ao trocar de trecho).
    @State private var alvo: Int?
    @State private var nota: NotaAberta?
    let numero: Int

    private var grupo: Grupo? {
        if let grupoId, acervo.grupos.indices.contains(grupoId) { return acervo.grupos[grupoId] }
        return acervo.grupo(do: numero)
    }

    var body: some View {
        Group {
            if let g = grupo { trecho(g) } else { Estilo.fundo }
        }
        .background(Estilo.fundo.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Estilo.fundo, for: .navigationBar)
        .sheet(item: $nota) { NotaView(nota: $0) }
        .environment(\.openURL, OpenURLAction { url in
            abrirNota(url)
            return .handled
        })
    }

    private func trecho(_ g: Grupo) -> some View {
        ScrollViewReader { rolo in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    cabecalho(g)
                    ForEach(acervo.paragrafos[g.faixa]) { p in
                        ParagrafoView(paragrafo: p, notas: acervo.notas[String(p.numero)] ?? [:])
                            .id(p.numero)
                    }
                    rodape(g)
                }
                .scrollTargetLayout()
                .padding(.horizontal, Estilo.lado)
                .padding(.top, 12)
                .padding(.bottom, 48)
            }
            .scrollPosition(id: $visivel, anchor: .top)
            .onChange(of: visivel) { _, n in if let n { ultimo = n } }
            .onAppear {
                if grupoId == nil {
                    grupoId = g.id
                    alvo = numero
                }
                irAoAlvo(g, rolo)
            }
            .onChange(of: grupoId) { irAoAlvo(g, rolo) }
        }
        .id(g.id)
        .navigationTitle(g.numeros)
    }

    /// Rola até o parágrafo pedido. No primeiro do trecho não rola: o título fica à vista.
    private func irAoAlvo(_ g: Grupo, _ rolo: ScrollViewProxy) {
        guard let n = alvo else { return }
        alvo = nil
        ultimo = n
        if n != g.primeiro { rolo.scrollTo(n, anchor: .top) }
    }

    private func cabecalho(_ g: Grupo) -> some View {
        // Do mais largo ao mais estreito; o último título que existir é o do trecho.
        let niveis = [g.parte, g.secao, g.capitulo, g.artigo].filter { !$0.isEmpty }
        return VStack(alignment: .leading, spacing: 10) {
            if niveis.count > 1 {
                Text(niveis.dropLast().map { Titulos.legivel($0) }.joined(separator: " · "))
                    .font(Estilo.sans(12))
                    .foregroundStyle(Estilo.suave)
                    .lineSpacing(3)
            }
            Text(Titulos.legivel(niveis.last ?? ""))
                .font(Estilo.titulo(30))
                .foregroundStyle(Estilo.tinta)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.bottom, 4)
    }

    private func rodape(_ g: Grupo) -> some View {
        VStack(spacing: 0) {
            if g.id + 1 < acervo.grupos.count { passo("A seguir", acervo.grupos[g.id + 1]) }
            if g.id > 0 { passo("Antes", acervo.grupos[g.id - 1]) }
        }
        .padding(.top, 12)
    }

    private func passo(_ rotulo: String, _ g: Grupo) -> some View {
        Button {
            alvo = g.primeiro
            visivel = nil
            grupoId = g.id
        } label: {
            VStack(spacing: 0) {
                Rectangle().fill(Estilo.linha).frame(height: 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text(rotulo.uppercased())
                        .font(Estilo.sans(11, .semibold)).kerning(0.8)
                        .foregroundStyle(Estilo.vermelho)
                    Text(Titulos.legivel(acervo.titulo(de: g)))
                        .font(Estilo.leituraD(Estilo.corpo))
                        .foregroundStyle(Estilo.tinta)
                        .multilineTextAlignment(.leading)
                    Text(g.numeros)
                        .font(Estilo.sans(13))
                        .foregroundStyle(Estilo.suave)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }

    private func abrirNota(_ url: URL) {
        guard url.scheme == ParagrafoView.esquema, let p = Int(url.host ?? "") else { return }
        let marcador = url.lastPathComponent
        guard let texto = acervo.nota(marcador, paragrafo: p) else { return }
        nota = NotaAberta(paragrafo: p, marcador: marcador, texto: texto)
    }
}

/// Um parágrafo: o número em vermelho e o texto, com os números das notas tocáveis.
struct ParagrafoView: View {
    static let esquema = "catecismo-nota"
    private static let marcador = Compartilhar.marcador

    @Environment(Marcados.self) private var marcados
    let paragrafo: Paragrafo
    let notas: [String: String]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            numero
            ForEach(Array(blocos.enumerated()), id: \.offset) { _, bloco in
                Text(bloco)
                    .font(Estilo.leituraD(Estilo.corpo))
                    .foregroundStyle(Estilo.texto)
                    .lineSpacing(6)
                    .tint(Estilo.vermelho)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// O número abre o menu de guardar e compartilhar; o marcador cheio ao lado diz que o parágrafo está guardado.
    private var numero: some View {
        let guardado = marcados.tem(paragrafo.numero)
        return Menu {
            Button {
                marcados.alternar(paragrafo.numero)
            } label: {
                Label(guardado ? "Tirar dos guardados" : "Guardar", systemImage: guardado ? "bookmark.slash" : "bookmark")
            }
            ShareLink(item: Compartilhar.texto(paragrafo, notas: notas)) {
                Label("Compartilhar", systemImage: "square.and.arrow.up")
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: String(paragrafo.numero))
                    .font(Estilo.sans(13, .bold))
                    .foregroundStyle(Estilo.vermelho)
                Image(systemName: guardado ? "bookmark.fill" : "ellipsis")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(guardado ? Estilo.vermelho : Estilo.suave)
            }
            .padding(.vertical, 6)
            .padding(.trailing, 16)
            .contentShape(Rectangle())
        }
        .sensoryFeedback(.selection, trigger: guardado)
        .accessibilityLabel(guardado ? "Parágrafo \(paragrafo.numero), guardado" : "Parágrafo \(paragrafo.numero)")
        .accessibilityHint("Guardar ou compartilhar")
    }

    /// Cada linha do texto vira um bloco; "(578)" vira o número da nota no alto, quando a nota existe.
    private var blocos: [AttributedString] {
        paragrafo.texto.split(separator: "\n", omittingEmptySubsequences: true).map { linha in
            let s = String(linha)
            var saida = AttributedString()
            var cursor = s.startIndex
            for m in Self.marcador.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
                guard let tudo = Range(m.range, in: s), let num = Range(m.range(at: 1), in: s),
                      notas[String(s[num])] != nil else { continue }
                saida += AttributedString(s[cursor..<tudo.lowerBound])
                // O "word joiner" prende o número à palavra de antes, para ele nunca abrir uma linha sozinho;
                // o espaço fino depois aumenta um pouco a área de toque.
                var chamada = AttributedString("\u{2060}\(s[num])\u{200A}")
                chamada.font = .system(size: 11, weight: .semibold)
                chamada.baselineOffset = 6
                chamada.link = URL(string: "\(Self.esquema)://\(paragrafo.numero)/\(s[num])")
                saida += chamada
                cursor = tudo.upperBound
            }
            saida += AttributedString(s[cursor...])
            return saida
        }
    }
}

/// A nota de rodapé, numa folha baixa sobre a leitura.
struct NotaView: View {
    let nota: NotaAberta

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: "NOTA \(nota.marcador) · § \(nota.paragrafo)")
                    .font(Estilo.sans(11, .semibold)).kerning(0.8)
                    .foregroundStyle(Estilo.vermelho)
                Text(nota.texto)
                    .font(Estilo.leituraD(Estilo.corpo))
                    .foregroundStyle(Estilo.tinta)
                    .lineSpacing(5)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Estilo.lado)
            .padding(.top, 28)
            .padding(.bottom, 20)
        }
        .background(Estilo.fundo.ignoresSafeArea())
        .presentationDetents([.height(200), .medium])
        .presentationDragIndicator(.visible)
    }
}
