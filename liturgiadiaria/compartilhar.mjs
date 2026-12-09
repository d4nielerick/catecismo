/**
 * compartilhar.mjs — janela de compartilhar de uma leitura, com três modos (abas no alto):
 *   · Esta leitura — a leitura inteira em página(s) 1080×1920 (imagem-do-dia.mjs);
 *   · Todas as leituras — o dia inteiro, com a data e a celebração na 1ª página;
 *   · Trecho — o card de um trecho, com as pinturas (os layouts abaixo).
 *
 * O trecho vem pronto de data/liturgia-trechos/AAAA-MM-DD.json (escolhido fora do site, como o
 * resumo); aqui só se desenha, num <canvas>, em alguns layouts fixos. No celular troca-se o
 * layout arrastando para o lado; no desktop, pelas setas. Nada sai do aparelho além do que a
 * pessoa mesma compartilha.
 */

import { COR_FUNDO, COR_CALENDARIO, cabecalhoDoDia, VERSO } from '/liturgiadiaria/render.mjs';
import { paginas } from '/liturgiadiaria/imagem-do-dia.mjs';
import { evento } from '/liturgiadiaria/metricas.mjs';

// o endereço que as pessoas veem: no card e no link compartilhado. O subdomínio redireciona (301)
// para santadoutrina.com/liturgiadiaria/<o mesmo caminho>, que continua sendo o canonical
const SITE_CARD = 'liturgia.santadoutrina.com';
const SITE = SITE_CARD;
const TITULO = "'Times New Roman', Times, Georgia, serif";
const LEITURA = "'Inria Card', Georgia, serif";
const VERMELHO = '#cb2e2e';

// Tons da imagem provisória por cor litúrgica: [escuro, médio, luz]
const TONS = {
  branco: ['#3a2a12', '#8a6424', '#f3d58c'],
  verde: ['#12261a', '#2f5a3a', '#cfe0b4'],
  roxo: ['#1d1428', '#4a3266', '#d9c6ec'],
  vermelho: ['#2a0e0c', '#7a2420', '#f2b9a2'],
  rosa: ['#2e1520', '#8a4a62', '#f3cad6'],
  preto: ['#141312', '#3a3632', '#cfc8bf'],
};

// ── Fontes ───────────────────────────────────────────────────────────────────
let fontes = null;
function carregarFontes() {
  if (!fontes) {
    const lista = [
      new FontFace('Inria Card', 'url(/assets/fonts/inria-serif-400.woff2)', { weight: '400' }),
      new FontFace('Inria Card', 'url(/assets/fonts/inria-serif-400-italic.woff2)', { weight: '400', style: 'italic' }),
      new FontFace('Inria Card', 'url(/assets/fonts/inria-serif-700.woff2)', { weight: '700' }),
    ];
    fontes = Promise.all(lista.map(f => f.load().then(ff => document.fonts.add(ff)).catch(() => {})));
  }
  return fontes;
}

// ── Imagens (mesma origem: o canvas não fica "sujo" e pode virar PNG) ──────
const imagens = {};
let imagensProntas = null;
function carregarImagens() {
  const uma = (nome, src) => new Promise(ok => {
    const img = new Image();
    img.onload = () => { imagens[nome] = img; ok(); };
    img.onerror = () => ok();
    img.src = src;
  });
  imagensProntas ??= Promise.all([
    uma('faixa', '/assets/img/liturgia-faixa.webp'),
  ]);
  return imagensProntas;
}

/** O L com a ponta direita do traço exatamente em xDireita (o desenho vai de ~15 a ~86,5 na caixa). */
const logoPelaDireita = (ctx, xDireita, y, tamanho, cor) => logo(ctx, xDireita - tamanho * 0.865, y, tamanho, cor);

/** O L do ícone, vetorizado (o mesmo traço do preloader, lido do próprio HTML), na cor pedida. */
let caminhoL;
function logo(ctx, x, y, tamanho, cor) {
  caminhoL ??= (() => {
    const d = document.querySelector('.lp-preloader-letra')?.getAttribute('d');
    return d ? new Path2D(d) : null;
  })();
  if (!caminhoL) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(tamanho / 100, tamanho / 100);
  ctx.fillStyle = cor;
  ctx.fill(caminhoL, 'evenodd');
  ctx.restore();
}

// ── Texto ────────────────────────────────────────────────────────────────────
function quebrar(ctx, texto, largura) {
  const linhas = [];
  let linha = '';
  for (const p of texto.split(/\s+/)) {
    const teste = linha ? `${linha} ${p}` : p;
    if (linha && ctx.measureText(teste).width > largura) { linhas.push(linha); linha = p; }
    else linha = teste;
  }
  if (linha) linhas.push(linha);
  return linhas;
}

/** Maior corpo (entre max e min) em que o texto cabe na caixa; abaixo do mínimo, corta com "…". */
function encaixar(ctx, texto, { fonte, largura, altura, max, min, entrelinha = 1.4 }) {
  for (let t = max; t >= min; t -= 2) {
    ctx.font = fonte(t);
    const linhas = quebrar(ctx, texto, largura);
    if (linhas.length * t * entrelinha <= altura) return { linhas, t, lh: t * entrelinha };
  }
  ctx.font = fonte(min);
  const cabem = Math.max(1, Math.floor(altura / (min * entrelinha)));
  const linhas = quebrar(ctx, texto, largura).slice(0, cabem);
  linhas[linhas.length - 1] = linhas.at(-1).replace(/[\s,.;:!?]*\S*$/, '…');
  return { linhas, t: min, lh: min * entrelinha };
}

// ── Fundos ───────────────────────────────────────────────────────────────────
function ruido(ctx, x, y, w, h, forca) {
  const img = ctx.getImageData(x, y, w, h);
  const d = img.data;
  for (let i = 0; i < d.length; i += 4) {
    const n = (Math.random() - 0.5) * forca;
    d[i] += n; d[i + 1] += n; d[i + 2] += n;
  }
  ctx.putImageData(img, x, y);
}

function papel(ctx, x, y, w, h, cor) {
  ctx.fillStyle = cor;
  ctx.fillRect(x, y, w, h);
  const g = ctx.createRadialGradient(x + w / 2, y + h * 0.4, 0, x + w / 2, y + h * 0.4, Math.max(w, h) * 0.8);
  g.addColorStop(0, 'rgba(255,255,255,0.18)');
  g.addColorStop(1, 'rgba(90,60,20,0.10)');
  ctx.fillStyle = g;
  ctx.fillRect(x, y, w, h);
  ruido(ctx, x, y, w, h, 14);
}

