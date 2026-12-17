import SwiftUI
import UIKit
import Photos

/// O que abrir na janela de compartilhar (abrirCard do site).
struct PedidoCard: Identifiable {
    let id = UUID()
    var conteudo: ConteudoCard
    /// Com o dia e a leitura: abre em "Esta leitura" e há "Todas as leituras" e "Trecho".
    var dia: Dia?
    var leitura: Leitura?
    var fotos: [CatalogoCards.Pintura]
    /// "Santo do dia" no alto, quando o card é de uma frase do santo.
    var selo: String?
    /// Abre já em "Trecho" (a frase que a pessoa selecionou no texto).
    var noTrecho = false
}

/// A janela escura de compartilhar: um trilho só, no meio da tela, com tudo o que dá para mandar —
/// Trecho (Feed · Stories · Só texto), Esta leitura e Todas — que se troca arrastando para os lados.
/// As abas de cima acompanham o trilho; embaixo ficam as opções do que está na frente e os destinos.
struct CompartilharView: View {
    let pedido: PedidoCard
    @Environment(\.dismiss) private var fechar

    enum Modo: String, CaseIterable { case trecho = "Trecho", leitura = "Esta leitura", todas = "Todas" }
    /// Uma posição do trilho: o modo e o layout (no trecho) ou a página.
    struct Slide: Hashable { var modo: Modo; var i = 0 }

    @State private var slide: Slide?
    @State private var conteudo: ConteudoCard
    @State private var foto = 0
    @State private var arte: UIImage?
    @State private var cards: [Int: UIImage] = [:]
    @State private var desenhando = false
    @State private var paginas: [Modo: [UIImage]] = [:]
    @State private var minis: [String: UIImage] = [:]
    @State private var versos: Versos?
    @State private var sel: (Int, Int)?
    @State private var escolhendo = false
    @State private var aviso = ""
    @State private var avisoVisivel = false
    @State private var geracao = 0
    @Namespace private var abasNS

    static let fundo = Color(hex: 0x17140f)
    static let creme = Color(hex: 0xf2ead8)

    init(pedido: PedidoCard) {
        self.pedido = pedido
        var c = pedido.conteudo
        c.trecho = c.trecho.capitalizedFirst
        _conteudo = State(initialValue: c)
        var s = Slide(modo: pedido.dia != nil && pedido.leitura != nil && !pedido.noTrecho ? .leitura : .trecho)
        // depuração: -modoCard trecho|todas e -layoutCard 0…2
        switch UserDefaults.standard.string(forKey: "modoCard") {
        case "trecho": s.modo = .trecho
        case "todas" where pedido.dia != nil: s.modo = .todas
        default: break
        }
        if s.modo == .trecho { s.i = min(max(UserDefaults.standard.integer(forKey: "layoutCard"), 0), 2) }
        _slide = State(initialValue: s)
    }

    private var atual: Slide { slide ?? Slide(modo: .trecho) }
    private var modo: Modo { atual.modo }
    private var layout: Int { modo == .trecho ? atual.i : 0 }
    private var comPaginas: Bool { pedido.dia != nil && pedido.leitura != nil }
    private var modos: [Modo] { !comPaginas ? [.trecho] : conteudo.trecho.isEmpty && versos == nil ? [.leitura, .todas] : Modo.allCases }
    private var slides: [Slide] {
        modos.flatMap { m in (0..<(m == .trecho ? LayoutCard.allCases.count : paginas[m]?.count ?? 1)).map { Slide(modo: m, i: $0) } }
    }
    private func imagem(_ s: Slide) -> UIImage? {
        if s.modo == .trecho { return cards[s.i] }
        guard let ps = paginas[s.modo], ps.indices.contains(s.i) else { return nil }
        return ps[s.i]
    }
    /// O que está na frente já está desenhado e pode ser mandado?
    private var pronto: Bool { modo == .trecho ? cards[layout] != nil && !desenhando : paginas[modo] != nil }

