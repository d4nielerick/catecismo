import SwiftUI
import UIKit

/// Onde a pessoa parou: o dia aberto e a altura da rolagem, guardados quando o app sai da tela.
/// Só vale no mesmo dia do calendário; no dia seguinte o app abre em "hoje", no alto da página.
struct Posicao: Codable {
    let hoje: String       // o dia em que foi guardada
    let dia: String        // o dia litúrgico que estava aberto
    let y: CGFloat
    let altura: CGFloat    // altura do conteúdo, para acertar se o tamanho da letra mudou

    private static let chave = "posicao"

    static func deHoje() -> Posicao? {
        guard let d = UserDefaults.standard.data(forKey: chave),
              let p = try? JSONDecoder().decode(Posicao.self, from: d), p.hoje == Datas.chave(Date()) else { return nil }
        return p
    }

    func guardar() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: Self.chave) }
    }
}

/// O UIScrollView por trás da página: no iOS 17 o SwiftUI não lê nem põe a rolagem em pontos.
final class Rolagem {
    weak var vista: UIScrollView?

    var y: CGFloat { vista.map { max(0, $0.contentOffset.y + $0.adjustedContentInset.top) } ?? 0 }
    var altura: CGFloat { vista?.contentSize.height ?? 0 }

    /// Espera o texto ser montado (até 1 s) e volta à altura guardada, sem animação. Se a pessoa já
    /// começou a rolar, não mexe.
    @MainActor func voltar(a p: Posicao) async {
        guard p.y > 0, p.altura > 0 else { return }
        var antes: CGFloat = -1
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(50))
            guard let v = vista else { continue }
            if v.isTracking || v.isDecelerating { return }
            let h = v.contentSize.height
            if h == antes, h > p.altura * 0.5 { break }
            antes = h
        }
        guard let v = vista, v.contentSize.height > 0 else { return }
        let topo = v.adjustedContentInset.top
        let fim = max(0, v.contentSize.height + v.adjustedContentInset.bottom + topo - v.bounds.height)
        v.setContentOffset(CGPoint(x: 0, y: min(p.y * v.contentSize.height / p.altura, fim) - topo), animated: false)
    }
}

/// Posto no fundo do conteúdo da ScrollView, acha o UIScrollView e o entrega à `Rolagem`.
struct AchaRolagem: UIViewRepresentable {
    let rolagem: Rolagem
    func makeUIView(context: Context) -> Vista { let v = Vista(); v.rolagem = rolagem; v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ v: Vista, context: Context) {}

    final class Vista: UIView {
        var rolagem: Rolagem?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            var s = superview
            while let v = s, !(v is UIScrollView) { s = v.superview }
            if let v = s as? UIScrollView { rolagem?.vista = v }
        }
    }
}