/** Imagem provisória: luz dourada atrás de uma cruz. Sai quando o acervo de imagens existir. */
function arte(ctx, x, y, w, h, cor) {
  // pintura do acervo, recortada para cobrir a área (como object-fit: cover)
  const img = imagens.arte;
  if (img) {
    const e = Math.max(w / img.width, h / img.height);
    const sw = w / e, sh = h / e;
    ctx.drawImage(img, (img.width - sw) / 2, (img.height - sh) * 0.4, sw, sh, x, y, w, h);
    return;
  }
  const [escuro, medio, luz] = TONS[cor] || TONS.branco;
  ctx.save();
  ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip();
  const fundo = ctx.createLinearGradient(x, y, x, y + h);
  fundo.addColorStop(0, escuro); fundo.addColorStop(0.55, medio); fundo.addColorStop(1, escuro);
  ctx.fillStyle = fundo; ctx.fillRect(x, y, w, h);

  const cx = x + w / 2, cy = y + h * 0.42;
  const halo = ctx.createRadialGradient(cx, cy, 0, cx, cy, Math.max(w, h) * 0.6);
  halo.addColorStop(0, luz); halo.addColorStop(0.25, `${luz}aa`); halo.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = halo; ctx.fillRect(x, y, w, h);

  ctx.strokeStyle = `${luz}33`; ctx.lineWidth = 3;
  for (let i = 0; i < 36; i++) {
    const a = (i / 36) * Math.PI * 2;
    ctx.beginPath(); ctx.moveTo(cx, cy);
    ctx.lineTo(cx + Math.cos(a) * w * 1.2, cy + Math.sin(a) * w * 1.2); ctx.stroke();
  }

  const s = Math.min(w, h) * 0.5;
  ctx.fillStyle = escuro;
  ctx.shadowColor = 'rgba(0,0,0,0.45)'; ctx.shadowBlur = 40;
  ctx.fillRect(cx - s * 0.05, cy - s * 0.55, s * 0.1, s * 1.25);
  ctx.fillRect(cx - s * 0.32, cy - s * 0.3, s * 0.64, s * 0.1);
  ctx.restore();
  ruido(ctx, x, y, w, h, 22);
}

// ── Layouts ──────────────────────────────────────────────────────────────────
const maiuscula = s => s.charAt(0).toUpperCase() + s.slice(1);

/** O ornamento floral das laterais da página, em vermelho (o claro da arte vira cor). */
function faixa(ctx, x, y, w, h) {
  const img = imagens.faixa;
  if (!img) return;
  const tmp = document.createElement('canvas');
  tmp.width = w; tmp.height = h;
  const t = tmp.getContext('2d');
  const ih = img.height * (w / img.width);
  for (let yy = 0; yy < h; yy += ih) t.drawImage(img, 0, yy, w, ih);
  const d = t.getImageData(0, 0, w, h);
  const [r, g, b] = [0xcb, 0x2e, 0x2e];
  for (let i = 0; i < d.data.length; i += 4) {
    const lum = (d.data[i] * 0.3 + d.data[i + 1] * 0.59 + d.data[i + 2] * 0.11);
    d.data[i] = r; d.data[i + 1] = g; d.data[i + 2] = b; d.data[i + 3] = lum;
  }
  t.putImageData(d, 0, 0);
  ctx.drawImage(tmp, x, y);
}

function soTexto(ctx, W, H, c) {
  papel(ctx, 0, 0, W, H, COR_FUNDO[c.cor] || '#faf7ee');
  const fw = 110;
  faixa(ctx, 0, 0, fw, H);
  logoPelaDireita(ctx, W - 90, 50, 110, VERMELHO);   // alinhado com o endereço do rodapé

  const m = fw + 90, largura = W - m - 90;
  const letra = c.trecho.charAt(0);
  const resto = c.trecho.slice(1);
  const LINHAS_CAP = 3;
  const ALTURA_MAIUSC = 0.662;   // Times: altura da maiúscula / corpo
  const MAIUSC_TEXTO = 0.68;     // Inria: idem

  // Maior corpo em que tudo cabe; a capitular ocupa as 3 primeiras linhas, do topo da
  // maiúscula da 1ª linha à linha de base da 3ª, como na página.
  let plano = null;
  for (let t = 68; t >= 38; t -= 2) {
    const lh = t * 1.38;
    const F = ((LINHAS_CAP - 1) * lh + MAIUSC_TEXTO * t) / ALTURA_MAIUSC;
    ctx.font = `400 ${F}px ${TITULO}`;
    const recuo = ctx.measureText(letra).width + t * 0.35;
    ctx.font = `400 ${t}px ${LEITURA}`;
    const linhas = [];
    let linha = '';
    for (const p of resto.split(/\s+/)) {
      const lim = linhas.length < LINHAS_CAP ? largura - recuo : largura;
      const teste = linha ? `${linha} ${p}` : p;
      if (linha && ctx.measureText(teste).width > lim) { linhas.push(linha); linha = p; } else linha = teste;
    }
    if (linha) linhas.push(linha);
    const n = Math.max(linhas.length, LINHAS_CAP);
    plano = { t, lh, F, recuo, linhas, altura: t + (n - 1) * lh };
    if (plano.altura <= H - 680) break;
  }
  const { t, lh, F, recuo, linhas } = plano;
  const bloco = plano.altura + 170;
  const topo = Math.max(250, (H - bloco) / 2 - 30);   // topo da 1ª linha
  const base0 = topo + t;

  ctx.textAlign = 'left';
  ctx.fillStyle = 'rgba(0,0,0,0.5)'; ctx.font = `600 30px ${LEITURA}`;
  ctx.fillText(c.rotulo.toUpperCase(), m, topo - 56);

  ctx.fillStyle = VERMELHO; ctx.font = `400 ${F}px ${TITULO}`;
  ctx.fillText(letra, m - F * 0.02, base0 + (LINHAS_CAP - 1) * lh);

  ctx.fillStyle = '#1c1812'; ctx.font = `400 ${t}px ${LEITURA}`;
  linhas.forEach((l, i) => ctx.fillText(l, i < LINHAS_CAP ? m + recuo : m, base0 + i * lh));
  const fim = topo + plano.altura;

  ctx.font = `italic 42px ${LEITURA}`; ctx.fillStyle = 'rgba(0,0,0,0.62)';
  ctx.fillText(c.referencia, m, fim + 100);

  rodape(ctx, W, H - 80, m, c, '#1c1812', 90);
}

/** Rodapé dos cards: a data curta ("23/set") em vermelho no canto de baixo à esquerda e o endereço
 *  no outro canto, na mesma linha de base. (O nome da celebração fica fora do card por enquanto.) */
function rodape(ctx, W, y, m, c, tinta, mDir = m) {
  ctx.textAlign = 'left';
  ctx.fillStyle = VERMELHO; ctx.font = `italic 400 50px ${TITULO}`;
  ctx.fillText(c.dataCurta, m, y);
  ctx.fillStyle = tinta; ctx.globalAlpha = 0.72; ctx.font = `400 27px ${LEITURA}`;
  espacadoDir(ctx, SITE_CARD, W - mDir, y, 1.5);
  ctx.globalAlpha = 1;
}

/** Linha justificada: distribui a sobra entre os espaços (a última linha fica alinhada à esquerda). */
function justificar(ctx, linha, x, y, largura, ultima) {
  const palavras = linha.split(' ');
  if (ultima || palavras.length < 2) { ctx.textAlign = 'left'; ctx.fillText(linha, x, y); return; }
  const soma = palavras.reduce((t, p) => t + ctx.measureText(p).width, 0);
  const espaco = (largura - soma) / (palavras.length - 1);
  let cx = x;
  ctx.textAlign = 'left';
  for (const p of palavras) { ctx.fillText(p, cx, y); cx += ctx.measureText(p).width + espaco; }
}

/** Metade de cima imagem, embaixo papel claro: rótulo espaçado, texto justificado e um
 *  rodapé em duas colunas (rótulos à esquerda, valores à direita), com o L no canto. */
