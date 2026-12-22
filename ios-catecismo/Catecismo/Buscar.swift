import SwiftUI

/// Para onde a aba Buscar navega.
enum DestinoBusca: Hashable {
    /// Abre a leitura no parágrafo de número dado.
    case leitura(Int)
    /// O índice de temas, já filtrado pelo texto dado (vazio = todos).
    case temas(filtro: String)
    case tema(Int)
    case subtema(tema: Int, subtema: Int)
}

/// A aba Buscar: a busca no Catecismo e o índice de temas.
struct BuscarView: View {
    @Environment(Acervo.self) private var acervo
    @State private var caminho: [DestinoBusca] = []
    @State private var consulta = ""
    @State private var motor: MotorBusca?
    @State private var indice: IndiceTemas?
    @State private var achado: Achado?
    @FocusState private var digitando: Bool

    /// A consulta tem letras bastantes para buscar (2, como no site).
    private var buscavel: Bool { Normal.consulta(consulta) != nil }

    var body: some View {
        NavigationStack(path: $caminho) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    Text("Buscar")
                        .font(Estilo.titulo(38))
                        .foregroundStyle(Estilo.tinta)
                        .accessibilityAddTraits(.isHeader)
                    CampoBusca(texto: $consulta, digitando: $digitando)
                    conteudo
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Estilo.lado)
                .padding(.top, 28)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(Estilo.fundo.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: DestinoBusca.self) { destino in
                switch destino {
                case .leitura(let n): LeituraView(numero: n)
                case .temas(let filtro):
                    if let indice { TemasView(indice: indice, filtro: filtro) }
                case .tema(let id):
                    if let indice, let tema = indice.tema(id) { TemaView(tema: tema, indice: indice) }
                case .subtema(let id, let sub):
                    if let tema = indice?.tema(id), let subtema = tema.subtemas.first(where: { $0.id == sub }) {
                        SubtemaView(tema: tema, subtema: subtema)
                    }
                }
            }
        }
        .tint(Estilo.vermelho)
        // Ao abrir um resultado o teclado desce, e não volta sozinho na volta.
        .onChange(of: caminho) { digitando = false }
        // O texto é normalizado uma vez, fora da tela principal, quando o Catecismo acaba de abrir.
        .task(id: acervo.pronto) {
            guard acervo.pronto, motor == nil else { return }
            async let temas = IndiceTemas.montar(acervo.temas)
            motor = await MotorBusca.montar(acervo.paragrafos)
            indice = await temas
        }
        // Cada letra digitada cancela a busca anterior; a busca roda fora da tela principal.
        .task(id: Pedido(consulta: consulta, pronto: motor != nil)) {
            guard let motor, buscavel else { achado = nil; return }
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let novo = await motor.achar(consulta), !Task.isCancelled else { return }
            achado = novo
        }
    }

    private struct Pedido: Equatable {
        let consulta: String
        let pronto: Bool
    }

    @ViewBuilder private var conteudo: some View {
        if let erro = acervo.erro {
            EmBreve(texto: erro)
        } else if motor == nil || indice == nil {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 24)
        } else if !buscavel {
            if let indice { entradaDosTemas(indice) }
        } else {
            if let indice { TemasDaBusca(temas: indice.casam(consulta), consulta: consulta) }
            if let achado { ResultadosBusca(achado: achado) }
        }
    }

    /// Com o campo vazio, a porta para o índice de temas.
    private func entradaDosTemas(_ indice: IndiceTemas) -> some View {
        NavigationLink(value: DestinoBusca.temas(filtro: "")) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("ÍNDICE DE TEMAS")
                        .font(Estilo.sans(11, .semibold)).kerning(0.8)
                        .foregroundStyle(Estilo.vermelho)
                    Text("O que o Catecismo diz sobre…")
                        .font(Estilo.leituraD(Estilo.corpo))
                        .foregroundStyle(Estilo.tinta)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: "\(indice.temas.count) temas, de A a Z")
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

/// Os temas cujo nome casa com o que se digitou: vêm antes dos parágrafos.
struct TemasDaBusca: View {
    let temas: [TemaDoIndice]
    let consulta: String
    /// Quantos aparecem antes do "ver todos".
    private let aVista = 4