    var body: some View {
        ZStack {
            Self.fundo.ignoresSafeArea()
            VStack(spacing: 0) {
                topo
                if modos.count > 1 { seletorModos.padding(.top, 10).padding(.horizontal, 20) }
                palco.frame(maxHeight: .infinity)
                opcoes
                acoes.padding(.top, 14)
            }
            .padding(.bottom, 10)
        }
        .overlay(alignment: .bottom) { mensagem.padding(.bottom, 118) }
        .sensoryFeedback(.selection, trigger: slide)
        .task { await preparar() }
        .onChange(of: modo) { _, m in Task { await prepararPaginas(m) } }
        // painel próprio em vez de .sheet: dentro do fullScreenCover a folha não abria no aparelho
        .overlay {
            if escolhendo, let v = versos {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.55).ignoresSafeArea()
                        .onTapGesture { fecharEscolha() }
                    EscolherVersos(versos: v, sel: sel, cor: conteudo.cor,
                                   escolher: { a, b, exato in escolher(a, b, exato: exato) },
                                   pronto: fecharEscolha)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.top, 72)
                        .ignoresSafeArea(edges: .bottom)
                        .transition(.move(edge: .bottom))
                }
            }
        }
        .voltarPelaBorda(acompanha: !escolhendo) { if escolhendo { fecharEscolha() } else { fechar() } }
        .preferredColorScheme(.dark)
        .modifier(MovimentoReduzido())
    }

    private func fecharEscolha() { withAnimation(.easeOut(duration: 0.25)) { escolhendo = false } }

    // MARK: Partes

    private var topo: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Compartilhar").font(Estilo.titulo(28)).foregroundStyle(Self.creme)
                    .accessibilityAddTraits(.isHeader)
                Text(pedido.selo ?? "\(conteudo.rotulo) · \(pedido.conteudo.referencia)")
                    .font(Estilo.sans(13)).foregroundStyle(Self.creme.opacity(0.6)).lineLimit(1)
            }
            Spacer()
            Button { fechar() } label: {
                Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Self.creme)
                    .frame(width: 44, height: 44).contentShape(Circle()).modifier(VidroEscuro(forma: Circle()))
            }
            .buttonStyle(Afunda())
            .accessibilityLabel("Fechar")
        }
        .padding(.leading, 22).padding(.trailing, 16).padding(.top, 4)
    }

    private var seletorModos: some View {
        HStack(spacing: 0) {
            ForEach(modos, id: \.self) { m in
                Button { irPara(Slide(modo: m, i: m == .trecho && modo == .trecho ? layout : 0)) } label: {
                    Text(m.rawValue).font(Estilo.sans(14, .semibold)).lineLimit(1)
                        .foregroundStyle(m == modo ? Color(hex: 0x1c1812) : Self.creme.opacity(0.7))
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .background { if m == modo { Capsule().fill(Self.creme).matchedGeometryEffect(id: "aba", in: abasNS) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(m == modo ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Self.creme.opacity(0.1)))
        .animation(.snappy(duration: 0.28), value: modo)
    }

    private func irPara(_ s: Slide) { withAnimation(.snappy(duration: 0.35)) { slide = s } }

    /// O trilho: o atual no meio e os vizinhos aparecendo nas bordas. Arrastar passa de uma opção a outra.
    private var palco: some View {
        GeometryReader { g in
            let largura = g.size.width * 0.72   // os vizinhos espiam nas bordas: dá para arrastar
            ScrollViewReader { rolar in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(slides, id: \.self) { s in
                            quadro(s).frame(width: largura, height: max(0, g.size.height - 36)).id(s)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, (g.size.width - largura) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
                .scrollPosition(id: $slide, anchor: .center)
                .scrollClipDisabled()
                .padding(.vertical, 18)
                .clipped()   // na largura da tela: ao voltar pela borda, os vizinhos saem junto
                .onAppear { DispatchQueue.main.async { rolar.scrollTo(atual, anchor: .center) } }
                // as páginas chegam depois e empurram o trilho: o que está na frente continua na frente
                .onChange(of: slides.count) { DispatchQueue.main.async { rolar.scrollTo(atual, anchor: .center) } }
            }
        }
    }

    private func quadro(_ s: Slide) -> some View {
        let naFrente = s == atual
        let tam = s.modo == .trecho ? LayoutCard(rawValue: s.i)!.tamanho : CGSize(width: 1080, height: 1920)
        return Group {
            if let img = imagem(s) {
                Image(uiImage: img).resizable().aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .opacity(s.modo == .trecho && desenhando ? 0.5 : 1)
            } else {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(hex: 0x26211a))
                    .aspectRatio(tam.width / tam.height, contentMode: .fit)
                    .overlay(ProgressView().tint(Self.creme.opacity(0.6)))
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 12, y: 8)
        .opacity(naFrente ? 1 : 0.4)
        .scaleEffect(naFrente ? 1 : 0.94)
        .animation(.easeOut(duration: 0.2), value: naFrente)
        .onTapGesture { if !naFrente { irPara(s) } }
        .accessibilityElement()
        .accessibilityLabel(s.modo == .trecho ? "Card \(LayoutCard(rawValue: s.i)!.nome): \(conteudo.trecho)"
                            : "\(s.modo.rawValue), página \(s.i + 1) de \(paginas[s.modo]?.count ?? 1)")
        .accessibilityAddTraits(.isImage)
    }

    /// As opções do que está na frente. A altura é sempre a mesma, para o card não pular ao trocar.
    private var opcoes: some View {
        ZStack {
            if modo == .trecho { opcoesDoTrecho.transition(.opacity) } else { sobreAsPaginas.transition(.opacity) }
        }
        .frame(height: 104)
        .animation(.easeInOut(duration: 0.2), value: modo)
    }

    private var opcoesDoTrecho: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(LayoutCard.allCases) { l in
                    Button { irPara(Slide(modo: .trecho, i: l.rawValue)) } label: {
                        Text(l.nome).font(Estilo.sans(13, .semibold))
                            .foregroundStyle(l.rawValue == layout ? Self.creme : Self.creme.opacity(0.55))
                            .padding(.horizontal, 14).frame(height: 34)
                            .background(Capsule().fill(Self.creme.opacity(l.rawValue == layout ? 0.16 : 0)))
                            .frame(height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(l.rawValue == layout ? .isSelected : [])
                }
            }
            HStack(spacing: 0) {
                if let v = versos, !v.vazio {
                    Button { withAnimation(.easeOut(duration: 0.28)) { escolhendo = true } } label: {
                        Label("Mudar trecho", systemImage: "text.quote").font(Estilo.sans(13, .semibold)).foregroundStyle(Self.creme)
                            .padding(.horizontal, 14).frame(height: 44)
                            .contentShape(Capsule()).modifier(VidroEscuro(forma: Capsule()))
                    }
                    .buttonStyle(Afunda())
                    .padding(.leading, 20)
                }
                if pedido.fotos.count > 1 { fileiraFotos }
            }
            .frame(height: 50)
        }
    }

    private var sobreAsPaginas: some View {
        let n = paginas[modo]?.count
        return VStack(spacing: 12) {
            if let n, n > 1 {
                HStack(spacing: 7) {
                    ForEach(0..<n, id: \.self) { i in
                        Circle().fill(Self.creme.opacity(i == atual.i ? 1 : 0.28)).frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
            }
            Text((modo == .todas ? "As leituras do dia, inteiras" : "A leitura inteira")
                 + (n.map { $0 > 1 ? ", em \($0) imagens" : ", em uma imagem" } ?? ""))
                .font(Estilo.sans(13)).foregroundStyle(Self.creme.opacity(0.65))
        }
    }

    private var fileiraFotos: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(pedido.fotos.enumerated()), id: \.element.id) { i, p in
                    Button { trocarFoto(i) } label: {
                        Group {
                            if let m = minis[p.id] { Image(uiImage: m).resizable().scaledToFill() }
                            else { Color(hex: 0x26211a) }
                        }
                        .frame(width: 42, height: 42).clipShape(Circle())
                        .padding(3)
                        .overlay(Circle().stroke(i == foto ? Self.creme : .clear, lineWidth: 2))
                        .opacity(i == foto ? 1 : 0.7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pintura: \(p.titulo)")
                    .accessibilityAddTraits(i == foto ? .isSelected : [])
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 1)
        }
        // "Só texto" não leva pintura
        .opacity(layout == LayoutCard.texto.rawValue ? 0.2 : 1)
        .allowsHitTesting(layout != LayoutCard.texto.rawValue)
        .accessibilityHidden(layout == LayoutCard.texto.rawValue)
        .animation(.easeInOut(duration: 0.2), value: layout)
    }

    private var acoes: some View {
        HStack(spacing: 0) {
            acao("WhatsApp", IconeWhatsApp()) { enviar(.whatsapp) }
            acao("Instagram", IconeInstagram()) { enviar(.instagram) }
            acao("Salvar", Image(systemName: "arrow.down.to.line").font(.system(size: 20, weight: .medium))) { enviar(.salvar) }
            acao("Mais", Image(systemName: "ellipsis").font(.system(size: 20, weight: .semibold))) { enviar(.mais) }
        }
        .padding(.horizontal, 16)
        .opacity(pronto ? 1 : 0.4)
        .disabled(!pronto)
        .animation(.easeInOut(duration: 0.2), value: pronto)
    }

    private func acao<I: View>(_ nome: String, _ icone: I, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(spacing: 7) {
                icone.foregroundStyle(Self.creme).frame(width: 27, height: 27)
                    .frame(width: 58, height: 58)
                    .contentShape(Circle()).modifier(VidroEscuro(forma: Circle()))
                Text(nome).font(Estilo.sans(12, .medium)).foregroundStyle(Self.creme.opacity(0.8))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(Afunda())
        .accessibilityLabel(nome)
    }

    /// O recado curto ("Imagem salva nas Fotos."), por cima das opções, sem ocupar lugar fixo.
    private var mensagem: some View {
        Text(aviso).font(Estilo.sans(14, .medium)).foregroundStyle(Color(hex: 0x1c1812))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.vertical, 11)
            .background(Capsule().fill(Self.creme).shadow(color: .black.opacity(0.4), radius: 12, y: 4))
            .padding(.horizontal, 24)
            .opacity(avisoVisivel ? 1 : 0).offset(y: avisoVisivel ? 0 : 10)
            .animation(.snappy(duration: 0.28), value: avisoVisivel)
            .allowsHitTesting(false)
            .accessibilityHidden(!avisoVisivel)
    }

    // MARK: Desenho

    private func preparar() async {
        if let l = pedido.leitura {
            let v = Versos(leitura: l, referencia: pedido.conteudo.referencia, completa: l.referencia)
            if !v.vazio {
                versos = v
                if !conteudo.trecho.isEmpty, let s = v.achar(conteudo.trecho) {
                    sel = s
                    // o card mostra só esses versículos: a referência é a deles, não a da leitura inteira
                    if !pedido.noTrecho { conteudo.referencia = v.referencia(s.0, s.1) }
                } else if conteudo.trecho.isEmpty {
                    let s = v.efetivo(0, 0)
                    sel = s
                    conteudo.trecho = v.texto(s.0, s.1)
                    conteudo.referencia = v.referencia(s.0, s.1)
                }
            }
        }
        if comPaginas { await prepararPaginas(modo) }
        if UserDefaults.standard.bool(forKey: "escolherTrecho"), versos != nil { escolhendo = true }   // depuração
        if let p = pedido.fotos.first { arte = await Servidor.compartilhado.imagem(p.caminho) }
        await desenharCards()
        if let a = UserDefaults.standard.string(forKey: "acaoCard") {   // depuração: -acaoCard mais|salvar|instagram
            try? await Task.sleep(for: .milliseconds(600))
            enviar(a == "salvar" ? .salvar : a == "instagram" ? .instagram : .mais)
        }
        // os vizinhos do trilho já ficam desenhados para quando a pessoa arrastar
        if comPaginas { await prepararPaginas(.leitura); await prepararPaginas(.todas) }
        for p in pedido.fotos {
            if let m = await Servidor.compartilhado.imagem(p.mini) { minis[p.id] = m }
        }
    }

    private func desenharCards() async {
        geracao += 1
        let vez = geracao
        let c = conteudo, a = arte
        desenhando = true
        let novos = await Task.detached(priority: .userInitiated) {
            Dictionary(uniqueKeysWithValues: LayoutCard.allCases.map { ($0.rawValue, Cards.card($0, c, arte: a)) })
        }.value
        if vez == geracao { cards = novos; desenhando = false }
    }

    private func prepararPaginas(_ m: Modo) async {
        guard m != .trecho, paginas[m] == nil, let dia = pedido.dia else { return }
        let ref = m == .leitura ? pedido.leitura?.referencia : nil
        let pintura = await Servidor.compartilhado.imagem("assets/img/cards/trigo-colina.webp")
        let ps = await Task.detached(priority: .userInitiated) { PaginasDoDia.paginas(dia, referencia: ref, pintura: pintura) }.value
        if paginas[m] == nil { paginas[m] = ps }
    }

    private func trocarFoto(_ i: Int) {
        foto = i
        let p = pedido.fotos[i]
        Task {
            desenhando = true
            arte = await Servidor.compartilhado.imagem(p.caminho)
            guard foto == i else { return }
            await desenharCards()
        }
    }

    private func escolher(_ a: Int, _ b: Int, exato: Bool = false) {
        guard let v = versos else { return }
        let s = exato ? (a, b) : v.efetivo(a, v.unidades[a].n == "R." ? a : b)
        let t = v.texto(s.0, s.1)
        sel = s
        guard t.count <= Versos.maximo else { return }
        conteudo.trecho = t
        conteudo.referencia = v.referencia(s.0, s.1)
        Task { await desenharCards() }
    }

    // MARK: Enviar

    enum Destino { case whatsapp, instagram, salvar, mais }

    private var link: URL { URL(string: "https://\(Cards.site)/\(conteudo.dt)/")! }

    /// As imagens do modo atual, como arquivos com nome (é o nome que aparece no WhatsApp e nas Fotos).
    private func arquivos() -> [URL] {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("cards", isDirectory: true)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        if modo == .trecho {
            guard let img = cards[layout], let png = img.pngData() else { return [] }
            let u = pasta.appendingPathComponent("liturgia-\(conteudo.dt)-\(LayoutCard(rawValue: layout)!.arquivo).png")
            try? png.write(to: u)
            return [u]
        }
        return (paginas[modo] ?? []).enumerated().compactMap { i, img in
            guard let j = img.jpegData(compressionQuality: 0.9) else { return nil }
            let u = pasta.appendingPathComponent("liturgia-\(conteudo.dt)-\(modo == .todas ? "leituras" : "leitura")-\(i + 1).jpg")
            try? j.write(to: u)
            return u
        }
    }

    private func enviar(_ destino: Destino) {
        let texto = "“\(conteudo.trecho)” (\(conteudo.referencia))\n\(link.absoluteString)"
        switch destino {
        case .whatsapp where modo == .trecho:
            // como no site: o trecho e o link (a prévia do link mostra a imagem do dia)
            let q = texto.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let app = URL(string: "whatsapp://send?text=\(q)")!
            UIApplication.shared.open(app) { ok in
                if !ok, let web = URL(string: "https://wa.me/?text=\(q)") { UIApplication.shared.open(web) }
            }
        case .whatsapp:
            avisar("Escolha o WhatsApp na lista.")
            Folha.apresentar(arquivos())
        case .instagram:
            avisar(modo == .trecho ? "Escolha o Instagram e depois “Stories” ou “Feed”." : "Escolha o Instagram na lista.")
            Folha.apresentar(arquivos())
        case .salvar:
            salvarNasFotos()
        case .mais:
            Folha.apresentar(arquivos() as [Any] + [modo == .trecho ? texto : "Liturgia Diária · \(link.absoluteString)"])
        }
    }

    private func salvarNasFotos() {
        let urls = arquivos()
        guard !urls.isEmpty else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { estado in
            guard estado == .authorized || estado == .limited else {
                Task { @MainActor in avisar("Permita o acesso às Fotos nos Ajustes para salvar.") }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                for u in urls { PHAssetCreationRequest.creationRequestForAssetFromImage(atFileURL: u) }
            }) { ok, _ in
                Task { @MainActor in
                    avisar(ok ? (urls.count > 1 ? "\(urls.count) imagens salvas nas Fotos." : "Imagem salva nas Fotos.") : "Não foi possível salvar.")
                    if ok { UINotificationFeedbackGenerator().notificationOccurred(.success) }
                }
            }
        }
    }

    private func avisar(_ m: String) {
        aviso = m
        avisoVisivel = true
        let agora = m
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { if aviso == agora { avisoVisivel = false } }
    }
}

/// A folha de compartilhar do sistema, por cima do que estiver aberto.
enum Folha {
    @MainActor static func apresentar(_ itens: [Any]) {
        guard !itens.isEmpty,
              let cena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              var topo = cena.keyWindow?.rootViewController else { return }
        while let p = topo.presentedViewController { topo = p }
        let vc = UIActivityViewController(activityItems: itens, applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = topo.view
        topo.present(vc, animated: true)
    }
}

// MARK: Escolher o trecho

/// A leitura em versículos: tocar escolhe um; segurar e arrastar (ou segurar e tocar no último) escolhe vários.
struct EscolherVersos: View {
    let versos: Versos
    @State var sel: (Int, Int)?
    let cor: String
    var escolher: (Int, Int, Bool) -> Void   // (início, fim, exato)
    var pronto: () -> Void
    @State private var quadros: [Int: CGRect] = [:]
    @State private var desce: CGFloat = 0     // o painel descendo com o dedo

    private var marcados: (Int, Int)? { sel }
    private var textoSel: String { sel.map { versos.texto($0.0, $0.1) } ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(CompartilharView.creme.opacity(0.3)).frame(width: 36, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 8)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Escolha o trecho").font(Estilo.titulo(24)).foregroundStyle(Estilo.tinta)
                    Text("Toque num versículo; use + e − para aumentar ou diminuir o trecho")
                        .font(Estilo.sans(12.5)).foregroundStyle(Estilo.suave)
                }
                Spacer()
                botaoPronto.padding(.top, 2)
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 12)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .onChanged { desce = max(0, $0.translation.height) }
                .onEnded { v in
                    if v.translation.height > 110 || v.predictedEndTranslation.height > 260 { pronto() }
                    else { withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { desce = 0 } }
                })
            ScrollViewReader { rolar in
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(versos.unidades) { u in
                            if let s = sel, u.id == min(s.0, s.1), podeAjustar { pontas(acima: true) }
                            linha(u).id(u.id)
                            if let s = sel, u.id == max(s.0, s.1), podeAjustar { pontas(acima: false) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                    .coordinateSpace(name: "versos")
                    .onPreferenceChange(QuadrosVersos.self) { quadros = $0 }
                }
                .onAppear { if let s = sel { rolar.scrollTo(s.0, anchor: .center) } }
            }
            let longo = textoSel.count > Versos.maximo
            let fim = sel.map { versos.unidades[max($0.0, $0.1)].texto } ?? ""
            let cortada = !fim.isEmpty && fim.range(of: #"[.!?…]["”'»]?$"#, options: .regularExpression) == nil
            Text(textoSel.isEmpty ? "" : longo ? "Longo demais para o card: \(textoSel.count)/\(Versos.maximo) letras"
                 : cortada ? "O trecho termina no meio da frase · \(textoSel.count)/\(Versos.maximo)" : "\(textoSel.count)/\(Versos.maximo) letras")
                .font(Estilo.sans(12, longo ? .semibold : .regular))
                .foregroundStyle(longo ? Estilo.vermelho : Estilo.suave)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .background(Color(hex: 0x241f18))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous))
        .offset(y: desce)
    }

    private func linha(_ u: Versos.Unidade) -> some View {
        let marcado = (marcados.map { u.id >= min($0.0, $0.1) && u.id <= max($0.0, $0.1) } ?? false)
        return HStack(alignment: .center, spacing: 6) {
            (Text(u.n + "\u{2009}").font(Estilo.leitura(11)).foregroundColor(Estilo.vermelho).baselineOffset(5)
             + Text(u.texto).font(u.n == "R." ? Estilo.leituraItalico(16) : Estilo.leitura(16)).foregroundColor(Estilo.tinta.opacity(0.78)))
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.snappy(duration: 0.28)) { aplicar(u.id, u.id) }; UISelectionFeedbackGenerator().selectionChanged() }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(marcado ? Estilo.vermelho.opacity(0.16) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(marcado ? Estilo.vermelho.opacity(0.4) : .clear, lineWidth: 1))
        .animation(.easeOut(duration: 0.15), value: marcado)
        .background(GeometryReader { g in Color.clear.preference(key: QuadrosVersos.self, value: [u.id: g.frame(in: .named("versos"))]) })
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(marcado ? .isSelected : [])
    }

    @ViewBuilder private var botaoPronto: some View {
        if #available(iOS 26, *) {
            Button("Pronto") { pronto() }.font(.system(size: 16, weight: .semibold))
                .buttonStyle(.glassProminent).tint(Color(hex: 0xcb2e2e))
        } else {
            Button("Pronto") { pronto() }.font(.system(size: 16, weight: .semibold))
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(Color(hex: 0xcb2e2e))
        }
    }

    private var podeAjustar: Bool { sel.map { versos.unidades[$0.0].n != "R." } ?? false }

    /// Um par "− / +" em cada ponta do trecho, em vidro como os controles do iOS: em cima mexe no
    /// começo, embaixo mexe no fim.
    private func pontas(acima: Bool) -> some View {
        let (a, b) = (min(sel!.0, sel!.1), max(sel!.0, sel!.1))
        let primeiro = versos.unidades.first?.n == "R." ? 1 : 0
        let podeMais = acima ? a > primeiro : b < versos.unidades.count - 1
        let podeMenos = a != b
        let par = HStack(spacing: 0) {
            botaoPonta("minus", ativo: podeMenos, rotulo: acima ? "Tirar o primeiro versículo" : "Tirar o último versículo") {
                acima ? ajustar(a + 1, b) : ajustar(a, b - 1)
            }
            Capsule().fill(.secondary.opacity(0.35)).frame(width: 1, height: 16)
            botaoPonta("plus", ativo: podeMais, rotulo: acima ? "Acrescentar o versículo anterior" : "Acrescentar o versículo seguinte") {
                acima ? ajustar(a - 1, b) : ajustar(a, b + 1)
            }
        }
        return par.modifier(VidroEscuro(forma: Capsule()))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
    }

    private func botaoPonta(_ icone: String, ativo: Bool, rotulo: String, acao: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy(duration: 0.28)) { acao() } } label: {
            Image(systemName: icone).font(.system(size: 17, weight: .semibold))
                .foregroundStyle(ativo ? Estilo.vermelho : CompartilharView.creme.opacity(0.25))
                .frame(width: 56, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!ativo)
        .sensoryFeedback(.selection, trigger: sel.map { "\($0.0)-\($0.1)" } ?? "")
        .accessibilityLabel(rotulo)
    }

    /// Toque no texto: escolhe o versículo (completando a frase, como no site).
    private func aplicar(_ a: Int, _ b: Int) {
        let s = versos.efetivo(a, versos.unidades[a].n == "R." ? a : b)
        sel = s
        escolher(s.0, s.1, true)
    }

    /// + e −: exatamente o que a pessoa pediu.
    private func ajustar(_ a: Int, _ b: Int) {
        sel = (a, b)
        escolher(a, b, true)
    }
}

