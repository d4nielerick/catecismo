import SwiftUI

/// Para onde a aba Ler navega.
enum Destino: Hashable {
    case secao(SecaoSumario)
    /// Abre a leitura no parágrafo de número dado.
    case leitura(Int)
}

/// Guarda no aparelho o último parágrafo lido (0 = ainda não leu nada).
enum Retomada {
    static let chave = "ler.paragrafo"
}

/// A aba Ler: o sumário do Catecismo, com o atalho para continuar de onde parou.
struct LerView: View {
    @Environment(Acervo.self) private var acervo
    @AppStorage(Retomada.chave) private var ultimo = 0
    @State private var caminho: [Destino] = []
    @State private var sobre = false

    var body: some View {
        NavigationStack(path: $caminho) {
            Pagina(titulo: "Catecismo da Igreja Católica") {
                if let erro = acervo.erro {
                    EmBreve(texto: erro)
                } else if !acervo.pronto {
                    ProgressView()
                } else {
                    if let g = acervo.grupo(do: ultimo) { continuar(g) }
                    ForEach(acervo.partes) { parte in
                        VStack(alignment: .leading, spacing: 0) {
                            // O Prólogo é um trecho só: a linha já diz o nome, o cabeçalho repetiria.
                            if !parte.eUmTrechoSo {
                                CabecalhoSumario(titulo: parte.titulo, numeros: "§§ \(parte.primeiro)–\(parte.ultimo)")
                            }
                            ForEach(parte.entradas) { entrada in
                                switch entrada {
                                case .folha(let f):
                                    LinhaSumario(titulo: f.titulo, numeros: f.grupo.numeros, destino: .leitura(f.grupo.primeiro))
                                case .secao(let s):
                                    LinhaSumario(titulo: s.titulo, numeros: s.numeros, destino: .secao(s))
                                }
                            }
                        }
                        .padding(.top, 12)
                    }
                    Button { sobre = true } label: {
                        Text("Sobre o app")
                            .font(Estilo.sans(14, .semibold))
                            .foregroundStyle(Estilo.suave)
                            .underline()
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
            }
            .sheet(isPresented: $sobre) { SobreView() }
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

    private func continuar(_ g: Grupo) -> some View {
        NavigationLink(value: Destino.leitura(ultimo)) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("CONTINUAR DE ONDE PAREI")
                        .font(Estilo.sans(11, .semibold)).kerning(0.8)
                        .foregroundStyle(Estilo.vermelho)
                    Text(Titulos.legivel(acervo.titulo(de: g)))
                        .font(Estilo.leituraD(Estilo.corpo))
                        .foregroundStyle(Estilo.tinta)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: "§ \(ultimo)")
                        .font(Estilo.sans(13))
                        .foregroundStyle(Estilo.suave)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Estilo.vermelho)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Estilo.cartao, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Estilo.linha))
        }
        .buttonStyle(.plain)
    }
}

/// Os capítulos e artigos de uma seção.
struct SecaoView: View {
    let secao: SecaoSumario

    var body: some View {
        Pagina(titulo: Titulos.legivel(secao.titulo), tamanho: 30) {
            ForEach(secao.capitulos) { cap in
                VStack(alignment: .leading, spacing: 0) {
                    if !cap.titulo.isEmpty {
                        CabecalhoSumario(titulo: cap.titulo,
                                         numeros: "§§ \(cap.folhas[0].grupo.primeiro)–\(cap.folhas.last!.grupo.ultimo)")
                    }
                    ForEach(cap.folhas) { f in
                        LinhaSumario(titulo: f.titulo, numeros: f.grupo.numeros, destino: .leitura(f.grupo.primeiro))
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Estilo.fundo, for: .navigationBar)
    }
}

/// Título de um bloco do sumário (parte ou capítulo), em versalete vermelho.
struct CabecalhoSumario: View {
    let titulo: String
    let numeros: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo.uppercased(with: Locale(identifier: "pt_BR")))
                .font(Estilo.sans(12, .semibold)).kerning(0.9)
                .foregroundStyle(Estilo.vermelho)
            Text(numeros)
                .font(Estilo.sans(12))
                .foregroundStyle(Estilo.suave)
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Uma linha do sumário: título, os parágrafos que cobre e a seta.
struct LinhaSumario: View {
    let titulo: String
    let numeros: String
    let destino: Destino

    var body: some View {
        NavigationLink(value: destino) {
            VStack(spacing: 0) {
                Rectangle().fill(Estilo.linha).frame(height: 1)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Titulos.legivel(titulo))
                            .font(Estilo.leituraD(Estilo.corpo))
                            .foregroundStyle(Estilo.tinta)
                            .multilineTextAlignment(.leading)
                        Text(numeros)
                            .font(Estilo.sans(13))
                            .foregroundStyle(Estilo.suave)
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