    var body: some View {
        if !temas.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("TEMAS")
                    .font(Estilo.sans(12, .semibold)).kerning(0.9)
                    .foregroundStyle(Estilo.vermelho)
                    .padding(.bottom, 12)
                    .accessibilityAddTraits(.isHeader)
                ForEach(temas.prefix(aVista)) { LinhaTema(tema: $0) }
                if temas.count > aVista {
                    LinhaIndice(titulo: "Ver os \(temas.count) temas", detalhe: "",
                                destino: .temas(filtro: consulta.trimmingCharacters(in: .whitespacesAndNewlines)))
                }
            }
        }
    }
}

/// O campo de busca, no papel do app.
struct CampoBusca: View {
    @Binding var texto: String
    var rotulo = "Buscar no Catecismo"
    var digitando: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Estilo.suave)
            TextField(rotulo, text: $texto)
                .font(Estilo.leituraD(Estilo.corpo))
                .foregroundStyle(Estilo.tinta)
                .focused(digitando)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit { digitando.wrappedValue = false }
            if !texto.isEmpty {
                Button { texto = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Estilo.suave)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Limpar a busca")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, texto.isEmpty ? 14 : 4)
        .frame(minHeight: 48)
        .background(Estilo.cartao, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Estilo.linha))
    }
}

/// O total e os resultados, agrupados pela estrutura do livro.
struct ResultadosBusca: View {
    let achado: Achado

    var body: some View {
        if achado.total == 0 {
            EmBreve(texto: "Nenhum parágrafo com “\(achado.consulta.trimmingCharacters(in: .whitespacesAndNewlines))”.")
        } else {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: achado.total == 1 ? "1 parágrafo" : "\(achado.total) parágrafos")
                    .font(Estilo.sans(13, .semibold))
                    .foregroundStyle(Estilo.tinta)
                if achado.total > achado.mostrados {
                    Text(verbatim: "Mostrando os \(achado.mostrados) mais relevantes, na ordem do livro.")
                        .font(Estilo.sans(13))
                        .foregroundStyle(Estilo.suave)
                }
            }
            .accessibilityElement(children: .combine)
            ForEach(achado.blocos) { bloco in
                VStack(alignment: .leading, spacing: 0) {
                    if bloco.abreParte {
                        Text(bloco.parte.uppercased(with: Locale(identifier: "pt_BR")))
                            .font(Estilo.sans(12, .semibold)).kerning(0.9)
                            .foregroundStyle(Estilo.vermelho)
                            .padding(.top, 8)
                            .padding(.bottom, bloco.titulo.isEmpty ? 8 : 12)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if !bloco.titulo.isEmpty {
                        Text(Titulos.legivel(bloco.titulo))
                            .font(Estilo.sans(13))
                            .foregroundStyle(Estilo.suave)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(bloco.linhas) { LinhaDeResultado(linha: $0) }
                }
            }
        }
    }
}

/// Um resultado: o número do parágrafo e o trecho com o termo marcado.
struct LinhaDeResultado: View {
    let linha: LinhaResultado

    private var trecho: AttributedString {
        var tudo = AttributedString()
        for pedaco in linha.trecho {
            var parte = AttributedString(pedaco.texto)
            if pedaco.marcado {
                parte.foregroundColor = Estilo.tinta
                parte.backgroundColor = Estilo.marca
            }
            tudo += parte
        }
        return tudo
    }

    var body: some View {
        NavigationLink(value: DestinoBusca.leitura(linha.numero)) {
            VStack(spacing: 0) {
                Rectangle().fill(Estilo.linha).frame(height: 1)
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: "§ \(linha.numero)")
                        .font(Estilo.sans(13, .semibold))
                        .foregroundStyle(Estilo.vermelho)
                    Text(trecho)
                        .font(Estilo.leituraD(16))
                        .foregroundStyle(Estilo.texto)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

extension Estilo {
    /// Fundo do termo buscado dentro do trecho.
    static let marca = Color.dupla(0xcb2e2e, 0xe8665c, alpha: 0.16, alphaEscuro: 0.3)
}
