import Foundation

/// Um trecho contínuo do Catecismo com os mesmos quatro títulos (parte, seção, capítulo, artigo).
/// É a unidade de leitura: uma tela mostra um grupo.
struct Grupo: Identifiable, Hashable {
    let id: Int
    let parte: String
    let secao: String
    let capitulo: String
    let artigo: String
    /// Posições em `Acervo.paragrafos`.
    let faixa: Range<Int>
    let primeiro: Int
    let ultimo: Int

    var numeros: String { primeiro == ultimo ? "§ \(primeiro)" : "§§ \(primeiro)–\(ultimo)" }
}

/// Uma linha do sumário que abre a leitura.
struct Folha: Identifiable, Hashable {
    let titulo: String
    let grupo: Grupo
    var id: Int { grupo.id }
}

struct CapituloSumario: Identifiable, Hashable {
    let id: Int
    /// Vazio quando as folhas não ficam debaixo de um capítulo (ou quando o capítulo é a própria folha).
    let titulo: String
    let folhas: [Folha]
}

struct SecaoSumario: Identifiable, Hashable {
    let id: Int
    let titulo: String
    let capitulos: [CapituloSumario]
    let primeiro: Int
    let ultimo: Int
    var numeros: String { "§§ \(primeiro)–\(ultimo)" }
}

enum EntradaSumario: Identifiable, Hashable {
    case folha(Folha)
    case secao(SecaoSumario)
    var id: String {
        switch self {
        case .folha(let f): return "f\(f.id)"
        case .secao(let s): return "s\(s.id)"
        }
    }
}

struct ParteSumario: Identifiable, Hashable {
    let id: Int
    let titulo: String
    let entradas: [EntradaSumario]
    let primeiro: Int
    let ultimo: Int
}

enum Sumario {
    /// O trecho que abre uma parte, seção ou capítulo antes do primeiro título de dentro.
    static let abertura = "Introdução"

    static func grupos(_ paragrafos: [Paragrafo]) -> [Grupo] {
        var saida: [Grupo] = []
        var inicio = 0
        for i in paragrafos.indices {
            let p = paragrafos[i]
            let fim = i + 1 == paragrafos.count
            let muda = fim || {
                let q = paragrafos[i + 1]
                return q.parte != p.parte || q.secao != p.secao || q.capitulo != p.capitulo || q.artigo != p.artigo
            }()
            if muda {
                saida.append(Grupo(id: saida.count, parte: p.parte, secao: p.secao, capitulo: p.capitulo,
                                   artigo: p.artigo, faixa: inicio..<(i + 1),
                                   primeiro: paragrafos[inicio].numero, ultimo: p.numero))
                inicio = i + 1
            }
        }
        return saida
    }

    /// Junta vizinhos com a mesma chave, sem perder a ordem.
    private static func fatias(_ gs: [Grupo], por chave: (Grupo) -> String) -> [[Grupo]] {
        var saida: [[Grupo]] = []
        for g in gs {
            if let ultimo = saida.last?.last, chave(ultimo) == chave(g) { saida[saida.count - 1].append(g) }
            else { saida.append([g]) }
        }
        return saida
    }

    static func partes(_ grupos: [Grupo]) -> [ParteSumario] {
        fatias(grupos, por: \.parte).enumerated().map { (i, daParte) in
            var entradas: [EntradaSumario] = []
            for daSecao in fatias(daParte, por: \.secao) {
                let secao = daSecao[0].secao
                if secao.isEmpty {
                    // Antes da primeira seção: o Prólogo inteiro ou a abertura da parte.
                    for g in daSecao {
                        entradas.append(.folha(Folha(titulo: daParte.count == 1 ? g.parte : abertura, grupo: g)))
                    }
                } else if daSecao.count == 1 {
                    entradas.append(.folha(Folha(titulo: secao, grupo: daSecao[0])))
                } else {
                    let capitulos = fatias(daSecao, por: \.capitulo).map { doCap -> CapituloSumario in
                        let cap = doCap[0].capitulo
                        if doCap.count == 1, doCap[0].artigo.isEmpty {
                            // O capítulo (ou a abertura da seção) é a própria folha.
                            return CapituloSumario(id: doCap[0].id, titulo: "",
                                                   folhas: [Folha(titulo: cap.isEmpty ? abertura : cap, grupo: doCap[0])])
                        }
                        return CapituloSumario(id: doCap[0].id, titulo: cap, folhas: doCap.map {
                            Folha(titulo: $0.artigo.isEmpty ? abertura : $0.artigo, grupo: $0)
                        })
                    }
                    entradas.append(.secao(SecaoSumario(id: daSecao[0].id, titulo: secao, capitulos: capitulos,
                                                        primeiro: daSecao[0].primeiro, ultimo: daSecao.last!.ultimo)))
                }
            }
            return ParteSumario(id: i, titulo: daParte[0].parte, entradas: entradas,
                                primeiro: daParte[0].primeiro, ultimo: daParte.last!.ultimo)
        }
    }
}

extension ParteSumario {
    /// A parte inteira é uma linha só, com o mesmo nome (o Prólogo).
    var eUmTrechoSo: Bool {
        if entradas.count == 1, case .folha(let f) = entradas[0] { return f.titulo == titulo }
        return false
    }
}
