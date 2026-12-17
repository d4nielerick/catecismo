import SwiftUI

/// O gesto de voltar do iPhone: arrastar da borda esquerda para dentro.
/// Nas telas cheias a tela acompanha o dedo e descobre a página de baixo; nas folhas (que já descem
/// com o dedo) só fecha ao soltar.
struct VoltarPelaBorda: ViewModifier {
    var acompanha = true
    var voltar: () -> Void
    @State private var x: CGFloat = 0
    @State private var largura: CGFloat = 400
    @State private var saindo = false

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .leading) {   // a sombra da borda, só enquanto a tela anda
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 18).offset(x: -18).ignoresSafeArea()
                    .opacity(x > 0 ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
            }
            .overlay(alignment: .leading) {
                Color.clear.frame(width: 22).contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(arrasto)
                    .accessibilityHidden(true)
            }
            .offset(x: x)
            .background { Color.black.opacity(x > 0 ? 0.4 * (1 - x / largura) : 0).ignoresSafeArea() }
            .background(GeometryReader { g in
                Color.clear.onAppear { largura = g.size.width }
                    .onChange(of: g.size.width) { _, w in largura = w }
            })
            .accessibilityAction(.escape) { voltar() }
    }

    private var arrasto: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { v in
                guard acompanha, !saindo else { return }
                x = max(0, v.translation.width)
            }
            .onEnded { v in
                guard !saindo else { return }
                let vai = v.translation.width > abs(v.translation.height)
                    && (v.translation.width > largura * 0.35 || v.predictedEndTranslation.width > largura * 0.6)
                guard vai else { withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { x = 0 }; return }
                guard acompanha else { voltar(); return }
                saindo = true
                withAnimation(.easeOut(duration: 0.2)) { x = largura + 20 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    // já saiu pela direita: a tela fecha sem descer
                    var t = Transaction(); t.disablesAnimations = true
                    UIView.setAnimationsEnabled(false)   // o fullScreenCover ignora a transação e ainda animaria ~1 s
                    withTransaction(t) { voltar() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { UIView.setAnimationsEnabled(true) }
                }
            }
    }
}

extension View {
    func voltarPelaBorda(acompanha: Bool = true, _ voltar: @escaping () -> Void) -> some View {
        modifier(VoltarPelaBorda(acompanha: acompanha, voltar: voltar))
    }
}
