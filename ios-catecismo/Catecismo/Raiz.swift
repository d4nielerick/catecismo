import SwiftUI

enum Aba: Hashable { case buscar, ler, guardados }

/// As três abas do app. O app abre em Buscar, como o site.
struct Raiz: View {
    @State private var aba: Aba = .buscar

    var body: some View {
        TabView(selection: $aba) {
            BuscarView()
                .tabItem { Label("Buscar", systemImage: "magnifyingglass") }
                .tag(Aba.buscar)
            LerView()
                .tabItem { Label("Ler", systemImage: "book") }
                .tag(Aba.ler)
            GuardadosView()
                .tabItem { Label("Guardados", systemImage: "bookmark") }
                .tag(Aba.guardados)
        }
        .tint(Estilo.vermelho)
    }
}

/// A página de uma aba: título em Times itálico sobre o papel, como no site.
struct Pagina<Conteudo: View>: View {
    let titulo: String
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(titulo)
                    .font(Estilo.titulo(38))
                    .foregroundStyle(Estilo.tinta)
                    .accessibilityAddTraits(.isHeader)
                conteudo
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Estilo.lado)
            .padding(.top, 28)
            .padding(.bottom, 40)
        }
        .background(Estilo.fundo.ignoresSafeArea())
    }
}

/// Aviso de aba ainda sem conteúdo (etapa 1 do plano).
struct EmBreve: View {
    let texto: String
    var body: some View {
        Text(texto)
            .font(Estilo.leituraItalicoD(Estilo.corpo))
            .foregroundStyle(Estilo.suave)
            .lineSpacing(4)
    }
}

struct BuscarView: View {
    var body: some View {
        Pagina(titulo: "Buscar") {
            EmBreve(texto: "A busca no Catecismo e o índice de temas entram aqui.")
        }
    }
}

struct LerView: View {
    @Environment(Acervo.self) private var acervo

    var body: some View {
        Pagina(titulo: "Catecismo da Igreja Católica") {
            if let erro = acervo.erro {
                EmBreve(texto: erro)
            } else if acervo.pronto {
                // Prova de que o texto está dentro do app; dá lugar ao sumário na etapa 2.
                Text("\(acervo.paragrafos.count) parágrafos · \(acervo.temas.count) temas · \(acervo.notas.count) parágrafos com notas")
                    .font(Estilo.sans(13))
                    .foregroundStyle(Estilo.suave)
                if let primeiro = acervo.paragrafos.first {
                    Text("§ \(primeiro.numero)")
                        .font(Estilo.sans(12, .semibold))
                        .foregroundStyle(Estilo.vermelho)
                    Text(primeiro.texto)
                        .font(Estilo.leituraD(Estilo.corpo))
                        .foregroundStyle(Estilo.texto)
                        .lineSpacing(5)
                }
            } else {
                ProgressView()
            }
        }
    }
}

struct GuardadosView: View {
    var body: some View {
        Pagina(titulo: "Guardados") {
            EmBreve(texto: "Os parágrafos que você guardar aparecem aqui.")
        }
    }
}
