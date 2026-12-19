import SwiftUI
import UIKit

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

/// Os tokens de liturgiadiaria.css (:root), para o app ter a cara do site.
enum Estilo {
    // Papel claro (o do site) e papel noturno: fundo quase preto e quente, tinta creme, vermelho mais claro
    // para ter contraste no escuro. A troca segue o modo escuro do iPhone.
    static let fundo = Color.dupla(0xfcfaf7, 0x17140f)
    static let tinta = Color.dupla(0x000000, 0xf2ebdf)
    static let texto = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.67, alphaEscuro: 0.8)
    static let suave = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.6, alphaEscuro: 0.6)
    static let linha = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.08, alphaEscuro: 0.12)
    static let vermelho = Color(uiColor: uiVermelho)
    static let uiVermelho = UIColor.dupla(0xcb2e2e, 0xe8665c)
    static let uiTinta = UIColor.dupla(0x000000, 0xf2ebdf)
    static let uiTexto = UIColor.dupla(0x000000, 0xf2ebdf, alpha: 0.67, alphaEscuro: 0.8)
    /// O marrom-tinta das películas do site (rgba(40,30,15,α)); no escuro, creme na mesma transparência.
    static func pelicula(_ a: Double) -> Color { .dupla(0x281e0f, 0xf2ebdf, alpha: a) }
    /// Ícones cinza (fone, compartilhar, abas inativas).
    static let icone = Color.dupla(0x8c867e, 0xa29a8f)
    static let iconeBarra = Color.dupla(0x7d776f, 0xa29a8f)
    /// Pontos e setas desligados.
    static let apagado = Color.dupla(0xd3cdc3, 0x4d463e)
    /// A faixa floral das laterais no papel noturno: o marrom do fundo (0x17140f), mais claro.
    static let faixaNoturna = Color(uiColor: UIColor(hex: 0x40362b, alpha: 1))
    /// O papel dos vidros (menu, barra): claro no dia, marrom-escuro à noite.
    static func papelVidro(_ a: Double, escuro: Double? = nil) -> Color { .dupla(0xfdfcfa, 0x231e18, alpha: a, alphaEscuro: escuro) }
    /// "Você está no dia de hoje": aviso, não botão. No escuro pede mais tinta que o `suave`.
    static let avisoMenu = Color.dupla(0x000000, 0xf2ebdf, alpha: 0.45, alphaEscuro: 0.68)

    /// Margens do celular: a moldura ocupa 26pt de cada lado, o texto começa a 50pt.
    static let lado: CGFloat = 50

    // Fontes: título em Times itálico (--font-titulo), leitura em Inria Serif (--font-leitura).
    static func titulo(_ t: CGFloat) -> Font { .custom("TimesNewRomanPS-ItalicMT", fixedSize: t) }
    static func leitura(_ t: CGFloat) -> Font { .custom("InriaSerif-Regular", fixedSize: t) }
    static func leituraItalico(_ t: CGFloat) -> Font { .custom("InriaSerif-Italic", fixedSize: t) }
    /// Rótulos em versalete: nunca abaixo de 11 pt, o mínimo de leitura da Apple.
    static func sans(_ t: CGFloat, _ peso: Font.Weight = .regular) -> Font { .system(size: max(t, Estilo.minimo), weight: peso) }

    // Texto corrido das seções: acompanha o tamanho de letra escolhido no iPhone (Dynamic Type).
    static func leituraD(_ t: CGFloat) -> Font { .custom("InriaSerif-Regular", size: t, relativeTo: .body) }
    static func leituraItalicoD(_ t: CGFloat) -> Font { .custom("InriaSerif-Italic", size: t, relativeTo: .body) }

    /// Menor letra que a Apple considera legível no iPhone.
    static let minimo: CGFloat = 11
    /// Corpo das leituras no tamanho padrão do iPhone (o "body" da Apple tem 17 pt).
    static let corpo: CGFloat = 17

    /// Quanto o tamanho de letra do iPhone aumenta (ou diminui) o corpo de texto: 1 no padrão, ~3,1 no maior
    /// tamanho de acessibilidade. Mesma curva que a Apple aplica ao estilo "body".
    static func fator(_ d: DynamicTypeSize) -> CGFloat {
        let c: UIContentSizeCategory
        switch d {
        case .xSmall: c = .extraSmall
        case .small: c = .small
        case .medium: c = .medium
        case .large: c = .large
        case .xLarge: c = .extraLarge
        case .xxLarge: c = .extraExtraLarge
        case .xxxLarge: c = .extraExtraExtraLarge
        case .accessibility1: c = .accessibilityMedium
        case .accessibility2: c = .accessibilityLarge
        case .accessibility3: c = .accessibilityExtraLarge
        case .accessibility4: c = .accessibilityExtraExtraLarge
        case .accessibility5: c = .accessibilityExtraExtraExtraLarge
        @unknown default: c = .large
        }
        let t = UITraitCollection(preferredContentSizeCategory: c)
        return UIFontMetrics(forTextStyle: .body).scaledValue(for: corpo, compatibleWith: t) / corpo
    }

    static func uiLeitura(_ t: CGFloat) -> UIFont { UIFont(name: "InriaSerif-Regular", size: t) ?? .systemFont(ofSize: t) }
    static func uiCapitular(_ t: CGFloat) -> UIFont { UIFont(name: "TimesNewRomanPSMT", size: t) ?? .systemFont(ofSize: t) }
}

/// Cores litúrgicas, as mesmas de render.mjs e do CSS da fita.
enum CorLiturgica {
    /// COR_TITULO: tom pastel para "Liturgia Diária"; no papel noturno, o mesmo tom mais claro, para ler.
    static func titulo(_ cor: String) -> Color {
        switch cor {
        case "roxo": return .dupla(0x9585b3, 0xb9aad8)
        case "verde": return .dupla(0x7ba287, 0x9cc4a8)
        case "vermelho": return .dupla(0xcc8b82, 0xe3a79e)
        case "rosa": return .dupla(0xd7a3b5, 0xe8bccb)
        case "preto": return .dupla(0x8a837c, 0xaba49a)
        default: return .dupla(0xc9b27a, 0xdcc892)
        }
    }
    /// COR_CALENDARIO (corDia): a cor que tinge o fundo da tela de ouvir; sem cor, o marrom do site.
    static func calendario(_ cor: String) -> Color {
        switch cor {
        case "roxo": return Color(hex: 0x5b2d86)
        case "verde": return Color(hex: 0x1f6e3d)
        case "vermelho": return Color(hex: 0xb8282a)
        case "rosa": return Color(hex: 0xc7688b)
        case "preto": return Color(hex: 0x262422)
        case "branco": return Color(hex: 0xb8972e)
        default: return Color(hex: 0x3a2a1a)
        }
    }
    /// .lp-fita[data-cor]: (fundo, costura, borda)
    static func fita(_ cor: String) -> (Color, Color, Color) {
        let costura = Color.white.opacity(0.35)
        switch cor {
        case "roxo": return (Color(hex: 0x5b2d86), costura, .clear)
        case "verde": return (Color(hex: 0x1f6e3d), costura, .clear)
        case "vermelho": return (Color(hex: 0xb8282a), costura, .clear)
        case "rosa": return (Color(hex: 0xd67d9e), costura, .clear)
        case "preto": return (Color(hex: 0x262422), costura, .clear)
        default: return (Color(hex: 0xf5eedc), Color(hex: 0xb8972e), Color(hex: 0xb8972e, alpha: 0.6))
        }
    }
}
