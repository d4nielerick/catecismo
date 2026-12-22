import Foundation
import UserNotifications

/// Aviso local das 6h com a referência do Evangelho. Agendado no próprio aparelho:
/// não depende de servidor nem de internet na hora. Os próximos 30 dias são agendados toda vez que
/// o app abre e quando o iOS o acorda em segundo plano (Guardados.renovar).
enum Avisos {
    static let chaveLigado = "avisos6h"
    static let dias = 30   // o iOS aceita até 64 avisos agendados

    static func ligados() -> Bool { UserDefaults.standard.bool(forKey: chaveLigado) }

    static func ligar() async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(ok, forKey: chaveLigado)
        // agendar 30 dias pode ir à rede e demorar: o botão responde já, e os avisos entram por trás
        if ok { Task { await reagendar() } }
        return ok
    }

    /// A pessoa desligou as notificações do app nos Ajustes do iPhone: o menu não pode continuar dizendo
    /// "ligado". Devolve o estado de verdade e, se foi negado, desliga a escolha guardada.
    static func conferir() async -> Bool {
        guard ligados() else { return false }
        let estado = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        if estado == .denied { desligar(); return false }
        return true
    }

    static func desligar() {
        UserDefaults.standard.set(false, forKey: chaveLigado)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func reagendar() async {
        guard ligados() else { return }
        let centro = UNUserNotificationCenter.current()
        let hoje = Calendar.current.startOfDay(for: Date())
        for i in 0..<dias {
            guard let dia = Calendar.current.date(byAdding: .day, value: i, to: hoje),
                  let d = await Self.leituras(Datas.chave(dia)) else { continue }
            var quando = Calendar.current.dateComponents([.year, .month, .day], from: dia)
            quando.hour = 6; quando.minute = 0
            if let h = Calendar.current.date(from: quando), h <= Date() { continue }   // 6h de hoje já passou
            guard ligados() else { return }   // desligou no meio do caminho
            let ev = d.leituras.first(where: { $0.tipo == "evangelho" })
            let c = UNMutableNotificationContent()
            c.title = "Evangelho de hoje"
            c.body = [ev?.referencia, d.celebracao].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            c.sound = .default
            // o mesmo identificador troca o aviso antigo do dia: nunca há um momento sem avisos
            try? await centro.add(UNNotificationRequest(identifier: "ev-\(d.data)", content: c,
                                  trigger: UNCalendarNotificationTrigger(dateMatching: quando, repeats: false)))
        }
    }

    /// O dia guardado no aparelho; só vai à rede se ele faltar.
    private static func leituras(_ chave: String) async -> Dia? {
        if let d = await Servidor.compartilhado.guardado(chave) { return d }
        return try? await Servidor.compartilhado.dia(chave)
    }
}
