import SwiftUI
import UIKit

/// A barra de abas da própria Apple (UITabBar), usada solta no pé da página: no iOS 26 ela já vem com o
/// vidro, a lente que acompanha o dedo e a animação do sistema. Só ícones, como o dono prefere; o nome
/// de cada leitura continua para o VoiceOver e para quem segura o dedo com letra grande.
@available(iOS 26, *)
struct BarraNativa: UIViewRepresentable {
    let blocos: [Bloco]
    let ativa: Int
    var tocarAba: (Int) -> Void

    func makeCoordinator() -> Coordenador { Coordenador() }

    /// A folga que a Apple deixa entre a borda da UITabBar e o vidro: a moldura cresce isso para os lados.
    static let folgaLateral: CGFloat = 21

    /// Solta no pé da página, a barra desenha o vidro mais alto que a própria moldura. Aqui ele volta ao
    /// centro (para alinhar com o botão do menu) e o toque vale em todo o vidro.
    final class Barrinha: UITabBar {
        private var vidro: CGRect {
            subviews.filter { !$0.isHidden && $0.frame.height > 40 && $0.frame.width > 80 }
                .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }?.frame ?? bounds
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            let y = (bounds.midY - vidro.midY).rounded()
            if transform.ty != y { transform = CGAffineTransform(translationX: 0, y: y) }
        }
        override func point(inside p: CGPoint, with e: UIEvent?) -> Bool { vidro.contains(p) }
    }

    func makeUIView(context: Context) -> UITabBar {
        let b = Barrinha()
        b.delegate = context.coordinator
        b.tintColor = UIColor(Estilo.vermelho)
        b.accessibilityLabel = "Leituras do dia"
        b.setContentHuggingPriority(.required, for: .vertical)
        return b
    }

    func updateUIView(_ b: UITabBar, context: Context) {
        let c = context.coordinator
        c.tocar = tocarAba
        let chaves = blocos.map(\.id).map { "\($0)" }
        if c.chaves != chaves {   // só quando muda o dia: trocar os itens à toa interromperia a animação
            c.chaves = chaves
            b.items = blocos.enumerated().map { i, bloco in
                let item = UITabBarItem(title: nil, image: Self.icone(bloco.leitura, cheio: false), tag: i)
                item.selectedImage = Self.icone(bloco.leitura, cheio: true)
                item.accessibilityLabel = bloco.leitura.rotulo
                return item
            }
        }
        if let itens = b.items, itens.indices.contains(ativa), b.selectedItem !== itens[ativa] {
            b.selectedItem = itens[ativa]
        }
    }

    /// O desenho da leitura como imagem que a barra pinta com a cor dela.
    @MainActor private static func icone(_ l: Leitura, cheio: Bool) -> UIImage? {
        let r = ImageRenderer(content: IconeLeitura(leitura: l, cheio: cheio).foregroundStyle(.black).frame(width: 27, height: 27))
        r.scale = 3
        return r.uiImage?.withRenderingMode(.alwaysTemplate)
    }

    final class Coordenador: NSObject, UITabBarDelegate {
        var chaves: [String] = []
        var tocar: (Int) -> Void = { _ in }
        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) { tocar(item.tag) }
    }
}