struct QuadrosVersos: PreferenceKey {
    static let defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) { value.merge(nextValue()) { $1 } }
}

/// O vidro dos botões nas telas escuras: o da Apple no iOS 26; antes, uma película clara.
struct VidroEscuro<S: Shape>: ViewModifier {
    let forma: S
    func body(content: Content) -> some View {
        if #available(iOS 26, *) { content.glassEffect(.regular.interactive(), in: forma) }
        else { content.background(forma.fill(Color.white.opacity(0.12))) }
    }
}

// MARK: Ícones das ações (compartilhar.mjs → ICONE, traço 1.7 em 24×24)

struct IconeWhatsApp: View {
    var body: some View {
        GeometryReader { g in
            let s = g.size.width / 24
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: 2.9 * s, y: 21.1 * s))
                    p.addLine(to: CGPoint(x: 4.27 * s, y: 16.61 * s))
                    p.addRelativeArc(center: CGPoint(x: 12 * s, y: 12 * s), radius: 9 * s,
                                     startAngle: .degrees(149.2), delta: .degrees(328.8))
                    p.closeSubpath()
                }
                .stroke(style: StrokeStyle(lineWidth: 1.7 * s, lineCap: .round, lineJoin: .round))
                // telefone cheio: só com o contorno ele sumia dentro do balão
                Image(systemName: "phone.fill").font(.system(size: 10.5 * s, weight: .regular))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct IconeInstagram: View {
    var body: some View {
        GeometryReader { g in
            let s = g.size.width / 24
            ZStack {
                RoundedRectangle(cornerRadius: 4.8 * s).stroke(lineWidth: 1.7 * s)
                    .frame(width: 17 * s, height: 17 * s)
                Circle().stroke(lineWidth: 1.7 * s).frame(width: 7.8 * s, height: 7.8 * s)
                Circle().frame(width: 1.9 * s, height: 1.9 * s).position(x: 17.2 * s, y: 6.8 * s)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// O ícone de compartilhar das leituras (.lp-compartilhar): caixa aberta com a seta para cima.
struct IconeCompartilhar: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        var c = Path()
        c.move(to: p(12, 14)); c.addLine(to: p(12, 3.5))
        c.move(to: p(8, 7.5)); c.addLine(to: p(12, 3.5)); c.addLine(to: p(16, 7.5))
        c.move(to: p(8.5, 10.5)); c.addLine(to: p(7, 10.5))
        c.addQuadCurve(to: p(5, 12.5), control: p(5, 10.5))
        c.addLine(to: p(5, 19)); c.addQuadCurve(to: p(7, 21), control: p(5, 21))
        c.addLine(to: p(17, 21)); c.addQuadCurve(to: p(19, 19), control: p(19, 21))
        c.addLine(to: p(19, 12.5)); c.addQuadCurve(to: p(17, 10.5), control: p(19, 10.5))
        c.addLine(to: p(15.5, 10.5))
        return c
    }
}
