import SwiftUI

/// O calendário mensal do site (.cal-wrap): mês com setas, iniciais dos dias, hoje em
/// quadrado escuro, dia aberto em cinza claro e pontinhos (dourado = santo, azul = Nossa Senhora).
struct Calendario: View {
    @Binding var selecionado: Date
    let destaques: [String: Indice.Destaque]
    /// Primeiro e último dia com leituras ("AAAA-MM-DD"). Fora disso o dia fica apagado e não abre.
    var limites: (String, String)? = nil
    @State private var mes: Date = Date()

    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "pt_BR")
        c.firstWeekday = 1
        return c
    }()
    private static let nomeMes: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "LLLL yyyy"; return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {   // setas com 44 pt de toque (o mínimo da Apple), o mesmo desenho de antes
                Button { trocarMes(-1) } label: { Text("‹").font(.system(size: 22)).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel("Mês anterior")
                    .disabled(!temMes(-1)).opacity(temMes(-1) ? 1 : 0.3)
                Text(Self.nomeMes.string(from: mes).capitalizedFirst)
                    .font(Estilo.sans(15, .semibold)).foregroundStyle(Estilo.tinta).frame(minWidth: 148)
                Button { trocarMes(1) } label: { Text("›").font(.system(size: 22)).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel("Próximo mês")
                    .disabled(!temMes(1)).opacity(temMes(1) ? 1 : 0.3)
            }
            .foregroundStyle(Estilo.suave)
            .padding(.bottom, 3)

            let colunas = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: colunas, spacing: 2) {
                ForEach(Array(["D", "S", "T", "Q", "Q", "S", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(Estilo.sans(11, .semibold)).foregroundStyle(Estilo.suave).padding(.vertical, 4)
                }
                ForEach(Array(celulas.enumerated()), id: \.offset) { _, d in
                    if let d { celula(d) } else { Color.clear.frame(height: 36) }
                }
            }
        }
        .onAppear { mes = inicioDoMes(selecionado) }
        .onChange(of: selecionado) { _, novo in mes = inicioDoMes(novo) }
    }

    private func celula(_ d: Date) -> some View {
        let hoje = cal.isDateInToday(d)
        let sel = cal.isDate(d, inSameDayAs: selecionado)
        let destaque = destaques[Datas.chave(d)]
        let tem = dentro(d)
        let ponto: Color? = destaque.map { hoje ? Estilo.fundo.opacity(0.85) : ($0.tipo == "santo" ? Color(hex: 0xc9ab6b) : Color(hex: 0x8fa6c4)) }
        return Button { selecionado = d } label: {
            Text("\(cal.component(.day, from: d))")
                .font(Estilo.sans(15.5, hoje || sel ? .semibold : .regular))
                .foregroundStyle(hoje ? Estilo.fundo : (sel ? Estilo.tinta : Color.dupla(0x3a3632, 0xd9d1c4)))
                .frame(maxWidth: .infinity)
                .padding(.top, 6).padding(.bottom, 12)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(hoje ? Color.dupla(0x26211b, 0xf2ebdf) : (sel ? Estilo.linha : .clear))
                        .padding(.horizontal, 4)
                )
                .overlay(alignment: .bottom) {
                    if let ponto { Circle().fill(ponto).frame(width: 4, height: 4).padding(.bottom, 4) }
                }
        }
        .buttonStyle(.plain)
        .disabled(!tem).opacity(tem ? 1 : 0.28)
        .accessibilityLabel(Datas.longa(d) + (destaque.map { ", " + $0.nome } ?? "") + (tem ? "" : ", sem leituras"))
    }

    private var celulas: [Date?] {
        let inicio = inicioDoMes(mes)
        let vazios = (cal.component(.weekday, from: inicio) - cal.firstWeekday + 7) % 7
        let n = cal.range(of: .day, in: .month, for: inicio)!.count
        return Array(repeating: nil, count: vazios) + (0..<n).map { cal.date(byAdding: .day, value: $0, to: inicio) }
    }

    private func inicioDoMes(_ d: Date) -> Date { cal.date(from: cal.dateComponents([.year, .month], from: d))! }
    /// O dia tem leituras? (sem o índice, deixa abrir)
    private func dentro(_ d: Date) -> Bool {
        guard let l = limites else { return true }
        let k = Datas.chave(d)
        return k >= l.0 && k <= l.1
    }

    /// O mês ao lado tem algum dia com leituras?
    private func temMes(_ n: Int) -> Bool {
        guard let l = limites, let outro = cal.date(byAdding: .month, value: n, to: inicioDoMes(mes)) else { return true }
        if n < 0 {
            guard let ultimo = cal.date(byAdding: .day, value: -1, to: inicioDoMes(mes)) else { return true }
            return Datas.chave(ultimo) >= l.0
        }
        return Datas.chave(outro) <= l.1
    }

    private func trocarMes(_ n: Int) { mes = cal.date(byAdding: .month, value: n, to: mes)! }
}
