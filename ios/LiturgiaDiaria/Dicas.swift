import SwiftUI
import TipKit

/// Dicas curtas no lugar e na hora certa, em vez de um tour na primeira abertura (cartilha da Apple:
/// Onboarding e Offering help). No máximo uma por dia; somem quando a pessoa fecha ou já usou o recurso.
enum Dicas {
    /// Depuração: `-dicas YES` mostra todas, sem esperar os dias.
    static func preparar() {
        if UserDefaults.standard.bool(forKey: "dicas") { Tips.showAllTipsForTesting() }
        try? Tips.configure([.displayFrequency(.daily)])
        contarDia()
    }

    /// Em quantos dias diferentes o app foi aberto.
    static func contarDia() {
        let u = UserDefaults.standard, hoje = Datas.chave(Date())
        if u.string(forKey: "ultimoDiaAberto") != hoje {
            u.set(hoje, forKey: "ultimoDiaAberto")
            u.set(u.integer(forKey: "diasAbertos") + 1, forKey: "diasAbertos")
        }
        let n = u.integer(forKey: "diasAbertos")
        DicaFrase.dias = n
        DicaAvisos.dias = n
        DicaAvisos.desligados = !Avisos.ligados()
    }
}

/// No fim da primeira leitura, a partir do segundo dia.
struct DicaFrase: Tip {
    @Parameter static var dias: Int = 0
    var title: Text { Text("Compartilhe uma frase") }
    var message: Text? { Text("Segure o texto de uma leitura, escolha a frase e toque em “Compartilhar frase”.") }
    var rules: [Rule] { #Rule(Self.$dias) { $0 >= 2 } }
    var options: [TipOption] { MaxDisplayCount(3) }
}

/// No pé da página, a partir do quarto dia, se os avisos estão desligados.
struct DicaAvisos: Tip {
    @Parameter static var dias: Int = 0
    @Parameter static var desligados: Bool = true
    var title: Text { Text("O Evangelho às 6h") }
    var message: Text? { Text("Você pode receber todo dia um aviso com o Evangelho.") }
    var actions: [Action] { Action(id: "menu", title: "Ver no menu") }
    var rules: [Rule] {
        #Rule(Self.$dias) { $0 >= 4 }
        #Rule(Self.$desligados) { $0 }
    }
    var options: [TipOption] { MaxDisplayCount(3) }
}

/// A dica com a cara da página: papel, título em itálico e o fechar discreto.
struct EstiloDica: TipViewStyle {
    func makeBody(configuration c: Configuration) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                c.title?.font(Estilo.titulo(21)).foregroundStyle(Estilo.tinta)
                c.message?.font(Estilo.leituraD(15)).foregroundStyle(Estilo.texto).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(c.actions) { a in
                    Button(action: a.handler) {
                        a.label().font(Estilo.leituraD(15)).foregroundStyle(Estilo.vermelho)
                            .frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            .padding(.vertical, 14)
            Spacer(minLength: 0)
            Button { c.tip.invalidate(reason: .tipClosed) } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Estilo.icone)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Fechar a dica")
        }
        .padding(.leading, 16)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Estilo.pelicula(0.05)))
        .padding(.top, 36)
    }
}

extension View {
    /// Só o desenho do `EstiloDica`: sem o cartão que o TipKit põe por trás.
    func dicaNoPapel() -> some View {
        tipViewStyle(EstiloDica()).tipBackground(Color.clear).tipCornerRadius(0)
    }
}
