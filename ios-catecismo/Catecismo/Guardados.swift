import SwiftUI

/// A aba Guardados: os parágrafos que a pessoa marcou, do mais recente ao mais antigo.
struct GuardadosView: View {
    @Environment(Acervo.self) private var acervo
    @Environment(Marcados.self) private var marcados
    @State private var caminho: [Destino] = []

    var body: some View {
        NavigationStack(path: $caminho) {
            Pagina(titulo: "Guardados") {
                if let erro = acervo.erro {
                    EmBreve(texto: erro)
                } else if !acervo.pronto {
                    ProgressView()
                } else if marcados.lista.isEmpty {
                    EmBreve(texto: "Os parágrafos que você guardar aparecem aqui. "
                            + "Na leitura, toque no número do parágrafo e escolha Guardar.")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(marcados.lista) { m in
                            if let p = paragrafo(m.numero) { LinhaGuardado(paragrafo: p) }
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destino.self) { destino in
                switch destino {
                case .secao(let s): SecaoView(secao: s)
                case .leitura(let n): LeituraView(numero: n)
                }
            }
        }
        .tint(Estilo.vermelho)
    }

    private func paragrafo(_ numero: Int) -> Paragrafo? {
        guard let g = acervo.grupo(do: numero) else { return nil }
        return acervo.paragrafos[g.faixa].first { $0.numero == numero }
    }
}

/// Um parágrafo guardado: o número, de onde é e o começo do texto. O toque abre a leitura nele.
private struct LinhaGuardado: View {
    @Environment(Acervo.self) private var acervo
    @Environment(Marcados.self) private var marcados
    let paragrafo: Paragrafo

    private var notas: [String: String] { acervo.notas[String(paragrafo.numero)] ?? [:] }

    private var origem: String {
        acervo.grupo(do: paragrafo.numero).map { Titulos.legivel(acervo.titulo(de: $0)) } ?? ""
    }

    /// O começo do texto numa linha só, sem as chamadas de nota.
    private var comeco: String {
        String(Compartilhar.semMarcadores(paragrafo.texto, notas: notas)
            .replacingOccurrences(of: "\n", with: " ")
            .prefix(240))
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Estilo.linha).frame(height: 1)
            HStack(alignment: .top, spacing: 4) {
                NavigationLink(value: Destino.leitura(paragrafo.numero)) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: "§ \(paragrafo.numero)")
                            .font(Estilo.sans(13, .bold))
                            .foregroundStyle(Estilo.vermelho)
                        if !origem.isEmpty {
                            Text(origem)
                                .font(Estilo.sans(13))
                                .foregroundStyle(Estilo.suave)
                                .multilineTextAlignment(.leading)
                        }
                        Text(comeco)
                            .font(Estilo.leituraD(Estilo.corpo))
                            .foregroundStyle(Estilo.tinta)
                            .lineSpacing(4)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Parágrafo \(paragrafo.numero). \(origem). \(comeco)")
                acoes
            }
        }
    }

    private var acoes: some View {
        Menu {
            ShareLink(item: Compartilhar.texto(paragrafo, notas: notas)) {
                Label("Compartilhar", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                withAnimation { marcados.tirar(paragrafo.numero) }
            } label: {
                Label("Tirar dos guardados", systemImage: "bookmark.slash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Estilo.suave)
                .frame(width: 44, height: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Opções do parágrafo \(paragrafo.numero)")
    }
}