function editorial(ctx, W, H, c) {
  const alto = H > 1600;   // stories; senão, feed
  const corte = Math.round(H * (alto ? 0.48 : 0.38));
  const yTitulo = corte + (alto ? 250 : 150);
  const yRodape = H - (alto ? 130 : 105);   // linha de base do rodapé (data e endereço)
  arte(ctx, 0, 0, W, corte, c.cor);
  papel(ctx, 0, corte, W, H - corte, '#ece6da');
  const m = 110, tinta = '#2a2620';

  logoPelaDireita(ctx, W - m, corte + (alto ? 60 : 30), alto ? 108 : 92, tinta);

  // título da leitura e, ao lado, a passagem (a fonte encolhe se a referência for longa)
  ctx.fillStyle = tinta;
  const titulo = c.rotulo.toUpperCase();
  const passagem = `·  ${c.referencia.toUpperCase()}`;
  let corpo = 36;
  const largura = () => larguraEspacada(ctx, titulo, 7) + 14 + larguraEspacada(ctx, passagem, 5);
  do { ctx.font = `400 ${corpo}px ${LEITURA}`; } while (largura() > W - 2 * m && --corpo > 22);
  espacadoEsq(ctx, titulo, m, yTitulo, 7);
  ctx.globalAlpha = 0.55;
  espacadoEsq(ctx, passagem, m + larguraEspacada(ctx, titulo, 7) + 14, yTitulo, 5);
  ctx.globalAlpha = 1;

  const topo = yTitulo + 56;
  const caixa = encaixar(ctx, c.aspas ? `“${c.trecho}”` : c.trecho, {
    fonte: t => `400 ${t}px ${LEITURA}`, largura: W - 2 * m, altura: yRodape - 110 - topo, max: alto ? 64 : 56, min: 34, entrelinha: alto ? 1.6 : 1.5,
  });
  ctx.fillStyle = tinta;
  caixa.linhas.forEach((l, i) => justificar(ctx, l, m, topo + caixa.t + i * caixa.lh, W - 2 * m, i === caixa.linhas.length - 1));

  rodape(ctx, W, yRodape, m, c, tinta);
}

function espacadoEsq(ctx, texto, x, y, espaco) {
  ctx.textAlign = 'left';
  for (const ch of texto) { ctx.fillText(ch, x, y); x += ctx.measureText(ch).width + espaco; }
}

const larguraEspacada = (ctx, texto, espaco) =>
  [...texto].reduce((t, ch) => t + ctx.measureText(ch).width + espaco, -espaco);

function espacadoDir(ctx, texto, x, y, espaco) {
  espacadoEsq(ctx, texto, x - larguraEspacada(ctx, texto, espaco), y, espaco);
}

export const LAYOUTS = [
  { id: 'editorial-feed', nome: 'Feed', w: 1080, h: 1350, desenhar: editorial },
  { id: 'editorial-stories', nome: 'Stories', w: 1080, h: 1920, desenhar: editorial },
  { id: 'texto', nome: 'Só texto', w: 1080, h: 1350, desenhar: soTexto },
];

// ── Ícones ───────────────────────────────────────────────────────────────────
const TRACO = 'viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"';
const ICONE = {
  // balão com o fone, em traço fino (a marca redesenhada no estilo dos outros ícones)
  whatsapp: `<svg ${TRACO}><path d="M3.6 20.4l1.2-4.1A8.4 8.4 0 1 1 8 19.5z"/><path d="M9.2 8.1c.3-.4.8-.4 1 0l.8 1.7c.1.3 0 .6-.2.8l-.5.5c.6 1.2 1.5 2.1 2.7 2.7l.5-.5c.2-.2.5-.3.8-.2l1.7.8c.4.2.4.7 0 1-.9.9-2 1.1-3.3.4a8.6 8.6 0 0 1-3.9-3.9c-.7-1.3-.5-2.4.4-3.3z"/></svg>`,
  instagram: `<svg ${TRACO}><rect x="3.5" y="3.5" width="17" height="17" rx="4.8"/><circle cx="12" cy="12" r="3.9"/><circle cx="17.2" cy="6.8" r="0.5" fill="currentColor"/></svg>`,
  salvar: `<svg ${TRACO}><path d="M12 4.5v10M7.8 10.6 12 14.8l4.2-4.2M5 19.5h14"/></svg>`,
};

// ── Janela ───────────────────────────────────────────────────────────────────
// Os cards são desenhados em canvas de tamanho real fora da tela (é deles que sai o arquivo);
// na janela aparece só uma imagem reduzida de cada um, leve de arrastar no celular.
let dlg = null;
let atual = 0;
let conteudo = null;
let modo = 'trecho';               // 'leitura' | 'todas' | 'trecho'
let paginasDoModo = [];            // canvases das páginas no modo leitura/todas
const cachePaginas = {};
const MODOS = [['leitura', 'Esta leitura'], ['todas', 'Todas as leituras'], ['trecho', 'Trecho']];
const telas = LAYOUTS.map(l => Object.assign(document.createElement('canvas'), { width: l.w, height: l.h }));
const TOQUE = matchMedia('(pointer: coarse)');
const REDUZIDO = matchMedia('(prefers-reduced-motion: reduce)');

