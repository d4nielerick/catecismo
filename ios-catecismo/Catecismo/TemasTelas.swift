import SwiftUI

/// Página longa das telas da busca: como `Pagina`, mas monta as linhas só quando aparecem.
struct PaginaLonga<Conteudo: View>: View {
    let titulo: String
    var tamanho: CGFloat = 30
    /// Falso monta tudo de uma vez: é o que deixa o atalho por letra cair no lugar exato.
    var sobDemanda = true
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        ScrollView {
            Group {
                if sobDemanda {
                    LazyVStack(alignment: .leading, spacing: 20) { cabeca; conteudo }
                } else {
                    VStack(alignment: .leading, spacing: 20) { cabeca; conteudo }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Estilo.lado)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Estilo.fundo.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Estilo.fundo, for: .navigationBar)
    }

    private var cabeca: some View {
        Text(titulo)
            .font(Estilo.titulo(tamanho))
            .foregroundStyle(Estilo.tinta)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Uma linha do índice: nome, um detalhe embaixo e a seta.
struct LinhaIndice: View {
    let titulo: String
    let detalhe: String
    let destino: DestinoBusca

    var body: some View {
        NavigationLink(value: destino) {
            VStack(spacing: 0) {
                Rectangle().fill(Estilo.linha).frame(height: 1)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(titulo)
                            .font(Estilo.leituraD(Estilo.corpo))
                            .foregroundStyle(Estilo.tinta)
                            .multilineTextAlignment(.leading)
                        if !detalhe.isEmpty {
                            Text(verbatim: detalhe)
                                .font(Estilo.sans(13))
                                .foregroundStyle(Estilo.suave)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Estilo.suave)
                }
                .padding(.vertical, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

/// Um tema numa lista: o nome e quantos parágrafos reúne.
struct LinhaTema: View {
    let tema: TemaDoIndice

    var body: some View {
        LinhaIndice(titulo: tema.nome, detalhe: Contagem.paragrafos(tema.paragrafos), destino: .tema(tema.id))
    }
}

enum Contagem {
    static func paragrafos(_ n: Int) -> String {
        switch n {
        case 0: ""
        case 1: "1 parágrafo"
        default: "\(n) parágrafos"
        }
    }
}

/// O índice de temas: todos, de A a Z, com atalho por letra e filtro pelo nome.
struct TemasView: View {
    let indice: IndiceTemas
    @State var filtro = ""
    @FocusState private var digitando: Bool

    private var filtrando: Bool { !filtro.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollViewReader { rolo in
            PaginaLonga(titulo: "Índice de temas", sobDemanda: false) {
                CampoBusca(texto: $filtro, rotulo: "Filtrar os temas", digitando: $digitando)
                if filtrando {
                    let lista = indice.casam(filtro, minimo: 1)
                    if lista.isEmpty {
                        EmBreve(texto: "Nenhum tema com “\(filtro.trimmingCharacters(in: .whitespaces))”.")
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: lista.count == 1 ? "1 tema" : "\(lista.count) temas")
                                .font(Estilo.sans(13, .semibold))
                                .foregroundStyle(Estilo.tinta)
                                .padding(.bottom, 12)
                            ForEach(lista) { LinhaTema(tema: $0) }
                        }
                    }
                } else {
                    letras(rolo)
                    ForEach(indice.letras, id: \.letra) { grupo in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(grupo.letra)
                                .font(Estilo.titulo(26))
                                .foregroundStyle(Estilo.vermelho)
                                .padding(.bottom, 8)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(grupo.temas) { LinhaTema(tema: $0) }
                        }
                        .id(grupo.letra)
                    }
                }
            }
        }
    }

    /// O atalho: tocar numa letra leva ao começo dela.
    private func letras(_ rolo: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(indice.letras, id: \.letra) { grupo in
                    Button {
                        withAnimation { rolo.scrollTo(grupo.letra, anchor: .top) }
                    } label: {
                        Text(grupo.letra)
                            .font(Estilo.sans(15, .semibold))
                            .foregroundStyle(Estilo.vermelho)
                            .frame(minWidth: 36, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Letra \(grupo.letra)")
                }
            }
            .padding(.horizontal, Estilo.lado)
        }
        .padding(.horizontal, -Estilo.lado)
    }
}

/// Um tema: os "ver também" e as entradas (subtemas), cada uma com os seus parágrafos.
struct TemaView: View {
    let tema: TemaDoIndice
    let indice: IndiceTemas

    var body: some View {
        PaginaLonga(titulo: tema.nome) {
            if !tema.subtemas.isEmpty {
                Text(verbatim: resumo)
                    .font(Estilo.sans(13))
                    .foregroundStyle(Estilo.suave)
            }
            if !tema.verTambem.isEmpty { verTambem }
            if tema.subtemas.isEmpty {
                EmBreve(texto: "O índice não aponta parágrafos para este tema.")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(tema.subtemas) { s in
                        if s.paragrafos.count == 1 {
                            // Um parágrafo só: abre direto a leitura.
                            LinhaIndice(titulo: s.nome, detalhe: "§ \(s.paragrafos[0])", destino: .leitura(s.paragrafos[0]))
                        } else {
                            LinhaIndice(titulo: s.nome, detalhe: Contagem.paragrafos(s.paragrafos.count),
                                        destino: .subtema(tema: tema.id, subtema: s.id))
                        }
                    }
                }
            }
        }
    }

    private var resumo: String {
        let entradas = tema.subtemas.count == 1 ? "1 entrada" : "\(tema.subtemas.count) entradas"
        return "\(Contagem.paragrafos(tema.paragrafos)) em \(entradas) do índice analítico"
    }

    private var verTambem: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("VER TAMBÉM")
                .font(Estilo.sans(11, .semibold)).kerning(0.8)
                .foregroundStyle(Estilo.suave)
                .accessibilityAddTraits(.isHeader)
            ForEach(tema.verTambem, id: \.self) { r in
                if let id = r.tema, let destino = indice.tema(id) {
                    NavigationLink(value: DestinoBusca.tema(id)) {
                        HStack(spacing: 6) {
                            Text(destino.nome)
                                .font(Estilo.leituraD(Estilo.corpo))
                            Image(systemName: "arrow.right")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(Estilo.vermelho)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(r.texto)
                        .font(Estilo.leituraD(Estilo.corpo))
                        .foregroundStyle(Estilo.texto)
                        .padding(.vertical, 8)
                }
            }
        }
    }
}

/// Os parágrafos de uma entrada do índice.
struct SubtemaView: View {
    @Environment(Acervo.self) private var acervo
    let tema: TemaDoIndice
    let subtema: SubtemaDoIndice

    var body: some View {
        PaginaLonga(titulo: subtema.nome, tamanho: 26) {
            Text(verbatim: "\(tema.nome) · \(Contagem.paragrafos(subtema.paragrafos.count))")
                .font(Estilo.sans(13))
                .foregroundStyle(Estilo.suave)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(subtema.paragrafos, id: \.self) { n in
                    LinhaDeResultado(linha: LinhaResultado(numero: n, trecho: comeco(n)))
                }
            }
        }
    }

    /// O começo do parágrafo, para reconhecê-lo na lista.
    private func comeco(_ n: Int) -> [Pedaco] {
        guard let p = acervo.paragrafo(n) else { return [] }
        return Trecho.montar(p.texto, [])
    }
}
