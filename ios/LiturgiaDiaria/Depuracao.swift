import Foundation

/// Atalhos de teste: argumentos de abertura (`-dia 2026-12-24`, `-irPara evangelho`, `-abrirMenu YES`…)
/// que deixam abrir o app já numa tela. Só existem na versão de teste; na da loja, nada disso é lido.
enum Depuracao {
    static func texto(_ chave: String) -> String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: chave)
        #else
        return nil
        #endif
    }

    static func ligado(_ chave: String) -> Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: chave)
        #else
        return false
        #endif
    }

    static func inteiro(_ chave: String) -> Int {
        #if DEBUG
        return UserDefaults.standard.integer(forKey: chave)
        #else
        return 0
        #endif
    }
}
