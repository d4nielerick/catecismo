import SwiftUI
import UIKit

/// Uma frase que a pessoa selecionou no texto de uma leitura (lerSelecao do site): o texto limpo,
/// sem os números dos versículos, e os versículos onde ela começa e termina.
struct SelecaoFrase {
    let texto: String
    let de: String?
    let ate: String?

    /// Como no site (MAX_SELECAO): mais que isso não cabe no card.
    static let maximo = 280

    var longa: Bool { texto.count > Self.maximo }

    /// "Lc 1,26-38" com os versículos 28 a 29 → "Lc 1,28-29" (refDaSelecao). Referência de vários
    /// capítulos fica a da leitura inteira.
    func referencia(_ daLeitura: String) -> String {
        let ref = daLeitura.replacingOccurrences(of: #"\s*\(R\..*\)$"#, with: "", options: .regularExpression)
        guard let de, let m = ref.range(of: #"^(.*?\d+(?:\(\d+\))?),[^,–]*$"#, options: .regularExpression),
              let virgula = ref[m].lastIndex(of: ",") else { return ref }
        let cap = ref[..<virgula]
        return "\(cap),\(de)" + (ate.map { $0 != de ? "-\($0)" : "" } ?? "")
    }
}

extension NSAttributedString.Key {
    /// Marca o número de um versículo no texto (valor: "19", "21b"…), para achar onde a frase começa.
    static let versiculo = NSAttributedString.Key("lp.versiculo")
    /// O "R." do refrão do salmo: fica fora do texto compartilhado (.salmo-r-label no site).
    static let rotuloR = NSAttributedString.Key("lp.rotuloR")
}

enum LerSelecao {
    /// A seleção em `texto`, alargada para palavras inteiras e limpa como no site.
    static func ler(_ texto: NSAttributedString, _ faixa: NSRange) -> SelecaoFrase? {
        let s = texto.string as NSString
        guard faixa.length > 0, NSMaxRange(faixa) <= s.length else { return nil }
        func letra(_ i: Int) -> Bool {
            guard i >= 0, i < s.length, let u = UnicodeScalar(s.character(at: i)) else { return false }
            return CharacterSet.alphanumerics.contains(u) || u == "-"
        }
        // palavra cortada no meio vai inteira
        var ini = faixa.location, fim = NSMaxRange(faixa)
        while ini > 0, letra(ini - 1), texto.attribute(.versiculo, at: ini - 1, effectiveRange: nil) == nil { ini -= 1 }
        while fim < s.length, letra(fim), texto.attribute(.versiculo, at: fim, effectiveRange: nil) == nil { fim += 1 }
        let r = NSRange(location: ini, length: fim - ini)

        // texto sem os números dos versículos
        var bruto = ""
        texto.enumerateAttributes(in: r) { at, sub, _ in
            if at[.versiculo] == nil && at[.rotuloR] == nil { bruto += s.substring(with: sub) } else { bruto += " " }
        }
        var t = bruto.replacingOccurrences(of: "[*†]", with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: #"^[,;:.\s]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"[,;:]$"#, with: ".", options: .regularExpression)
        if t.filter({ $0 == "\"" }).count % 2 == 1 { t = t.replacingOccurrences(of: "\"", with: "") }
        guard t.count >= 3 else { return nil }
        if let u = t.last, !".!?…\"”')".contains(u) { t += "…" }   // frase cortada no meio
        t = t.prefix(1).uppercased() + t.dropFirst()

        // versículos: o último número antes do início (ou o primeiro de dentro, se só há espaço antes
        // dele) e o último antes do fim
        var marcas: [(Int, String)] = []
        texto.enumerateAttribute(.versiculo, in: NSRange(location: 0, length: s.length)) { v, sub, _ in
            if let v = v as? String { marcas.append((sub.location, v.split(separator: ",").last.map(String.init) ?? v)) }
        }
        let dentro = marcas.first { $0.0 >= ini && $0.0 < fim }
        let soEspaco = dentro.map { s.substring(with: NSRange(location: ini, length: $0.0 - ini)).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        let a = soEspaco ? dentro : marcas.last { $0.0 < ini }
        let b = marcas.last { $0.0 < fim }
        return SelecaoFrase(texto: t, de: a?.1 ?? marcas.first?.1, ate: b?.1)
    }

    /// O menu da seleção com "Compartilhar frase" à frente das ações do sistema (Copiar, Traduzir…).
    static func menu(_ v: UITextView, _ faixa: NSRange, sugeridas: [UIMenuElement],
                     aoCompartilhar: ((SelecaoFrase) -> Void)?) -> UIMenu? {
        guard let aoCompartilhar, let sel = ler(v.attributedText, faixa) else { return UIMenu(children: sugeridas) }
        let acao = sel.longa
            ? UIAction(title: "Longo demais (\(sel.texto.count)/\(SelecaoFrase.maximo))", attributes: .disabled) { _ in }
            : UIAction(title: "Compartilhar frase", image: UIImage(systemName: "square.and.arrow.up")) { [weak v] _ in
                v?.selectedTextRange = nil   // a seleção some, como no site (removeAllRanges)
                aoCompartilhar(sel)
            }
        return UIMenu(children: [acao] + sugeridas)
    }
}

/// Texto selecionável (UITextView) para os parágrafos do salmo, com o mesmo menu da prosa.
struct TextoSelecionavel: UIViewRepresentable {
    let texto: NSAttributedString
    var aoCompartilhar: ((SelecaoFrase) -> Void)?

    func makeCoordinator() -> Coordenador { Coordenador() }

    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
        v.isScrollEnabled = false
        v.isEditable = false
        v.isSelectable = true
        v.backgroundColor = .clear
        v.textContainerInset = .zero
        v.textContainer.lineFragmentPadding = 0
        v.delegate = context.coordinator
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return v
    }

    func updateUIView(_ v: UITextView, context: Context) {
        if v.attributedText != texto { v.attributedText = texto }
        context.coordinator.aoCompartilhar = aoCompartilhar
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let w = proposal.width ?? 300
        return CGSize(width: w, height: ceil(uiView.sizeThatFits(CGSize(width: w, height: .greatestFiniteMagnitude)).height))
    }

    final class Coordenador: NSObject, UITextViewDelegate {
        var aoCompartilhar: ((SelecaoFrase) -> Void)?
        func textView(_ v: UITextView, editMenuForTextIn faixa: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            LerSelecao.menu(v, faixa, sugeridas: suggestedActions, aoCompartilhar: aoCompartilhar)
        }
    }
}
