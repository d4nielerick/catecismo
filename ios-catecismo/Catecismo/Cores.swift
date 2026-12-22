import SwiftUI
import UIKit

// Copiado de ios/LiturgiaDiaria/Cores.swift (sem as cores litúrgicas), para os dois apps terem a mesma cara.
// Quando o Liturgia estiver parado, o que é comum pode virar uma pasta só.

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
    /// Uma cor no papel claro e outra no papel noturno (modo escuro do iPhone), trocadas sozinhas.
    static func dupla(_ claro: UInt32, _ escuro: UInt32, alpha: Double = 1, alphaEscuro: Double? = nil) -> Color {
        Color(uiColor: .dupla(claro, escuro, alpha: alpha, alphaEscuro: alphaEscuro))
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
    static func dupla(_ claro: UInt32, _ escuro: UInt32, alpha: Double = 1, alphaEscuro: Double? = nil) -> UIColor {
        UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor(hex: escuro, alpha: alphaEscuro ?? alpha) : UIColor(hex: claro, alpha: alpha)
        }
    }
}

enum Estilo {
    // Papel claro (o do site) e papel noturno: fundo quase preto e quente, tinta creme, vermelho mais claro.
    static let fundo = Color.dupla(0xfcfaf7, 0x17140f)
    static let uiFundo = UIColor.dupla(0xfcfaf7, 0x17140f)
    static let tinta = Color.dupla(0x000000, 0xf2ebdf)
    static let texto = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.67, alphaEscuro: 0.8)
    static let suave = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.6, alphaEscuro: 0.6)
    static let linha = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.08, alphaEscuro: 0.12)
    /// Fundo de cartão sobre o papel (o "continuar de onde parei").
    static let cartao = Color.dupla(0xffffff, 0x231e18)
    static let vermelho = Color(uiColor: uiVermelho)
    static let uiVermelho = UIColor.dupla(0xcb2e2e, 0xe8665c)
    /// Ícones cinza (abas inativas).
    static let uiIcone = UIColor.dupla(0x8c867e, 0xa29a8f)

    /// Margem lateral do texto.
    static let lado: CGFloat = 24

    // Fontes: título em Times itálico, leitura em Inria Serif (as mesmas do site e do Liturgia).
    static func titulo(_ t: CGFloat) -> Font { .custom("TimesNewRomanPS-ItalicMT", fixedSize: t) }
    static func leitura(_ t: CGFloat) -> Font { .custom("InriaSerif-Regular", fixedSize: t) }
    static func leituraItalico(_ t: CGFloat) -> Font { .custom("InriaSerif-Italic", fixedSize: t) }
    /// Rótulos: nunca abaixo de 11 pt, o mínimo de leitura da Apple, e crescem com a letra do iPhone
    /// (Dynamic Type), como o texto corrido. (No Liturgia o rótulo ainda tem tamanho fixo.)
    static func sans(_ t: CGFloat, _ peso: Font.Weight = .regular) -> Font {
        let base = UIFont.systemFont(ofSize: max(t, minimo), weight: uiPeso(peso))
        return Font(UIFontMetrics(forTextStyle: .footnote).scaledFont(for: base))
    }
    private static func uiPeso(_ p: Font.Weight) -> UIFont.Weight {
        switch p {
        case .bold: .bold
        case .semibold: .semibold
        case .medium: .medium
        default: .regular
        }
    }

    // Texto corrido: acompanha o tamanho de letra escolhido no iPhone (Dynamic Type).
    static func leituraD(_ t: CGFloat) -> Font { .custom("InriaSerif-Regular", size: t, relativeTo: .body) }
    static func leituraItalicoD(_ t: CGFloat) -> Font { .custom("InriaSerif-Italic", size: t, relativeTo: .body) }

    static let minimo: CGFloat = 11
    static let corpo: CGFloat = 17
}