function montarJanela() {
  dlg = document.createElement('dialog');
  dlg.className = 'lp-card';
  dlg.setAttribute('aria-label', 'Compartilhar trecho');
  dlg.dataset.lenisPrevent = '';
  dlg.innerHTML = `
    <div class="lp-card-caixa">
      <header class="lp-card-topo">
        <p class="lp-card-titulo">Compartilhar trecho</p>
        <button class="lp-card-fechar" type="button" aria-label="Fechar"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/></svg></button>
      </header>
      <nav class="lp-card-modos" aria-label="O que compartilhar">${MODOS.map(([id, nome]) => `<button type="button" data-modo="${id}">${nome}</button>`).join('')}</nav>
      <nav class="lp-card-abas" aria-label="Layout">${LAYOUTS.map((l, i) => `<button type="button" data-i="${i}">${l.nome}</button>`).join('')}</nav>
      <div class="lp-card-palco">
        <button class="lp-card-seta lp-card-ant" type="button" aria-label="Layout anterior"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M14.5 5.5 8 12l6.5 6.5"/></svg></button>
        <div class="lp-card-trilho"></div>
        <button class="lp-card-seta lp-card-prox" type="button" aria-label="Próximo layout"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9.5 5.5 16 12l-6.5 6.5"/></svg></button>
      </div>
      <div class="lp-card-fotos" aria-label="Pintura do card"></div>
      <button type="button" class="lp-card-escolher" hidden>Escolher outro trecho</button>
      <section class="lp-card-versos" aria-label="Escolher o trecho" hidden>
        <header>
          <div><p class="lp-card-versos-titulo">Escolha o trecho</p><p class="lp-card-versos-dica"><span>Toque para pegar a frase inteira. Segure e arraste para marcar só as palavras que quiser.</span><span>Arraste até a última palavra</span></p></div>
          <button type="button" class="lp-card-pronto">Pronto</button>
        </header>
        <div class="lp-card-versos-corpo">
          <div class="lp-card-versos-lista"></div>
          <div class="lp-card-versos-setas">
            <button type="button" class="lp-card-frase" data-passo="-1" aria-label="Frase anterior"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 15l7-7 7 7"/></svg></button>
            <span class="lp-card-setas-vao"></span>
            <button type="button" class="lp-card-frase" data-ajuste="-1" aria-label="Tirar a última frase"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 12h12"/></svg></button>
            <button type="button" class="lp-card-frase" data-ajuste="1" aria-label="Juntar a próxima frase"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 6v12M6 12h12"/></svg></button>
            <span class="lp-card-setas-vao"></span>
            <button type="button" class="lp-card-frase" data-passo="1" aria-label="Próxima frase"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 9l7 7 7-7"/></svg></button>
          </div>
        </div>
        <p class="lp-card-versos-conta"></p>
      </section>
      <div class="lp-card-acoes">
        <button type="button" data-destino="whatsapp"><span class="lp-card-icone">${ICONE.whatsapp}</span>WhatsApp</button>
        <button type="button" data-destino="instagram"><span class="lp-card-icone">${ICONE.instagram}</span>Instagram</button>
        <button type="button" data-destino="salvar"><span class="lp-card-icone">${ICONE.salvar}</span>Salvar</button>
      </div>
      <p class="lp-card-aviso" role="status"></p>
    </div>`;
  document.body.append(dlg);

  const trilho = dlg.querySelector('.lp-card-trilho');
  const passo = () => (trilho.children.length > 1 ? trilho.children[1].offsetLeft - trilho.children[0].offsetLeft : 1);

  // Toque na aba ou na seta: rolagem própria, curta (~260ms), em vez da "smooth" do navegador.
  let animacao = 0;
  let animando = false;   // enquanto a rolagem é nossa, o detector de arrasto não mexe na aba
  const ir = i => {
    const n = trilho.children.length;
    atual = (i + n) % n;
    marcar();
    const de = trilho.scrollLeft, para = atual * passo();
    cancelAnimationFrame(animacao);
    if (REDUZIDO.matches || de === para) { trilho.scrollLeft = para; return; }
    animando = true;
    trilho.style.scrollSnapType = 'none';
    const t0 = performance.now(), dur = 260;
    const quadro = t => {
      const p = Math.min(1, (t - t0) / dur), q = 1 - (1 - p) ** 3;
      trilho.scrollLeft = de + (para - de) * q;
      if (p < 1) animacao = requestAnimationFrame(quadro);
      else { trilho.style.scrollSnapType = ''; animando = false; }
    };
    animacao = requestAnimationFrame(quadro);
  };
  dlg.querySelector('.lp-card-fechar').addEventListener('click', () => dlg.close());
  // tocar num card vizinho (a borda que aparece do lado) leva a ele
  trilho.addEventListener('click', e => {
    const slide = e.target.closest('.lp-card-slide');
    if (slide && +slide.dataset.i !== atual) ir(+slide.dataset.i);
  });
  dlg.querySelector('.lp-card-ant').addEventListener('click', () => ir(atual - 1));
  dlg.querySelector('.lp-card-prox').addEventListener('click', () => ir(atual + 1));
  dlg.querySelector('.lp-card-abas').addEventListener('click', e => { if (e.target.dataset.i) ir(+e.target.dataset.i); });
  dlg.addEventListener('keydown', e => {
    if (e.key === 'ArrowLeft') ir(atual - 1);
    if (e.key === 'ArrowRight') ir(atual + 1);
  });
  // Arrastar no celular: a aba acompanha já durante o arrasto (o card mais perto do centro).
  let quadroRolagem = 0;
  trilho.addEventListener('scroll', () => {
    if (animando) return;
    cancelAnimationFrame(quadroRolagem);
    quadroRolagem = requestAnimationFrame(() => {
      const i = Math.max(0, Math.min(trilho.children.length - 1, Math.round(trilho.scrollLeft / passo())));
      if (i !== atual) { atual = i; marcar(); }
    });
  }, { passive: true });
  dlg.querySelector('.lp-card-modos').addEventListener('click', e => {
    const m = e.target.closest('[data-modo]')?.dataset.modo;
    if (m && m !== modo) trocarModo(m);
  });
  dlg.querySelector('.lp-card-fotos').addEventListener('click', e => {
    const b = e.target.closest('[data-foto]');
    if (b) trocarFoto(+b.dataset.foto);
  });
  dlg.querySelector('.lp-card-escolher').addEventListener('click', () => abrirVersos(true));
  dlg.querySelector('.lp-card-pronto').addEventListener('click', () => abrirVersos(false));
  // + junta a frase seguinte ao trecho; − tira a última frase (com uma frase só, não faz nada)
  dlg.querySelectorAll('.lp-card-frase[data-ajuste]').forEach(b => b.addEventListener('click', () => {
    if (!palavras.length || selA < 0) return;
    if (+b.dataset.ajuste > 0) {
      if (selB >= palavras.length - 1) return;
      tique();
      escolherPalavras(selA, frase(selB + 1)[1], true);
    } else {
      const ini = frase(selB)[0];
      if (ini <= selA) return;
      tique();
      escolherPalavras(selA, ini - 1, true);
    }
    dlg.querySelector(`.lp-pv[data-w="${selB}"]`)?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
  }));
  // setas: a frase anterior / a seguinte à escolhida
  dlg.querySelectorAll('.lp-card-frase[data-passo]').forEach(b => b.addEventListener('click', () => {
    if (!palavras.length) return;
    const passo = +b.dataset.passo;
    const k = selA < 0 ? 0 : passo > 0 ? Math.min(palavras.length - 1, selB + 1) : Math.max(0, selA - 1);
    tique();
    escolherPalavras(...frase(k), true);
    dlg.querySelector(`.lp-pv[data-w="${selA}"]`)?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
  }));
  const lista = dlg.querySelector('.lp-card-versos-lista');
  // Tocar escolhe a frase daquela palavra; segurar e arrastar escolhe palavra por palavra (no toque,
  // o segurar ~¼ s separa o arrasto da rolagem da lista; com o mouse, arrasta direto).
  const palavraEm = (x, y) => document.elementFromPoint(x, y)?.closest?.('.lp-pv');
  let gesto = null;
  const soltar = () => { clearTimeout(gesto?.espera); gesto = null; lista.classList.remove('lp-arrastando'); };
  lista.addEventListener('pointerdown', e => {
    const b = e.target.closest('[data-w]');
    if (!b || e.button > 0) return;
    const i = +b.dataset.w;
    gesto = { i, x: e.clientX, y: e.clientY, arrastando: false, fim: i };
    const comecar = () => {
      if (!gesto) return;
      gesto.arrastando = true;
      lista.classList.add('lp-arrastando');
      tique();
      marcarFaixa(gesto.i, gesto.i);
      // o versículo pego pisca, e a dica troca: a pessoa sabe que a seleção começou
      const v = lista.querySelector(`[data-w="${gesto.i}"]`);
      v.classList.remove('lp-verso-pego'); void v.offsetWidth; v.classList.add('lp-verso-pego');
      dlg.querySelector('.lp-card-versos-dica').classList.add('arrasto');
    };
    if (e.pointerType === 'mouse') { gesto.mouse = comecar; lista.setPointerCapture(e.pointerId); }
    else gesto.espera = setTimeout(comecar, 260);
  });
  lista.addEventListener('pointermove', e => {
    if (!gesto) return;
    const longe = Math.hypot(e.clientX - gesto.x, e.clientY - gesto.y) > 8;
    if (!gesto.arrastando) {
      if (!longe) return;
      if (gesto.mouse) gesto.mouse(); else { soltar(); return; }   // mexeu antes de segurar: é rolagem
    }
    const b = palavraEm(e.clientX, e.clientY);
    if (b && +b.dataset.w !== gesto.fim) { gesto.fim = +b.dataset.w; marcarFaixa(gesto.i, gesto.fim); tique(); }
  });
  // enquanto arrasta, o dedo não rola a lista
  lista.addEventListener('touchmove', e => { if (gesto?.arrastando) e.preventDefault(); }, { passive: false });
  lista.addEventListener('pointerup', () => {
    if (!gesto) return;
    const { i, fim, arrastando } = gesto;
    soltar();
    if (arrastando) escolherPalavras(Math.min(i, fim), Math.max(i, fim), true);
    else { tique(); escolherPalavras(...frase(i), true); }
  });
  lista.addEventListener('pointercancel', soltar);
  lista.addEventListener('contextmenu', e => e.preventDefault());
  lista.addEventListener('keydown', e => {
    const b = e.target.closest('[data-u]');
    if (b && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); escolherPalavras(...frase(primeiraDo(+b.dataset.u))); }
  });
  dlg.querySelector('.lp-card-acoes').addEventListener('click', e => {
    const destino = e.target.closest('[data-destino]')?.dataset.destino;
    if (destino) enviar(destino);
  });
}

