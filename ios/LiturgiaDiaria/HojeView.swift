import SwiftUI
import TipKit

/// A tela do dia, no desenho do site no celular: papel claro, moldura floral vermelha nas
/// laterais, fita marcadora, data grande em Times itálico, calendário e as leituras.
struct HojeView: View {
    /// Depuração: `-dia AAAA-MM-DD` abre num dia; `-irPara salmo` rola até essa aba depois de carregar
    /// (primeira, salmo, segunda, evangelho ou o número da aba).
    @State private var data = Depuracao.texto("dia").flatMap(Datas.data)
        ?? Posicao.deHoje().flatMap { Datas.data($0.dia) } ?? Date()
    /// Onde a pessoa parou hoje (só na primeira carga) e a rolagem da página.
    @State private var retomar = Depuracao.texto("dia") == nil ? Posicao.deHoje() : nil
    @State private var pagina = Rolagem()
    /// O que um link pediu (liturgia://evangelho, do widget) e ainda não foi atendido.
    @State private var linkPendente: String?
    /// O dia do calendário em que o app esteve na tela pela última vez.
    @State private var hojeVisto = Datas.chave(Date())
    /// As dicas não entram quando a pessoa volta ao meio do texto (empurrariam a leitura).
    @State private var comDicas = (Posicao.deHoje()?.y ?? 0) < 200
    @Environment(\.scenePhase) private var fase
    @State private var dia: Dia?
    /// Por que o dia não abriu: sem internet (tenta de novo sozinho) ou dia que o site não tem.
    enum Falha { case rede, semLeituras }
    @State private var erro: Falha?
    @StateObject private var rede = Rede()
    @State private var audios: Set<String> = []
    @State private var avisos = Avisos.ligados()
    /// Depuração: `-abrirMenu YES` nos argumentos de lançamento abre o menu ao iniciar.
    @State private var menuAberto = Depuracao.ligado("abrirMenu")
    @State private var destaques: [String: Indice.Destaque] = [:]
    @State private var limites: (String, String)?
    @StateObject private var player = Player()
    /// Resumo, trechos, santo e comentário do dia (cada um pode faltar).
    @State private var extras = ExtrasDoDia()
    @State private var pedidoCard: PedidoCard?
    /// A folha "Saiba mais": da celebração do dia ou do santo lembrado na data. Vai inteira para a folha
    /// (`sheet(item:)`); com um Bool, o iOS montava o conteúdo com o estado antigo e ela abria em branco.
    @State private var sobreAberto: FolhaSobre?
    private struct FolhaSobre: Identifiable { let slug, celebracao: String; let santo: SantosFrases.Frase?; var id: String { slug } }
    @State private var fraseDepois = false
    @State private var comentarioAberto = false
    @Namespace private var vidro

    /// Aba ativa (índice em `abas`) e até quando a rolagem não a muda (depois de um toque).
    @State private var ativa = 0
    @State private var travadaAte = Date.distantPast
    @State private var alturaVisivel: CGFloat = 800

    private var chave: String { Datas.chave(data) }
    private var blocos: [Bloco] { dia?.blocos ?? [] }
    private var abas: [Bloco] { blocos.filter(\.temAba) }
    private let molaLuz = Animation.spring(response: 0.5, dampingFraction: 0.68)

