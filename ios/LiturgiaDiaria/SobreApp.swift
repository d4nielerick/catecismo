import SwiftUI

/// "Sobre o app": de onde vêm os textos, a privacidade e o contato. Aberta pelo fim do menu.
struct SobreAppView: View {
    @Environment(\.dismiss) private var fechar

    static let privacidade = URL(string: "https://santadoutrina.com/privacidade/")!
    static let contato = URL(string: "mailto:liturgia@santadoutrina.com")!
    static let site = URL(string: "https://santadoutrina.com/liturgiadiaria/")!

    private var versao: String {
        let i = Bundle.main.infoDictionary
        let v = i?["CFBundleShortVersionString"] as? String ?? ""
        let b = i?["CFBundleVersion"] as? String ?? ""
        return "Versão \(v) (\(b))"
    }

    var body: some View {
        Folhinha(sobre: "Santa Doutrina", titulo: "Liturgia Diária", fechar: { fechar() }) {
            texto("As leituras da missa de cada dia, o santo do dia e o comentário dos Padres da Igreja. Gratuito e sem anúncios.")
                .padding(.bottom, 26)

            titulo("Textos")
            texto("Leituras: textos litúrgicos da CNBB.")
            texto("Comentário: Catena Aurea de São Tomás de Aquino (séc. XIII), traduzida do latim a partir do texto do Corpus Thomisticum, e Catecismo da Igreja Católica.")
            Text(wikipedia).font(Estilo.leituraD(15)).foregroundStyle(Estilo.texto).tint(Estilo.texto)
                .lineSpacing(15 * 0.5).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 26)

            titulo("Privacidade")
            texto("O app não pede cadastro, não rastreia e não tem anúncios. O tamanho do texto, os avisos e o ponto em que você parou ficam só neste aparelho.")
            atalho("Política de privacidade", Self.privacidade)
                .padding(.bottom, 26)

            titulo("Contato")
            atalho("liturgia@santadoutrina.com", Self.contato)
            atalho("santadoutrina.com/liturgiadiaria", Self.site)
                .padding(.bottom, 26)

            Text(versao).font(Estilo.sans(12)).foregroundStyle(Estilo.suave)
        }
    }

    private var wikipedia: AttributedString {
        var a = AttributedString("Santos: textos adaptados da ")
        var w = AttributedString("Wikipédia"); w.link = URL(string: "https://pt.wikipedia.org/"); w.underlineStyle = .single
        var c = AttributedString("CC BY-SA 4.0"); c.link = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/deed.pt_BR"); c.underlineStyle = .single
        a += w; a += AttributedString(", sob a licença "); a += c; a += AttributedString(".")
        return a
    }

    private func titulo(_ t: String) -> some View {
        Text(t.uppercased()).font(Estilo.sans(11, .semibold)).kerning(1.3)
            .foregroundStyle(Estilo.suave).padding(.bottom, 10)
            .accessibilityAddTraits(.isHeader).accessibilityLabel(t)
    }

    private func texto(_ t: String) -> some View {
        Text(t).font(Estilo.leituraD(15)).foregroundStyle(Estilo.texto).lineSpacing(15 * 0.5)
            .fixedSize(horizontal: false, vertical: true).padding(.bottom, 10)
    }

    private func atalho(_ t: String, _ url: URL) -> some View {
        Link(destination: url) {
            Text(t).font(Estilo.sans(15, .semibold)).foregroundStyle(Estilo.vermelho).underline()
                .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }
    }
}