function marcar() {
  const trecho = modo === 'trecho';
  dlg.querySelectorAll('.lp-card-modos button').forEach(b => b.setAttribute('aria-current', b.dataset.modo === modo));
  dlg.querySelector('.lp-card-abas').hidden = !trecho;
  dlg.querySelector('.lp-card-fotos').hidden = !trecho || !(conteudo.fotos?.length > 1);
  dlg.querySelectorAll('.lp-card-abas button').forEach((b, i) => b.setAttribute('aria-current', i === atual));
  dlg.querySelectorAll('.lp-card-slide').forEach((f, i) => f.classList.toggle('atual', i === atual));
  if (trecho) dlg.querySelector('.lp-card-fotos').classList.toggle('inativa', LAYOUTS[atual].id === 'texto');
  dlg.querySelector('.lp-card-escolher').hidden = !trecho || !unidades.length || escolhendo;
  if (!trecho && escolhendo) abrirVersos(false);
  dlg.classList.toggle('lp-card-paginas', !trecho);
  // sem setas com uma página só e em "Esta leitura" (as páginas passam arrastando)
  dlg.classList.toggle('lp-card-uma', modo === 'leitura' || dlg.querySelector('.lp-card-trilho').children.length < 2);
}

/** Slides do trilho: um por layout (trecho) ou um por página (leitura/todas). */
function montarSlides(lista) {
  dlg.querySelector('.lp-card-trilho').innerHTML = lista.map((l, i) => `
    <figure class="lp-card-slide" data-i="${i}"><img src="${vazia(l.w, l.h)}" alt="${l.alt}" width="${l.w}" height="${l.h}" decoding="async"></figure>`).join('');
}

const telaAtual = () => (modo === 'trecho' ? telas[atual] : paginasDoModo[atual]);
const nomeArquivo = (i = atual) => (modo === 'trecho'
  ? `liturgia-${conteudo.dt}-${LAYOUTS[i].id}.png`
  : `liturgia-${conteudo.dt}-${modo === 'todas' ? 'leituras' : 'leitura'}-${i + 1}.jpg`);
// O arquivo de cada card/página fica pronto assim que ele é desenhado: no toque em Instagram ou
// Salvar, navigator.share() precisa ser chamado ainda "dentro" do toque (o Safari recusa depois de
// uma espera longa), então não dá para gerar o PNG só na hora.
const arquivosProntos = new WeakMap();
const prepararArquivo = (cv, tipo = 'image/png', q) => {
  const p = new Promise(r => cv.toBlob(r, tipo, q));
  arquivosProntos.set(cv, p);
  return p;
};
const blobDoCard = () => arquivosProntos.get(telaAtual()) ?? prepararArquivo(telaAtual());
const blobsDasPaginas = () => Promise.all(paginasDoModo.map(cv => arquivosProntos.get(cv) ?? prepararArquivo(cv, 'image/jpeg', 0.9)));

function baixar(blob, nome = nomeArquivo()) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = nome;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

/** Abre um app pelo esquema dele; se a página continuar à vista (app não instalado), cai no plano B. */
function abrirApp(url, planoB) {
  let saiu = false;
  const marca = () => { saiu = true; };
  document.addEventListener('visibilitychange', marca, { once: true });
  location.href = url;
  setTimeout(() => {
    document.removeEventListener('visibilitychange', marca);
    if (!saiu && !document.hidden) planoB?.();
  }, 1400);
}

// Uma página web não consegue entregar a imagem direto ao WhatsApp ou ao Instagram:
// · WhatsApp: abre o app com o trecho e o link (a prévia do link mostra a imagem do dia);
// · Instagram: a folha do sistema com a imagem (lá aparecem Stories, Feed e Mensagens);
// · Salvar: no celular, a folha do sistema (é o único caminho até a galeria de fotos).
async function enviar(destino) {
  evento('compartilhar', { destino, modo });
  if (modo !== 'trecho') { await enviarPaginas(destino); return; }
  const link = `https://${SITE}/${conteudo.dt}/`;
  const texto = `“${conteudo.trecho}” (${conteudo.referencia})\n${link}`;

  if (destino === 'whatsapp') {
    const web = `https://wa.me/?text=${encodeURIComponent(texto)}`;
    if (TOQUE.matches) abrirApp(`whatsapp://send?text=${encodeURIComponent(texto)}`, () => { location.href = web; });
    else open(web, '_blank', 'noopener');
    return;
  }

  // Instagram: a folha de compartilhar do sistema com a imagem. Nela o Instagram aparece com
  // "Stories", "Feed" e "Mensagens", e a imagem já entra no app. (O caminho antigo, copiar e abrir a
  // câmera do stories para colar, confundia: muita gente não sabia que era preciso colar.)
  if (destino === 'instagram') {
    if (TOQUE.matches && await compartilharArquivo()) {
      avisar('Escolha o Instagram e depois “Stories” ou “Feed”.');
      return;
    }
    baixar(await blobDoCard());
    avisar('Imagem salva. Publique pelo app do Instagram.');
    return;
  }

  // salvar
  if (TOQUE.matches) {
    avisar('Toque em “Salvar imagem”.');
    if (await compartilharArquivo()) return;
  }
  baixar(await blobDoCard());
  avisar('Imagem salva.');
}

// Páginas (leitura inteira ou o dia): vão todas juntas pela folha do sistema — no WhatsApp chegam
// como álbum, uma foto por página. Sem a folha (computador), baixam uma a uma.
async function enviarPaginas(destino) {
  const blobs = await blobsDasPaginas();
  const arquivos = blobs.map((b, i) => new File([b], nomeArquivo(i), { type: 'image/jpeg' }));
  if (TOQUE.matches && navigator.canShare?.({ files: arquivos })) {
    avisar(destino === 'salvar' ? 'Toque em “Salvar imagens”.' : destino === 'instagram' ? 'Escolha o Instagram na lista.' : 'Escolha o WhatsApp na lista.');
    try { await navigator.share({ files: arquivos }); } catch { /* cancelou */ }
    return;
  }
  blobs.forEach((b, i) => setTimeout(() => baixar(b, nomeArquivo(i)), i * 250));
  avisar(blobs.length > 1 ? `${blobs.length} imagens salvas.` : 'Imagem salva.');
}