    var body: some View {
        GeometryReader { tela in
            let lado = Barra.lado(largura: tela.size.width, abas: abas.count)
            ScrollViewReader { rolagem in
                ZStack(alignment: .top) {
                    Estilo.fundo.ignoresSafeArea()
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: 0).id("topo")
                            cabecalho
                            Rectangle().fill(Estilo.linha).frame(height: 1).padding(.top, 28)
                            Calendario(selecionado: $data, destaques: destaques, limites: limites)
                                .padding(.top, 28)
                            conteudo
                            if dia != nil, comDicas {
                                TipView(DicaAvisos()) { _ in menuAberto = true }.dicaNoPapel()
                            }
                            outrosDias(rolagem)
                        }
                        .padding(.horizontal, Estilo.lado)
                        .padding(.top, 18)
                        // o fim do texto não fica sob a barra de vidro
                        .padding(.bottom, Barra.altura(lado) + 44)
                        .background(AchaRolagem(rolagem: pagina))
                        .overlay(alignment: .topTrailing) { Fita(cor: dia?.cor ?? "branco").padding(.trailing, Estilo.lado) }
                    }
                    .scrollIndicators(.hidden)
                    .coordinateSpace(name: "rolagem")
                    .background(GeometryReader { g in
                        Color.clear.onAppear { alturaVisivel = g.size.height }
                            .onChange(of: g.size.height) { _, h in alturaVisivel = h }
                    })
                    .onPreferenceChange(PosicoesAbas.self) { acompanhar($0) }
                    .onChange(of: chave) { rolagem.scrollTo("topo") }
                    GeometryReader { g in   // faixa de papel sob a barra de status, para o texto não passar por baixo dela
                        Estilo.fundo.frame(height: g.safeAreaInsets.top).ignoresSafeArea(edges: .top)
                    }.allowsHitTesting(false)
                    Moldura().ignoresSafeArea()
                    MenuVidro(data: $data, avisos: $avisos, aberto: $menuAberto, limites: limites, lado: lado, ns: vidro) {
                        BarraLeituras(blocos: abas, ativa: ativa, lado: lado,
                                      larguraAba: Barra.larguraAba(largura: tela.size.width, abas: abas.count, lado: lado), ns: vidro,
                                      anterior: existe(-1), proximo: existe(1),
                                      tocarAba: { irPara($0, rolagem) },
                                      mudarDia: { n in withAnimation(.easeInOut(duration: 0.2)) { mover(n) } })
                    }
                    .animation(.spring(response: 0.4, dampingFraction: 0.82), value: abas.count)
                }
                .task(id: chave) {
                    await carregar()
                    if let p = retomar {
                        retomar = nil
                        if p.dia == chave, dia != nil { await pagina.voltar(a: p) }
                    }
                    if let alvo = linkPendente, chave == Datas.chave(Date()), dia != nil {
                        linkPendente = nil
                        try? await Task.sleep(for: .milliseconds(350))
                        if let i = indiceDaAba(alvo) { irPara(i, rolagem) }
                    }
                    if let alvo = Depuracao.texto("irPara"), ["resumo", "comentario", "alternativa"].contains(alvo) {
                        try? await Task.sleep(for: .milliseconds(500))
                        rolagem.scrollTo(alvo, anchor: UnitPoint(x: 0.5, y: 0.08))
                    } else if let alvo = Depuracao.texto("irPara"), let i = indiceDaAba(alvo) {
                        try? await Task.sleep(for: .milliseconds(500))
                        irPara(i, rolagem)
                    }
                }
                // Toque no widget: mostra hoje e vai à leitura pedida. Com o dia já na tela, vai na hora;
                // senão o pedido espera a carga (acima).
                .onOpenURL { url in
                    guard url.scheme == "liturgia", let alvo = url.host else { return }
                    if chave == Datas.chave(Date()), dia != nil, let i = indiceDaAba(alvo) { irPara(i, rolagem); return }
                    linkPendente = alvo
                    if chave != Datas.chave(Date()) { data = Date() }
                }
            }
        }
        .environmentObject(player)
        .onChange(of: fase) { _, f in
            if f == .background { Guardados.pedirProxima() }
            if f == .active {
                virouODia()
                if erro == .rede { Task { await carregar() } }
                // as notificações podem ter sido desligadas nos Ajustes enquanto o app estava fechado
                Task { let ok = await Avisos.conferir(); if avisos != ok { avisos = ok } }
            }
            else if dia != nil {
                Posicao(hoje: hojeVisto, dia: chave, y: pagina.y, altura: pagina.altura).guardar()
            }
        }
        .onChange(of: rede.ligada) { _, voltou in
            if voltou, erro == .rede { Task { await carregar() } }   // a internet voltou: tenta sozinho
        }
        .onChange(of: avisos) { _, ligado in
            DicaAvisos.desligados = !ligado
            if ligado { DicaAvisos().invalidate(reason: .actionPerformed) }
        }
        .fullScreenCover(isPresented: Binding(get: { player.aberto }, set: { if !$0 { player.parar() } })) {
            LeitorAudioView().environmentObject(player)
                .voltarPelaBorda { player.parar() }
                .preferredColorScheme(.dark)
                .presentationBackground(.clear)   // o gesto de voltar descobre a página de baixo
        }
        .fullScreenCover(item: $pedidoCard) { CompartilharView(pedido: $0).presentationBackground(.clear) }
        .sheet(item: $sobreAberto, onDismiss: {
            if fraseDepois { fraseDepois = false; compartilharSanto() }   // só abre o card com a folha já fechada
        }) { s in
            SobreView(slug: s.slug, celebracao: s.celebracao, data: data, santo: s.santo,
                      compartilhar: { fraseDepois = true; sobreAberto = nil })
        }
        .sheet(isPresented: $comentarioAberto) {
            if let c = extras.comentario { ComentarioInteiroView(comentario: c) }
        }
        .task {
            if let i = await Servidor.compartilhado.indice() {
                destaques = Dictionary(i.destaques.map { ($0.data, $0) }, uniquingKeysWith: { a, _ in a })
                if let a = i.inicio, let b = i.fim { limites = (a, b) }
            }
            let ok = await Avisos.conferir()
            if avisos != ok { avisos = ok }
            await Guardados.renovar()
        }
    }

    /// O app ficou guardado de um dia para o outro: volta mostrando hoje, e não ontem.
    private func virouODia() {
        let hoje = Datas.chave(Date())
        guard hoje != hojeVisto else { return }
        hojeVisto = hoje
        Dicas.contarDia()
        comDicas = true
        if !player.aberto, chave != hoje { data = Date() }
        Task { await Guardados.renovar() }
    }

    // MARK: Barra de leituras

    /// Há leituras no dia ao lado? (sem o índice, deixa andar)
    private func existe(_ n: Int) -> Bool {
        guard let l = limites, let d = Calendar.current.date(byAdding: .day, value: n, to: data) else { return true }
        let k = Datas.chave(d)
        return k >= l.0 && k <= l.1
    }

    /// A aba ativa é a última leitura cujo topo já passou de 40% da altura visível
    /// (o IntersectionObserver do site: logo abaixo do alto, até a metade da tela).
    private func acompanhar(_ topos: [Int: CGFloat]) {
        guard Date() >= travadaAte, !topos.isEmpty else { return }
        let limite = alturaVisivel * 0.4
        let i = topos.filter { $0.value <= limite }.keys.max() ?? 0
        if i != ativa { withAnimation(molaLuz) { ativa = i } }
    }

    /// Toque numa aba: a luz vai já até ela e a rolagem não a mexe até chegar (luzAoToque do site).
    private func irPara(_ i: Int, _ rolagem: ScrollViewProxy) {
        guard abas.indices.contains(i) else { return }
        travadaAte = Date().addingTimeInterval(1.2)
        withAnimation(molaLuz) { ativa = i }
        let rolar = {
            withAnimation(.easeInOut(duration: 0.55)) {
                rolagem.scrollTo("aba-\(i)", anchor: UnitPoint(x: 0.5, y: 0.03))
            }
        }
        // página ainda deslizando: corta o embalo e só então rola, no passo seguinte
        if pagina.parar() { DispatchQueue.main.async(execute: rolar) } else { rolar() }
    }

    /// Depuração: `-abrirCompartilhar evangelho|trecho|santo|sobre|comentario` abre a janela ao carregar.
    private func abrirDepuracao(_ d: Dia) {
        let q = Depuracao.texto("abrirCompartilhar") ?? ""
        switch q {
        case "santo": compartilharSanto()
        case "sobre": abrirSobre()
        case "lembrado": abrirLembrado()
        case "comentario": comentarioAberto = extras.comentario != nil
        default:
            if let l = d.leituras.first(where: { $0.tipo == (q == "trecho" || q.isEmpty ? "evangelho" : q) && !$0.alternativa }) {
                compartilhar(l, d)
            }
        }
    }

    private func indiceDaAba(_ nome: String) -> Int? {
        if let n = Int(nome) { return n }
        switch nome {
        case "primeira": return abas.firstIndex { $0.leitura.tipo == "leitura" }
        case "segunda":
            let ls = abas.indices.filter { abas[$0].leitura.tipo == "leitura" }
            return ls.count > 1 ? ls[1] : nil
        default: return abas.firstIndex { $0.leitura.tipo == nome }
        }
    }

    /// O santo da bolinha do calendário quando ele não é a celebração do dia (São Sebastião, Santa Rita…):
    /// sem isto, a data ficava marcada e a página não dizia por quê.
    private var lembrado: String? {
        guard let dia, dia.data == chave, let n = destaques[chave]?.nome, n != dia.celebracao, extras.santo == nil else { return nil }
        return n
    }

    /// O "Saiba mais" do santo lembrado: o que tem frase em porData ou o da bolinha.
    private var sobreLembrado: (slug: String, celebracao: String)? {
        guard !extras.santoDoDia, let n = extras.santo?.nome ?? lembrado, n != dia?.celebracao, let s = extras.slugs[n] else { return nil }
        return (s, n)
    }

    private func abrirSobre() {
        guard let s = extras.sobre else { return }
        sobreAberto = FolhaSobre(slug: s.slug, celebracao: s.celebracao, santo: extras.santoDoDia ? extras.santo : nil)
    }

    private func abrirLembrado() {
        guard let s = sobreLembrado else { return }
        sobreAberto = FolhaSobre(slug: s.slug, celebracao: s.celebracao, santo: extras.santo)
    }

    // MARK: Cabeçalho (.lp-cabeca)

    private var cabecalho: some View {
        let (linha, nome) = Cabecalho.linhas(data, dia)
        return VStack(alignment: .leading, spacing: 0) {
            Text("Liturgia Diária").font(Estilo.titulo(15.6)).tracking(-0.16)
                .foregroundStyle(CorLiturgica.titulo(dia?.cor ?? "branco"))
                .padding(.top, 18)
            Text(Cabecalho.dataCurta(data)).font(Estilo.titulo(68)).tracking(-1.56)
                .foregroundStyle(Estilo.tinta).padding(.top, 2)
                .accessibilityLabel(Datas.longa(data))
            // domingo com texto próprio (Divina Misericórdia): o nome já está nesta linha, e o "Saiba mais" vem com ele
            let maisNaLinha = nome.isEmpty && extras.sobre != nil
            (Text(linha).font(Estilo.leitura(12.2)).foregroundColor(Estilo.suave)
             + (maisNaLinha ? Text("  SAIBA MAIS").font(Estilo.sans(9, .semibold)).foregroundColor(Estilo.vermelho).kerning(0.72) : Text("")))
                .lineSpacing(4)
                .contentShape(Rectangle())
                .onTapGesture { if maisNaLinha { abrirSobre() } }
                .accessibilityAddTraits(maisNaLinha ? .isButton : [])
                .accessibilityHint(maisNaLinha ? "Abre o resumo da Wikipédia" : "")
                .padding(.top, 6)
            if !nome.isEmpty || extras.santo != nil || lembrado != nil {
                NomeDoDia(nome: nome, santo: extras.santo, lembrado: lembrado, saibaMais: extras.sobre != nil && !nome.isEmpty,
                          saibaMaisLembrado: sobreLembrado != nil,
                          abrirSobre: abrirSobre,
                          abrirLembrado: abrirLembrado,
                          compartilharSanto: compartilharSanto)
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Leituras

    @ViewBuilder private var conteudo: some View {
        if let dia {
            let bs = dia.blocos
            VStack(alignment: .leading, spacing: 0) {
                if let r = extras.resumo {
                    ResumoView(texto: r, hoje: Calendar.current.isDateInToday(data), cor: dia.cor)
                        .padding(.bottom, 44)
                        .id("resumo")
                }
                ForEach(Array(bs.enumerated()), id: \.element.id) { i, b in
                    if i > 0 { Divisor() }
                    let aba = bs[..<i].filter(\.temAba).count
                    VStack(alignment: .leading, spacing: 0) {
                        if b.temAba {   // âncora da aba (scrollTo) e posição para a aba ativa
                            Color.clear.frame(height: 0).id("aba-\(aba)")
                                .background(GeometryReader { g in
                                    Color.clear.preference(key: PosicoesAbas.self,
                                                           value: [aba: g.frame(in: .named("rolagem")).minY])
                                })
                        }
                        LeituraView(leitura: b.leitura, dia: dia,
                                    audio: b.leitura.nomeAudio(entre: dia.leituras).flatMap { audios.contains($0) ? $0 : nil },
                                    compartilhar: podeCompartilhar(b.leitura) ? { compartilhar(b.leitura, dia) } : nil,
                                    ouvir: b.leitura.nomeAudio(entre: dia.leituras).map { nome in { ouvir(nome, dia) } },
                                    compartilharFrase: podeCompartilhar(b.leitura) ? { compartilhar(b.leitura, dia, frase: $0) } : nil)
                        if i == 0, comDicas { TipView(DicaFrase()).dicaNoPapel() }
                        ForEach(b.alternativas) { l in
                            if l.id == bs.flatMap(\.alternativas).first?.id { Color.clear.frame(height: 0).id("alternativa") }
                            Alternativa(leitura: l, dia: dia)
                        }
                        if b.leitura.tipo == "evangelho", !b.leitura.alternativa, let c = extras.comentario,
                           bs.firstIndex(where: { $0.leitura.tipo == "evangelho" }) == i {
                            ComentarioView(comentario: c, abrirInteiro: { comentarioAberto = true })
                                .padding(.top, 48)
                                .id("comentario")
                        }
                    }
                }
                ForEach(Array(dia.outrasMissas.enumerated()), id: \.offset) { _, m in
                    MissaExtra(missa: m, dia: dia)
                }
            }
            .padding(.top, 56)
        } else if let erro {
            VStack(alignment: .leading, spacing: 12) {
                if erro == .semLeituras {
                    Text("Sem leituras").font(Estilo.titulo(32)).foregroundStyle(Estilo.tinta)
                    Text("Ainda não há leituras para este dia.").font(Estilo.leituraD(16)).foregroundStyle(Estilo.texto)
                    Button("VOLTAR PARA HOJE") { player.parar(); data = Date() }
                        .font(Estilo.sans(11, .semibold)).kerning(0.9).foregroundStyle(Estilo.vermelho)
                        .frame(minHeight: 44)
                } else {
                    Text("Sem conexão").font(Estilo.titulo(32)).foregroundStyle(Estilo.tinta)
                    Text("Não foi possível carregar as leituras deste dia.").font(Estilo.leituraD(16)).foregroundStyle(Estilo.texto)
                    Button("TENTAR DE NOVO") { Task { await carregar() } }
                        .font(Estilo.sans(11, .semibold)).kerning(0.9).foregroundStyle(Estilo.vermelho)
                        .frame(minHeight: 44)
                }
            }
            .padding(.top, 56)
        } else {
            Text("Buscando leituras do dia…").font(Estilo.leituraItalicoD(16)).foregroundStyle(Estilo.suave)
                .frame(maxWidth: .infinity).padding(.top, 80)
        }
    }

    /// .lp-dias: dia anterior e próximo, no pé da página.
    private func outrosDias(_ rolagem: ScrollViewProxy) -> some View {
        HStack {
            Button { mover(-1); rolagem.scrollTo("topo") } label: {
                Text("← " + Cabecalho.dataCurta(Calendar.current.date(byAdding: .day, value: -1, to: data)!))
            }.accessibilityLabel("Dia anterior").disabled(!existe(-1)).opacity(existe(-1) ? 1 : 0.3)
            Spacer()
            Button { mover(1); rolagem.scrollTo("topo") } label: {
                Text(Cabecalho.dataCurta(Calendar.current.date(byAdding: .day, value: 1, to: data)!) + " →")
            }.accessibilityLabel("Próximo dia").disabled(!existe(1)).opacity(existe(1) ? 1 : 0.3)
        }
        .font(Estilo.titulo(24)).foregroundStyle(Estilo.tinta)
        .padding(.top, 64)
        .opacity(dia == nil ? 0 : 1)
    }

    // MARK: Compartilhar (botoesDeCompartilhar e compartilharSanto do site)

    private func podeCompartilhar(_ l: Leitura) -> Bool {
        !l.alternativa && ["leitura", "salmo", "evangelho"].contains(l.tipo)
    }

    /// `frase`: o pedaço que a pessoa selecionou no texto; o card abre já em "Trecho" com ele.
    private func compartilhar(_ l: Leitura, _ dia: Dia, frase: SelecaoFrase? = nil) {
        let trecho = frase?.texto ?? extras.trechos?.trechos?[l.referencia] ?? ""
        let fotos = extras.catalogo?.escolher(tempo: dia.tempo, cor: dia.cor, dt: dia.data,
                                              preferida: extras.trechos?.imagens?[l.referencia]) ?? []
        var ref = l.referencia.replacingOccurrences(of: #"\s*\(R\..*\)$"#, with: "", options: .regularExpression)
        if let frase {
            ref = frase.referencia(ref)
            DicaFrase().invalidate(reason: .actionPerformed)   // já sabe usar
        }
        pedidoCard = PedidoCard(
            conteudo: ConteudoCard(dt: dia.data, trecho: trecho, referencia: ref, rotulo: l.rotulo,
                                   dataCurta: Cabecalho.dataCurta(data), cor: dia.cor),
            dia: dia, leitura: l, fotos: fotos, selo: nil, noTrecho: frase != nil)
    }

    private func compartilharSanto() {
        guard let dia, let s = extras.santo else { return }
        let fotos = extras.catalogo?.escolher(tempo: dia.tempo, cor: dia.cor, dt: dia.data, preferida: s.imagem) ?? []
        pedidoCard = PedidoCard(
            conteudo: ConteudoCard(dt: dia.data, trecho: s.frase, referencia: s.nome ?? dia.celebracao, rotulo: "Santo do dia",
                                   dataCurta: Cabecalho.dataCurta(data), cor: dia.cor, aspas: true),
            dia: nil, leitura: nil, fotos: fotos, selo: "Santo do dia")
    }

    // MARK: Ouvir (botaoOuvir do site)

    /// Abre a tela de ouvir na leitura `nome`; a fila são as leituras do dia que têm voz.
    private func ouvir(_ nome: String, _ dia: Dia) {
        let fila = ItemFila.fila(audios)
        guard let inicio = fila.firstIndex(where: { $0.nome == nome }) else { return }
        player.ouvir(dia: dia.data, cor: dia.cor, fila: fila, inicio: inicio)
    }

    private func mover(_ n: Int) {
        player.parar()
        if let d = Calendar.current.date(byAdding: .day, value: n, to: data) { data = d }
    }

    private func carregar() async {
        dia = nil; erro = nil; audios = []; ativa = 0; travadaAte = .distantPast; extras = ExtrasDoDia()
        player.parar()
        let alvo = chave
        do {
            // A cópia do aparelho abre na hora, com o resumo, os Padres e o fone que já estão guardados;
            // o site é consultado depois e, se algo mudou, a página troca sem esperar ninguém.
            if let copia = await Servidor.compartilhado.guardado(alvo) {
                let e = await Servidor.$soDisco.withValue(true) { await Servidor.compartilhado.extras(copia) }
                guard alvo == chave else { return }
                dia = copia; extras = e; audios = Servidor.audiosGuardados(alvo)
                Task { await atualizarPelaRede(alvo) }
                if Depuracao.texto("abrirCompartilhar") != nil { abrirDepuracao(copia) }
                if let q = Depuracao.texto("ouvir"), audios.contains(q) { ouvir(q, copia) }
                return
            }
            let d = try await Servidor.compartilhado.dia(alvo)
            guard alvo == chave else { return }
            // Primeira vez neste dia: o resumo e o fone entram junto com as leituras (senão chegam
            // depois e empurram o texto). Se a rede demorar, as leituras não esperam mais que 1,5 s.
            let tExtras = Task { await Servidor.compartilhado.extras(d) }
            let tAudios = Task { await Self.audiosDisponiveis(alvo) }
            let juntos = await Self.chegaEm(1.5) { _ = await tExtras.value; _ = await tAudios.value }
            guard alvo == chave else { return }
            if juntos {
                dia = d; extras = await tExtras.value; audios = await tAudios.value
            } else {
                dia = d
                let e = await tExtras.value
                guard alvo == chave else { return }
                withAnimation(.easeOut(duration: 0.35)) { extras = e }
                let a = await tAudios.value
                guard alvo == chave else { return }
                audios = a
            }
            if Depuracao.texto("abrirCompartilhar") != nil { abrirDepuracao(d) }
            // Depuração: `-ouvir evangelho` (ou salmo, primeira-leitura…) abre a tela de ouvir ao carregar
            if let q = Depuracao.texto("ouvir"), audios.contains(q), alvo == chave { ouvir(q, d) }
        } catch { if alvo == chave { erro = (error as? ErroDia) == .semLeituras ? .semLeituras : .rede } }
    }

    /// Depois de abrir pela cópia: pergunta ao site pelo dia, pelos extras e pelas vozes, e troca só o que mudou.
    private func atualizarPelaRede(_ alvo: String) async {
        let novo = await Servidor.compartilhado.renovar(alvo)
        guard let base = novo ?? dia, alvo == chave else { return }
        async let e = Servidor.compartilhado.extras(base)
        async let a = Self.audiosDisponiveis(alvo)
        let (ne, na) = await (e, a)
        guard alvo == chave else { return }
        if let novo { dia = novo }
        extras = ne
        // sem rede as consultas falham e voltam vazias: aí o fone guardado fica
        if !na.isEmpty, na != audios { audios = na }
    }

    /// Quais leituras do dia já têm voz (as consultas vão juntas, não uma depois da outra).
    private static func audiosDisponiveis(_ dia: String) async -> Set<String> {
        await withTaskGroup(of: String?.self) { grupo in
            for nome in ["primeira-leitura", "salmo", "segunda-leitura", "evangelho"] {
                grupo.addTask { await Servidor.compartilhado.temAudio(dia: dia, nome: nome) ? nome : nil }
            }
            var s = Set<String>()
            for await n in grupo { if let n { s.insert(n) } }
            if !s.isEmpty { Servidor.guardarAudios(s, dia) }
            return s
        }
    }

    /// true se `trabalho` termina antes de `segundos`; senão desiste de esperar (o trabalho segue).
    private static func chegaEm(_ segundos: Double, _ trabalho: @escaping @Sendable () async -> Void) async -> Bool {
        // Não dá para usar um TaskGroup: ele espera todos os filhos, e o trabalho não para no meio.
        let corrida = Corrida()
        return await withCheckedContinuation { c in
            Task { await trabalho(); if await corrida.primeiro() { c.resume(returning: true) } }
            Task {
                try? await Task.sleep(nanoseconds: UInt64(segundos * 1_000_000_000))
                if await corrida.primeiro() { c.resume(returning: false) }
            }
        }
    }
}

/// Quem chega primeiro numa corrida (só o primeiro recebe true).
private actor Corrida {
    private var terminou = false
    func primeiro() -> Bool { if terminou { return false }; terminou = true; return true }
}

/// Topo de cada leitura com aba, no espaço da rolagem.
struct PosicoesAbas: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, b in b })
    }
}

