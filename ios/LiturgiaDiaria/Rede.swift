import Foundation
import Network

/// Há internet? Serve para tentar de novo sozinho quando ela volta, sem a pessoa tocar em nada.
@MainActor
final class Rede: ObservableObject {
    @Published private(set) var ligada = true
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] caminho in
            let ok = caminho.status == .satisfied
            Task { @MainActor in
                guard let self, self.ligada != ok else { return }
                self.ligada = ok
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.danielerick.liturgia.rede"))
    }

    deinit { monitor.cancel() }
}