async function compartilharArquivo() {
  const arquivo = new File([await blobDoCard()], nomeArquivo(), { type: 'image/png' });
  if (!navigator.canShare?.({ files: [arquivo] })) return false;
  try { await navigator.share({ files: [arquivo] }); } catch { /* cancelou */ }
  return true;
}

let esperaAviso;
function avisar(msg) {
  const el = dlg.querySelector('.lp-card-aviso');
  el.textContent = msg;
  el.classList.add('visivel');
  clearTimeout(esperaAviso);
  esperaAviso = setTimeout(() => el.classList.remove('visivel'), 4000);
}

// ── Pinturas (data/cards-imagens.json) ───────────────────────────────────────
const CARDS = '/assets/img/cards';
const diaDoAno = dt => Math.round(Date.parse(`${dt}T00:00:00Z`) / 86400000);

/** Pinturas oferecidas para o dia: a escolhida para a leitura (se houver), até 6 das que batem o
 *  tempo litúrgico (+2) e a cor (+1) e, sempre, até 10 neutras (as que valem em qualquer dia).
 *  Cada grupo gira com a data, para o card não abrir sempre com a mesma pintura. */
export function escolherFotos(catalogo, { tempo, cor, dt, preferida }, maxDoDia = 6, maxNeutras = 10) {
  const lista = catalogo?.imagens || [];
  const girar = arr => { const k = arr.length ? diaDoAno(dt) % arr.length : 0; return [...arr.slice(k), ...arr.slice(0, k)]; };
  const nota = im => (im.tempos.includes(tempo) ? 2 : 0) + (im.cores.includes(cor) ? 1 : 0);
  const doDia = lista.filter(im => nota(im) > 0).sort((a, b) => nota(b) - nota(a));
  const melhores = doDia.filter(im => nota(im) === nota(doDia[0]));
  const ordem = [...girar(melhores), ...doDia.slice(melhores.length)].slice(0, maxDoDia);
  // neutras: o grupo anda `maxNeutras` por dia (e não 1), para dias seguidos não repetirem as mesmas pinturas
  const todasNeutras = lista.filter(im => im.tempos.includes('todos'));
  const kn = todasNeutras.length ? (diaDoAno(dt) * maxNeutras) % todasNeutras.length : 0;
  const neutras = [...todasNeutras.slice(kn), ...todasNeutras.slice(0, kn)].slice(0, maxNeutras);
  const pref = preferida && lista.find(im => im.id === preferida);
  const fotos = [...(pref ? [pref] : []), ...ordem, ...neutras].filter((im, i, arr) => arr.indexOf(im) === i);
  return fotos.map(im => ({ ...im, src: `${CARDS}/${im.id}.webp`, mini: `${CARDS}/mini/${im.id}.webp` }));
}

const carregarArte = src => new Promise(ok => {
  const img = new Image();
  img.onload = () => ok(img);
  img.onerror = () => ok(null);
  img.src = src;
});

// Desenha cada card no tamanho real e põe na janela uma cópia reduzida (larga o bastante para
// telas de alta densidade, mas bem mais leve de mover que o canvas cheio).
const PREVIA_L = 640;
// imagem transparente do tamanho do card: enquanto ele não está desenhado, o <img> ocupa o mesmo
// espaço e mostra o brilho de carregamento (fundo), em vez do ícone de imagem quebrada do Safari
const vazia = (w, h) => `data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='${w}' height='${h}'/%3E`;
let pedidoDesenho = 0;
function desenharTodos() {
  const imgs = dlg.querySelectorAll('.lp-card-slide img');
  const vez = ++pedidoDesenho;   // toques rápidos: só a prévia do último pedido vai para a tela
  return Promise.all(telas.map((cv, i) => new Promise(pronto => {
    const ctx = cv.getContext('2d');
    ctx.clearRect(0, 0, cv.width, cv.height);
    LAYOUTS[i].desenhar(ctx, cv.width, cv.height, conteudo);
    prepararArquivo(cv);
    const previa = Object.assign(document.createElement('canvas'), { width: PREVIA_L, height: Math.round(PREVIA_L * cv.height / cv.width) });
    previa.getContext('2d').drawImage(cv, 0, 0, previa.width, previa.height);
    previa.toBlob(b => {
      if (!b || vez !== pedidoDesenho) { pronto(); return; }
      const antigo = imgs[i].src;
      imgs[i].onload = imgs[i].onerror = () => pronto();
      imgs[i].src = URL.createObjectURL(b);
      if (antigo.startsWith('blob:')) URL.revokeObjectURL(antigo);
    }, 'image/jpeg', 0.9);
  })));
}

// Enquanto os cards são desenhados (fontes, pintura), cada slide mostra um brilho que corre
// no lugar da imagem, em vez de ficar vazio ou com o card anterior.
function carregando(sim) { dlg.classList.toggle('lp-card-carregando', sim); }

let pedidoFoto = 0;
async function trocarFoto(i) {
  const foto = conteudo.fotos?.[i];
  dlg.querySelectorAll('.lp-card-fotos button').forEach((b, k) => b.setAttribute('aria-pressed', k === i));
  const vez = ++pedidoFoto;
  carregando(true);
  const img = foto ? await carregarArte(foto.src) : null;
  if (vez !== pedidoFoto) return;
  if (img) imagens.arte = img; else delete imagens.arte;
  await desenharTodos();
  if (vez === pedidoFoto) carregando(false);
}

let pedidoModo = 0;
async function trocarModo(m) {
  modo = m;
  atual = 0;
  const vez = ++pedidoModo;
  const trilho = dlg.querySelector('.lp-card-trilho');
  trilho.scrollLeft = 0;
  carregando(true);
  if (m === 'trecho') {
    montarSlides(LAYOUTS.map(l => ({ w: l.w, h: l.h, alt: `Card ${l.nome}` })));
    marcar();
    await Promise.all([carregarFontes(), carregarImagens()]);
    await desenharTodos();
    if (vez === pedidoModo) carregando(false);
    return;
  }
  // um slide provisório enquanto as páginas são compostas
  montarSlides([{ w: 1080, h: 1920, alt: 'Página' }]);
  marcar();
  const chave = `${conteudo.dt}|${m}|${m === 'leitura' ? conteudo.referenciaCompleta : ''}`;
  cachePaginas[chave] ??= paginas(conteudo.dia, cabecalhoDoDia(conteudo.dt, conteudo.dia),
    m === 'leitura' ? { referencia: conteudo.referenciaCompleta } : {});
  const lista = await cachePaginas[chave];
  if (vez !== pedidoModo) return;
  paginasDoModo = lista;
  lista.forEach(cv => arquivosProntos.has(cv) || prepararArquivo(cv, 'image/jpeg', 0.9));
  montarSlides(lista.map((cv, i) => ({ w: cv.width, h: cv.height, alt: `Página ${i + 1} de ${lista.length}` })));
  marcar();
  const imgs = dlg.querySelectorAll('.lp-card-slide img');
  await Promise.all(lista.map((cv, i) => new Promise(pronto => {
    const previa = Object.assign(document.createElement('canvas'), { width: PREVIA_L, height: Math.round(PREVIA_L * cv.height / cv.width) });
    previa.getContext('2d').drawImage(cv, 0, 0, previa.width, previa.height);
    previa.toBlob(b => {
      if (!b) { pronto(); return; }
      imgs[i].onload = imgs[i].onerror = () => pronto();
      imgs[i].src = URL.createObjectURL(b);
    }, 'image/jpeg', 0.9);
  })));
  if (vez === pedidoModo) carregando(false);
}

