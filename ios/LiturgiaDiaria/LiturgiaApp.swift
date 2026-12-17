import SwiftUI

@main
struct LiturgiaApp: App {
    var body: some Scene {
        WindowGroup { HojeView().modifier(MovimentoReduzido()) }
    }
}

/// "Reduzir movimento" (Ajustes > Acessibilidade): as molas com quique viram uma transição curta e lisa,
/// como a Apple pede (menos quique, menos deslocamento). Sem o ajuste, nada muda.
struct MovimentoReduzido: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduzido
    func body(content: Content) -> some View {
        content.transaction { t in
            if reduzido, t.animation != nil { t.animation = .easeInOut(duration: 0.2) }
        }
    }
}
