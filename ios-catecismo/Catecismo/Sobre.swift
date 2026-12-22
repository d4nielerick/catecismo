import SwiftUI

/// "Sobre o app": de onde vem o texto, a privacidade e o endereço do site. Aberta pelo fim do sumário.
struct SobreView: View {
    @Environment(\.dismiss) private var fechar

    static let fonte = URL(string: "https://www.vatican.va/archive/cathechism_po/index_new/prima-pagina-cic_po.html")!
    static let site = URL(string: "https://santadoutrina.com/")!

    private var versao: String {
        let i = Bundle.main.infoDictionary
        let v = i?["CFBundleShortVersionString"] as? String ?? ""
        let b = i?["CFBundleVersion"] as? String ?? ""
        return "Versão \(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Catecismo")
                        .font(Estilo.titulo(34))
                        .foregroundStyle(Estilo.tinta)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 10)
                    texto("O Catecismo da Igreja Católica para buscar, ler e guardar. Gratuito, sem anúncios e sem internet.")
                        .padding(.bottom, 16)

                    titulo("Texto")
                    texto("Catecismo da Igreja Católica, no texto publicado pela Santa Sé em vatican.va. © Libreria Editrice Vaticana.")
                    texto("A grafia foi adaptada do português de Portugal para o do Brasil, palavra por palavra. Nada mais foi mudado no texto.")
                    atalho("Texto original em vatican.va", Self.fonte)
                        .padding(.bottom, 16)

                    titulo("Privacidade")
                    texto("O app não pede cadastro, não rastreia e não tem anúncios. Os parágrafos guardados e o ponto em que você parou ficam só neste aparelho.")
                        .padding(.bottom, 16)

                    titulo("Site")
                    atalho("santadoutrina.com", Self.site)
                        .padding(.bottom, 16)

                    Text(versao).font(Estilo.sans(12)).foregroundStyle(Estilo.suave)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Estilo.lado)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .background(Estilo.fundo.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fechar") { fechar() }
                }
            }
            .toolbarBackground(Estilo.fundo, for: .navigationBar)
        }
        .tint(Estilo.vermelho)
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
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }
    }
}