// ── Escolher o trecho ────────────────────────────────────────────────────────
// A leitura vira uma lista de versículos (o lecionário traz os números); a pessoa toca neles
// (ver os gestos em montarJanela) e o card se refaz. A referência passa a ser a dos versículos ("Ecl 1,7-8").
// Versículo que termina no meio da frase (vírgula, dois-pontos…) puxa o seguinte; o que começa em
// minúscula puxa o anterior: o card nunca sai com uma frase pela metade.
const MAX_TRECHO = 280;
let unidades = [];          // [{ n, cap, texto }] — n "R." é o refrão do salmo
let palavras = [];          // [{ t, u }] — cada palavra da leitura e o versículo (índice em unidades) dela
let livro = '';             // "Ecl ", "Sl "
let selA = -1, selB = -1, escolhendo = false;

const limparVerso = l => l.replace(/[*†+]/g, '').replace(/\s+/g, ' ').trim();

function prepararVersos(c) {
  unidades = []; palavras = []; selA = selB = -1;
  if (escolhendo) abrirVersos(false);
  dlg.querySelector('.lp-card-versos-lista').innerHTML = '';
  const leitura = c.dia?.missas?.[0]?.leituras?.find(l => l.referencia === c.referenciaCompleta);
  if (!leitura) return;
  const ref = c.referencia;
  const m = ref.match(/^(.*?)(\d+(?:\(\d+\))?),/);
  if (!m) return;
  livro = m[1];
  const caps = [...ref.slice(m[1].length).matchAll(/(\d+(?:\(\d+\))?),/g)].map(x => x[1]);
  let ci = 0, antes = 0, atualU = null, noRefrao = false;
  const refrao = [];
  for (const cru of leitura.texto.split('\n')) {
    const l = cru.trim();
    if (!l) continue;
    if (/^R\.?$/.test(l)) { noRefrao = !unidades.length && !refrao.length; atualU = null; continue; }
    if (/^(V\.?|Ou:?)$/i.test(l)) continue;
    if (VERSO.test(l) && !/^[a-z]$/.test(l)) {
      noRefrao = false;
      let n = l, cap = caps[ci];
      if (l.includes(',')) { [cap, n] = l.split(','); ci = Math.max(0, caps.indexOf(cap)); }
      else {
        const num = parseInt(l, 10);
        if (num < antes && ci < caps.length - 1) cap = caps[++ci];
        antes = num;
      }
      atualU = { n, cap, linhas: [] };
      unidades.push(atualU);
      continue;
    }
    if (noRefrao) refrao.push(l);
    else if (atualU) atualU.linhas.push(l);
  }
  unidades = unidades.filter(u => u.linhas.length).map(u => ({ n: u.n, cap: u.cap, texto: limparVerso(u.linhas.join(' ')) }));
  if (refrao.length && leitura.tipo === 'salmo') {
    const r = c.referenciaCompleta.match(/\(R\.\s*([^)]*)\)/)?.[1]?.trim() || '';
    const refR = /[A-Za-z]/.test(r) ? r : r ? `${livro}${caps[0]},${r}` : ref;
    unidades.unshift({ n: 'R.', cap: '', texto: limparVerso(refrao.join(' ')), ref: refR });
  }
  if (!unidades.length) return;
  palavras = unidades.flatMap((u, i) => u.texto.split(' ').filter(Boolean).map(t => ({ t, u: i })));
  // as palavras do trecho já escolhido (o do dia ou a frase selecionada na página) ficam marcadas
  const norm = t => t.normalize('NFD').replace(/[^a-zA-Z]/g, '').toLowerCase();
  let achou = false;
  if (conteudo.trecho) {
    const t = norm(conteudo.trecho);
    let corrido = ''; const dono = [];
    palavras.forEach((p, k) => { for (const ch of norm(p.t)) { corrido += ch; dono.push(k); } });
    // a mesma frase pode aparecer duas vezes (o refrão repete o 1º versículo): vale a do versículo da referência
    const vRef = conteudo.referencia?.match(/,(\w+)[^,]*$/)?.[1];
    let ini = -1;
    for (let i = t ? corrido.indexOf(t) : -1; i >= 0; i = corrido.indexOf(t, i + 1)) {
      if (ini < 0) ini = i;
      if (unidades[palavras[dono[i]].u].n === vRef) { ini = i; break; }
    }
    if (ini >= 0) { selA = dono[ini]; selB = dono[ini + t.length - 1]; achou = true; conteudo.referencia = refDe(selA, selB); }
  }
  if (!achou && !conteudo.trecho) {
    // dia sem trecho escolhido: começa pela 1ª frase (no salmo, o refrão)
    [selA, selB] = frase(0);
    conteudo.trecho = textoDe(selA, selB);
    conteudo.referencia = refDe(selA, selB);
  }
  const lista = dlg.querySelector('.lp-card-versos-lista');
  // o texto corrido, como na página; cada palavra é tocável e o espaço fica dentro dela (o
  // marca-texto segue sem falha). O refrão do salmo vem num parágrafo próprio.
  const verso = (u, i) => `<span class="lp-verso" tabindex="0" data-u="${i}"><sup>${u.n}</sup>${
    palavras.map((p, k) => (p.u === i ? `<span class="lp-pv" data-w="${k}">${p.t} </span>` : '')).join('')}</span>`;
  const abre = unidades[0].n === 'R.' ? `<p class="lp-versos-refrao">${verso(unidades[0], 0)}</p>` : '';
  lista.innerHTML = `${abre}<p>${unidades.map((u, i) => (u.n === 'R.' ? '' : verso(u, i))).join('')}</p>`;
  pintarVersos();
}

