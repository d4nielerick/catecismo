import SwiftUI

@main
struct CatecismoApp: App {
    @State private var acervo = Acervo()
    @State private var marcados = Marcados()

    init() { Self.vestirBarras() }

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environment(acervo)
                .environment(marcados)
                .task { await acervo.carregar() }
        }
    }

    /// A barra de abas no papel do app, com o vermelho na aba escolhida.
    private static func vestirBarras() {
        let abas = UITabBarAppearance()
        abas.configureWithDefaultBackground()
        abas.backgroundColor = Estilo.uiFundo.withAlphaComponent(0.92)
        for item in [abas.stackedLayoutAppearance, abas.inlineLayoutAppearance, abas.compactInlineLayoutAppearance] {
            item.normal.iconColor = Estilo.uiIcone
            item.normal.titleTextAttributes = [.foregroundColor: Estilo.uiIcone]
            item.selected.iconColor = Estilo.uiVermelho
            item.selected.titleTextAttributes = [.foregroundColor: Estilo.uiVermelho]
        }
        // No vidro do iOS 26 em diante a aparência acima não pinta os ícones parados: esta cor, sim.
        UITabBar.appearance().unselectedItemTintColor = Estilo.uiIcone
        UITabBarItem.appearance().setTitleTextAttributes([.foregroundColor: Estilo.uiIcone], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.foregroundColor: Estilo.uiVermelho], for: .selected)
        UITabBar.appearance().standardAppearance = abas
        UITabBar.appearance().scrollEdgeAppearance = abas
    }
}