/// .lp-faixa: a faixa floral (assets/img/liturgia-faixa.webp) pintada de vermelho, fixa nas
/// duas laterais. No celular cada faixa tem 56pt, 30pt fora da tela (só 26pt aparecem).
struct Moldura: View {
    @Environment(\.colorScheme) private var esquema
    var body: some View {
        GeometryReader { g in
            let largura: CGFloat = 56
            let altura = largura * 1820 / 240
            let n = Int(ceil(g.size.height / altura)) + 1
            let faixa = VStack(spacing: 0) {
                ForEach(0..<n, id: \.self) { _ in
                    Image("Faixa").renderingMode(esquema == .dark ? .template : .original)
                        .resizable().interpolation(.high).frame(width: largura, height: altura)
                }
            }
            .frame(width: largura, height: g.size.height, alignment: .top).clipped()
            faixa.position(x: -30 + largura / 2, y: g.size.height / 2)
            faixa.position(x: g.size.width - 26 + largura / 2, y: g.size.height / 2)
        }
        // no papel noturno a faixa deixa o vermelho e vira um tom do próprio fundo, um pouco mais claro
        // (pedido do Daniel em 19/12): o vermelho nas laterais disputava com o texto
        .foregroundStyle(Estilo.faixaNoturna)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// .lp-fita: a fita marcadora que desce do alto da página, na cor litúrgica.
struct Fita: View {
    let cor: String
    var body: some View {
        let (fundo, costura, borda) = CorLiturgica.fita(cor)
        Canvas { ctx, s in
            let sx = s.width / 30, sy = s.height / 68
            var f = Path()
            f.move(to: CGPoint(x: 0, y: -1)); f.addLine(to: CGPoint(x: 30 * sx, y: -1))
            f.addLine(to: CGPoint(x: 30 * sx, y: 68 * sy)); f.addLine(to: CGPoint(x: 15 * sx, y: 56 * sy))
            f.addLine(to: CGPoint(x: 0, y: 68 * sy)); f.closeSubpath()
            ctx.fill(f, with: .color(fundo))
            ctx.stroke(f, with: .color(borda), lineWidth: 1)
            var c = Path()
            c.move(to: CGPoint(x: 3.5 * sx, y: -1)); c.addLine(to: CGPoint(x: 3.5 * sx, y: 61 * sy))
            c.addLine(to: CGPoint(x: 15 * sx, y: 51.5 * sy)); c.addLine(to: CGPoint(x: 26.5 * sx, y: 61 * sy))
            c.addLine(to: CGPoint(x: 26.5 * sx, y: -1))
            ctx.stroke(c, with: .color(costura), style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
        }
        .frame(width: 18, height: 42)
        .offset(y: -1)
        .accessibilityHidden(true)
    }
}