const primeiraDo = u => palavras.findIndex(p => p.u === u);
// ponto e vírgula também fecha (salmos e cartas encadeiam orações com ele); vírgula e dois-pontos, não
const fimDeFrase = t => /[.!?…;]["”'’)]?$/.test(t);

/** A frase que contém a palavra k (de ponto a ponto, atravessando versículos). O refrão vai inteiro. */
function frase(k) {
  const u = palavras[k].u;
  if (unidades[u].n === 'R.') return [primeiraDo(u), palavras.findLastIndex(p => p.u === u)];
  const primeiro = unidades[0].n === 'R.' ? primeiraDo(1) : 0;
  let a = k, b = k;
  while (a > primeiro && !fimDeFrase(palavras[a - 1].t)) a--;
  while (b < palavras.length - 1 && !fimDeFrase(palavras[b].t)) b++;
  return [a, b];
}

/** Faixa de palavras sem misturar o refrão com os versículos. */
function limitar(a, b) {
  const ua = palavras[a].u, ub = palavras[b].u;
  if (unidades[ua].n === 'R.' && ub !== ua) return [a, palavras.findLastIndex(p => p.u === ua)];
  if (unidades[ub].n === 'R.' && ub !== ua) return [primeiraDo(ub), b];
  return [a, b];
}

function textoDe(a, b) {
  let t = palavras.slice(a, b + 1).map(p => p.t).join(' ');
  t = t.replace(/^[,;:.\s—–-]+/, '').replace(/[;:]$/, '.').replace(/[,—–-]+$/, '').trim();
  if ((t.match(/"/g) || []).length % 2) t = t.replace(/"/g, '');   // aspas que abrem ou fecham fora do trecho
  if (!/[.!?…"”'’)]$/.test(t)) t += '…';
  return maiuscula(t);
}

function refDe(a, b) {
  const ua = unidades[palavras[a].u], ub = unidades[palavras[b].u];
  if (ua.n === 'R.') return ua.ref;
  if (ua.cap === ub.cap) return `${livro}${ua.cap},${ua.n}${ua === ub ? '' : `-${ub.n}`}`;
  return `${livro}${ua.cap},${ua.n}–${ub.cap},${ub.n}`;
}

function abrirVersos(sim) {
  escolhendo = sim;
  dlg.querySelector('.lp-card-versos').hidden = !sim;
  dlg.classList.toggle('lp-card-escolhendo', sim);
  dlg.querySelector('.lp-card-escolher').hidden = sim || modo !== 'trecho' || !unidades.length;
  if (sim) {
    pintarVersos();
    dlg.querySelector(`.lp-pv[data-w="${Math.max(0, selA)}"]`)?.scrollIntoView({ block: 'center' });
  }
}

// Toque tátil: vibrate onde existe (Android); no iPhone, que não tem vibrate, alternar um
// <input switch> escondido faz o aparelho dar o "tique" do sistema (iOS 18+)
// (um switch novo a cada vez, fora da tela e fora do diálogo, clicado e descartado: é o que o
// Safari aceita; precisa vir de um gesto da pessoa, como toque ou clique)
function tique() {
  if (navigator.vibrate) { navigator.vibrate(10); return; }
  const rotulo = document.createElement('label');
  rotulo.setAttribute('aria-hidden', 'true');
  rotulo.style.display = 'none';
  const caixa = document.createElement('input');
  caixa.type = 'checkbox';
  caixa.setAttribute('switch', '');
  rotulo.append(caixa);
  document.head.append(rotulo);
  rotulo.click();
  rotulo.remove();
}

/** Durante o arrasto: só acende a faixa (o card se refaz ao soltar). */
function marcarFaixa(a, b) {
  const [x, y] = [Math.min(a, b), Math.max(a, b)];
  pintarFaixa(x, y);
}

/** Acende as palavras da faixa e o número do versículo que fica no meio dela. */
function pintarFaixa(x, y) {
  dlg.querySelectorAll('.lp-pv').forEach((v, k) => v.classList.toggle('sel', k >= x && k <= y));
  dlg.querySelectorAll('.lp-verso').forEach(v => {
    const k = +v.querySelector('.lp-pv')?.dataset.w;
    v.querySelector('sup')?.classList.toggle('sel', k > x && k <= y);
  });
}

function escolherPalavras(a, b, piscar = false) {
  [selA, selB] = limitar(a, b);
  const texto = textoDe(selA, selB);
  pintarVersos(texto);
  if (piscar) {
    // a faixa escolhida acende por um instante: a pessoa vê o que foi para o card
    const lista = dlg.querySelector('.lp-card-versos-lista');
    lista.classList.remove('lp-versos-pisca'); void lista.offsetWidth; lista.classList.add('lp-versos-pisca');
  }
  if (texto.length > MAX_TRECHO) return;   // longo demais: o card fica com o último trecho que cabia
  conteudo.trecho = texto;
  conteudo.referencia = refDe(selA, selB);
  desenharTodos();
}

function pintarVersos(texto = selA >= 0 ? textoDe(selA, selB) : '') {
  pintarFaixa(selA, selB);
  // botões que não têm para onde ir ficam desativados
  const pode = { '[data-passo="-1"]': selA > 0, '[data-passo="1"]': selB < palavras.length - 1,
    '[data-ajuste="1"]': selA >= 0 && selB < palavras.length - 1, '[data-ajuste="-1"]': selA >= 0 && frase(selB)[0] > selA };
  for (const [q, sim] of Object.entries(pode)) { const b = dlg.querySelector(`.lp-card-frase${q}`); if (b) b.disabled = !sim; }
  dlg.querySelector('.lp-card-versos-dica').classList.remove('arrasto');
  const conta = dlg.querySelector('.lp-card-versos-conta');
  const longo = texto.length > MAX_TRECHO;
  conta.classList.toggle('longo', longo);
  conta.textContent = longo
    ? `Longo demais para o card: ${texto.length}/${MAX_TRECHO} letras`
    : texto ? `${texto.length}/${MAX_TRECHO} letras` : '';
}

/** c: { dt, trecho?, referencia, rotulo, celebracao, data, dataCurta, cor, fotos?, dia?, referenciaCompleta? }
 *  Com dia e referenciaCompleta, abre em "Esta leitura" (e há "Todas as leituras"); sem trecho,
 *  a aba "Trecho" some. O card do santo (selo) é só trecho. inicio: 'trecho' abre direto no card da frase. */
export async function abrirCard(c, { aoFechar } = {}) {
  evento('compartilhar-abrir');
  if (!dlg) montarJanela();
  conteudo = { ...c, trecho: c.trecho ? maiuscula(c.trecho) : '' };
  prepararVersos(c);
  // selo no alto da janela: "Santo do dia" quando o card é de uma frase do santo
  const titulo = dlg.querySelector('.lp-card-titulo');
  titulo.textContent = c.selo || 'Compartilhar';
  titulo.classList.toggle('lp-card-selo', !!c.selo);
  dlg.onclose = () => aoFechar?.();
  const fila = dlg.querySelector('.lp-card-fotos');
  fila.innerHTML = (c.fotos || []).map((f, i) => `
    <button type="button" data-foto="${i}" aria-pressed="${i === 0}" title="${f.titulo}">
      <img src="${f.mini}" alt="${f.titulo}" width="56" height="56">
    </button>`).join('');
  const comPaginas = !!(c.dia && c.referenciaCompleta);
  const modos = dlg.querySelector('.lp-card-modos');
  modos.hidden = !comPaginas;
  modos.querySelector('[data-modo="trecho"]').hidden = !conteudo.trecho;   // sem trecho do dia, vem o 1º versículo (prepararVersos)
  dlg.showModal();
  delete imagens.arte;
  if (comPaginas && c.inicio !== 'trecho') {   // inicio 'trecho': veio de uma frase selecionada na página
    await trocarModo('leitura');
    // a pintura do trecho já vem carregada para quando a pessoa for à aba "Trecho"
    if (conteudo.trecho) { const f = c.fotos?.[0]; if (f) { const img = await carregarArte(f.src); if (img) imagens.arte = img; } }
    return;
  }
  modo = 'trecho';
  atual = 0;
  carregando(true);
  montarSlides(LAYOUTS.map(l => ({ w: l.w, h: l.h, alt: `Card ${l.nome}` })));
  dlg.querySelector('.lp-card-trilho').scrollLeft = 0;
  marcar();
  await Promise.all([carregarFontes(), carregarImagens()]);
  await trocarFoto(0);
}
