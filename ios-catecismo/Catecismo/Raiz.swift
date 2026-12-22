import SwiftUI
import UIKit

enum Aba: Hashable { case buscar, ler, guardados }

/// As três abas do app. O app abre em Buscar, como o site.
struct Raiz: View {
    @State private var aba: Aba = .buscar

    var body: some View {
        TabView(selection: $aba) {
            BuscarView()
                .tabItem { rotulo("Buscar", "magnifyingglass", .buscar) }
                .tag(Aba.buscar)
            LerView()
                .tabItem { rotulo("Ler", "book", .ler) }
                .tag(Aba.ler)
            GuardadosView()
                .tabItem { rotulo("Guardados", "bookmark", .guardados) }
                .tag(Aba.guardados)
        }
        .tint(Estilo.vermelho)
    }

    /// A aba escolhida segue o vermelho do app. As paradas vão em cinza: no vidro do iOS 26 em diante a barra
    /// ignora a cor pedida na aparência e pinta de preto, então o ícone parado já vai pintado.
    private func rotulo(_ nome: String, _ simbolo: String, _ qual: Aba) -> some View {
        Label {
            Text(nome)
        } icon: {
            if aba == qual {
                Image(systemName: simbolo)
            } else {
                Image(uiImage: Self.parado(simbolo))
            }
        }
    }

    private static func parado(_ simbolo: String) -> UIImage {
        let desenho = UIImage(systemName: simbolo + ".fill") ?? UIImage(systemName: simbolo) ?? UIImage()
        return desenho.withTintColor(Estilo.uiIcone, renderingMode: .alwaysOriginal)
    }
}

/// A página de uma aba: título em Times itálico sobre o papel, como no site.
struct Pagina<Conteudo: View>: View {
    let titulo: String
    var tamanho: CGFloat = 38
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(titulo)
                    .font(Estilo.titulo(tamanho))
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
