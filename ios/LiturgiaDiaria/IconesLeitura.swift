import SwiftUI

/// Os ícones das abas das leituras, numa família só: traço 1,8 num quadro de 24×24, pontas redondas.
/// Parada, a aba leva o contorno; a atual, o desenho cheio (como nas barras da Apple).
///   leitura   — pergaminho com o número romano em traços simples
///   salmo     — harpa (a de Davi)
///   evangelho — livro com a cruz
struct IconeLeitura: View {
    let leitura: Leitura
    var cheio = false

    var body: some View {
        GeometryReader { g in
            let s = g.size.width / 24
            let d = desenho
            if cheio {
                ZStack {
                    TracoSVG(d.silhueta).fill()
                    if d.engorda { risco(d.silhueta, DesenhoLeitura.traco, s) }
                    // os detalhes são recortados: por eles se vê o vidro da barra
                    ForEach(d.recortes, id: \.d) { risco($0.d, $0.largura, s).blendMode(.destinationOut) }
                }
                .compositingGroup()
            } else {
                ZStack { ForEach(d.contorno, id: \.d) { risco($0.d, $0.largura, s) } }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func risco(_ d: String, _ largura: CGFloat, _ s: CGFloat) -> some View {
        TracoSVG(d).stroke(style: StrokeStyle(lineWidth: largura * s, lineCap: .round, lineJoin: .round))
    }

    private var desenho: DesenhoLeitura {
        switch leitura.tipo {
        case "salmo": .harpa
        case "evangelho": .livro
        default: .pergaminho(numero)
        }
    }

    /// "1ª Leitura" → 1, "2ª Leitura" → 2, vigília "3ª Leitura"…; "Epístola" → 2.
    private var numero: Int {
        if leitura.rotulo.contains("Epístola") { return 2 }
        return Int(leitura.rotulo.prefix(while: \.isNumber)) ?? 1
    }
}

struct DesenhoLeitura {
    struct Risco { let d: String; var largura: CGFloat = DesenhoLeitura.traco }
    static let traco: CGFloat = 1.8

    let contorno: [Risco]
    let silhueta: String
    /// A silhueta é a linha do contorno (e ganha a espessura do traço) ou já é a borda de fora?
    var engorda = true
    let recortes: [Risco]

    static let harpa: DesenhoLeitura = {
        let quadro = "M4.9 20.6V4.7C4.9 3 7 2.5 8 3.8C10.2 6.6 12.8 4.9 15.2 4.2C18 3.4 20.2 5 19.8 7.6C19 12.6 12.4 18.6 4.9 20.6Z"
        return DesenhoLeitura(
            contorno: [Risco(d: quadro), Risco(d: "M8.9 5V18.6M12.6 5.4V16.2M16.3 4.2V12.4", largura: 1.15)],
            silhueta: quadro,
            recortes: [Risco(d: "M8.6 7.6V16.6M12.4 7.9V14.4M16.2 7V10.9", largura: 1.45)])
    }()

    static let livro: DesenhoLeitura = {
        let capa = "M5 18.6V5.6A2.6 2.6 0 0 1 7.6 3H17.6A1.4 1.4 0 0 1 19 4.4V19.6A1.4 1.4 0 0 1 17.6 21H7.4A2.4 2.4 0 0 1 5 18.6Z"
        return DesenhoLeitura(
            contorno: [Risco(d: capa), Risco(d: "M12 6.2V13.8M9.2 8.8H14.8"),
                       Risco(d: "M5.2 18.4A2.3 2.3 0 0 1 7.4 16.9H19", largura: 1.3)],
            silhueta: capa,
            recortes: [Risco(d: "M12 5.4V13.6M8.9 8.3H15.1", largura: 1.9), Risco(d: "M7.8 17.6H21", largura: 1.35)])
    }()

    static func pergaminho(_ n: Int) -> DesenhoLeitura {
        let numero = romano(n).map { [$0] } ?? []
        return DesenhoLeitura(
            contorno: [Risco(d: "M6.8 16.2V5.4A2.4 2.4 0 0 1 9.2 3H16.8A2.4 2.4 0 0 1 19.2 5.4V18.6A2.4 2.4 0 0 1 16.8 21H5.8"),
                       Risco(d: "M14.4 18.6V17.6A1.4 1.4 0 0 0 13 16.2H4.6A1.4 1.4 0 0 0 3.2 17.6V18.4A2.6 2.6 0 0 0 5.8 21"),
                       Risco(d: "M14.4 18.6A2.4 2.4 0 0 0 16.8 21")] + numero,
            silhueta: "M5.9 16V5.4A3.3 3.3 0 0 1 9.2 2.1H16.8A3.3 3.3 0 0 1 20.1 5.4V18.6A3.3 3.3 0 0 1 16.8 21.9H5.8A3.5 3.5 0 0 1 2.3 18.4V17.6A2.3 2.3 0 0 1 4.6 15.3H5.9Z",
            engorda: false,
            recortes: [Risco(d: "M6 16.1H13.4A1.6 1.6 0 0 1 15 17.7V18.6A2 2 0 0 0 16.2 20.2", largura: 1.35)] + numero)
    }

    /// O número em traços retos; os compridos (só na Vigília Pascal) são mais finos para caber.
    private static func romano(_ n: Int) -> Risco? {
        switch n {
        case 1: Risco(d: "M13 6.8V12.6", largura: 1.75)
        case 2: Risco(d: "M11.3 6.8V12.6M14.7 6.8V12.6", largura: 1.75)
        case 3: Risco(d: "M10.3 6.8V12.6M13 6.8V12.6M15.7 6.8V12.6", largura: 1.4)
        case 4: Risco(d: "M10 6.8V12.6M12.2 6.8L14.2 12.6L16.2 6.8", largura: 1.3)
        case 5: Risco(d: "M10.7 6.8L13 12.6L15.3 6.8", largura: 1.5)
        case 6: Risco(d: "M9.8 6.8L11.8 12.6L13.8 6.8M16.1 6.8V12.6", largura: 1.3)
        case 7: Risco(d: "M9.4 6.8L11 12.6L12.6 6.8M14.5 6.8V12.6M16.6 6.8V12.6", largura: 1.1)
        default: nil
        }
    }
}

/// Um caminho de SVG (só M, L, H, V, C, A e Z maiúsculos, arcos de círculo menores que meia volta) num quadro 24×24.
struct TracoSVG: Shape {
    let d: String
    init(_ d: String) { self.d = d }

    func path(in r: CGRect) -> Path {
        var c = Path(), atual = CGPoint.zero
        for trecho in Self.comandos(d[...]) {
            let n = trecho.numeros
            switch trecho.letra {
            case "M": atual = CGPoint(x: n[0], y: n[1]); c.move(to: atual)
            case "L": atual = CGPoint(x: n[0], y: n[1]); c.addLine(to: atual)
            case "H": atual.x = n[0]; c.addLine(to: atual)
            case "V": atual.y = n[0]; c.addLine(to: atual)
            case "C":
                atual = CGPoint(x: n[4], y: n[5])
                c.addCurve(to: atual, control1: CGPoint(x: n[0], y: n[1]), control2: CGPoint(x: n[2], y: n[3]))
            case "A":
                let fim = CGPoint(x: n[5], y: n[6])
                Self.arco(&c, de: atual, a: fim, raio: n[0], horario: n[4] == 1)
                atual = fim
            default: c.closeSubpath()
            }
        }
        return c.applying(CGAffineTransform(scaleX: r.width / 24, y: r.width / 24))
    }

    private static func comandos(_ d: Substring) -> [(letra: Character, numeros: [CGFloat])] {
        var saida: [(letra: Character, numeros: [CGFloat])] = []
        var resto = d
        while let letra = resto.first {
            resto = resto.dropFirst()
            let args = resto.prefix { !$0.isLetter }
            saida.append((letra, args.split(separator: " ").compactMap { Double($0).map { CGFloat($0) } }))
            resto = resto.dropFirst(args.count)
        }
        return saida
    }

    private static func arco(_ c: inout Path, de a: CGPoint, a b: CGPoint, raio: CGFloat, horario: Bool) {
        let meia = CGPoint(x: (a.x - b.x) / 2, y: (a.y - b.y) / 2)
        let corda = hypot(meia.x, meia.y)
        guard corda > 0 else { return }
        let r = max(raio, corda)
        let k = (horario ? 1 : -1) * (r * r - corda * corda).squareRoot() / corda
        let centro = CGPoint(x: (a.x + b.x) / 2 + k * meia.y, y: (a.y + b.y) / 2 - k * meia.x)
        let a0 = atan2(a.y - centro.y, a.x - centro.x), a1 = atan2(b.y - centro.y, b.x - centro.x)
        var anda = a1 - a0
        if horario, anda < 0 { anda += 2 * .pi }
        if !horario, anda > 0 { anda -= 2 * .pi }
        c.addRelativeArc(center: centro, radius: r, startAngle: .radians(a0), delta: .radians(anda))
    }
}
