import SwiftUI

/// A barra de baixo do site no celular (.lp-tabs, liturgiadiaria.js → construirNav): três peças de
/// vidro — ( ‹ )  ( leituras do dia )  ( › ) — e, à direita, o botão do menu (MenuVidro). As abas
/// são só ícones; a "luz" (.lp-tabs-luz) desliza com mola até a aba ativa. No iOS 26 é a barra da Apple (BarraNativa).
enum Barra {
    static let margem: CGFloat = 30     // dentro das faixas floridas
    static let vao: CGFloat = 10        // entre a cápsula das leituras e o botão do menu
    static let abaivo: CGFloat = 4      // acima da safe area
    static let alturaMax: CGFloat = 64  // como a tab bar do iOS 26

    /// Folga interna da cápsula das abas (a "luz" fica a essa distância da borda).
    static func folga(_ lado: CGFloat) -> CGFloat { (lado * 0.09).rounded() }

    /// Largura de cada aba na altura `lado`.
    static func larguraAba(largura: CGFloat, abas n: Int, lado: CGFloat) -> CGFloat {
        guard n > 0 else { return 0 }
        let livre = largura - 2 * margem - vao - lado - 2 * folga(lado)
        return min((lado * 0.95).rounded(), (livre / CGFloat(n)).rounded(.down))
    }

    /// --lp-barra: a altura das peças (e o diâmetro do botão do menu). 64pt; só encolhe quando
    /// há tantas abas (Vigília Pascal) que cada uma ficaria estreita demais para o dedo.
    static func lado(largura: CGFloat, abas n: Int) -> CGFloat {
        var l = alturaMax
        while l > 48 && n > 0 && larguraAba(largura: largura, abas: n, lado: l) < 46 { l -= 2 }
        return l
    }

    /// Altura total ocupada acima da safe area (para o respiro no fim do texto).
    static func altura(_ lado: CGFloat) -> CGFloat { lado + abaivo }

    /// A barra da Apple leva até cinco abas; na Vigília Pascal (dezoito) fica a nossa, que as aperta.
    static let maxNativa = 5
}

/// As peças da barra que ficam à esquerda do botão do menu.
struct BarraLeituras: View {
    let blocos: [Bloco]               // só os que têm aba
    let ativa: Int
    let lado: CGFloat
    let larguraAba: CGFloat
    let ns: Namespace.ID
    let anterior: Bool                // existe dia anterior com leituras?
    let proximo: Bool
    var tocarAba: (Int) -> Void
    var mudarDia: (Int) -> Void
    @Namespace private var luzNS

    var body: some View {
        Group {
            // as setas de dia ficam só no menu (pedido do dono)
            if !blocos.isEmpty {
                if #available(iOS 26, *), blocos.count <= Barra.maxNativa {
                    BarraNativa(blocos: blocos, ativa: ativa, tocarAba: tocarAba)
                        .frame(width: CGFloat(blocos.count) * larguraAba + 2 * Barra.folga(lado) + 2 * BarraNativa.folgaLateral, height: lado)
                        // no papel noturno, um véu atrás do vidro da Apple: sem ele a capitular vermelha,
                        // ao passar por trás, manchava a aba ativa
                        .background(Capsule().fill(Estilo.papelVidro(0, escuro: 0.85)).padding(.horizontal, BarraNativa.folgaLateral))
                        .padding(.horizontal, -BarraNativa.folgaLateral)
                } else { abas }
            }
        }
    }

    private var abas: some View {
        let icone = min(28, (lado * 0.43).rounded(), larguraAba * 0.62)
        let f = Barra.folga(lado)
        return HStack(spacing: 0) {
            ForEach(Array(blocos.enumerated()), id: \.element.id) { i, b in
                Button { tocarAba(i) } label: {
                    IconeLeitura(leitura: b.leitura, cheio: i == ativa)
                        .frame(width: icone, height: icone)
                        .foregroundStyle(i == ativa ? Estilo.vermelho : Estilo.iconeBarra)
                        .frame(width: larguraAba, height: lado - 2 * f)
                        .background {
                            if i == ativa {   // .lp-tabs-luz
                                Capsule().fill(Estilo.pelicula(0.07))
                                    .overlay(Capsule().stroke(Estilo.pelicula(0.04), lineWidth: 0.5))
                                    .matchedGeometryEffect(id: "luz", in: luzNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(b.leitura.rotulo)
                .accessibilityAddTraits(i == ativa ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, f)
        .frame(height: lado)
        .modifier(Vidro(forma: Capsule(), ns: ns, painel: false, id: "abas"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Leituras do dia")
    }
}

/// .lp-tabs-dia: bolinha de vidro com a seta; afunda com mola e a seta dá um passo ao toque.
struct BotaoDia: View {
    let sentido: Int
    let lado: CGFloat
    let ns: Namespace.ID
    let ativo: Bool
    var acao: () -> Void
    @State private var passo = false

    var body: some View {
        Button {
            acao()
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { passo = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { passo = false }
            }
        } label: {
            IconeSeta(sentido: sentido)
                .stroke(style: StrokeStyle(lineWidth: 2.4 * lado * 0.41 / 24, lineCap: .round, lineJoin: .round))
                .foregroundStyle(!ativo ? Estilo.apagado : passo ? Estilo.vermelho : Estilo.tinta)
                .frame(width: lado * 0.41, height: lado * 0.41)
                .offset(x: passo ? CGFloat(sentido) * 4 : 0)
                .frame(width: lado, height: lado)
                .contentShape(Circle())
        }
        .buttonStyle(Afunda())
        .disabled(!ativo)
        .modifier(Vidro(forma: Circle(), ns: ns, painel: false, id: sentido < 0 ? "ant" : "prox"))
    }
}

/// O "afundar" das peças da barra ao toque (scale 0.92 do CSS).
struct Afunda: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

// MARK: Seta (icones-leituras.mjs, viewBox 24×24); os ícones das leituras estão em IconesLeitura.swift

/// SETA_ANT / SETA_PROX: "M14.5 5.5 8 12l6.5 6.5" (e o espelho).
struct IconeSeta: Shape {
    let sentido: Int
    func path(in r: CGRect) -> Path {
        let s = r.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (sentido < 0 ? x : 24 - x) * s, y: y * s) }
        var c = Path()
        c.move(to: p(14.5, 5.5)); c.addLine(to: p(8, 12)); c.addLine(to: p(14.5, 18.5))
        return c
    }
}
