/**
 * scripts/build-pagina-intercessor.mjs — /intercessor/: "Seu santo intercessor para 2027".
 *
 * O Reel do @liturgia_hoje passa 24 selos de santos; a pessoa reza, tira um print e o santo que saiu é o seu
 * intercessor do ano. A página mostra os mesmos selos: no computador, em grade (tocar abre um modal); no
 * celular, um campo de busca com lista. Cada santo traz um resumo da vida (Wikipédia, CC BY-SA 4.0, com
 * crédito) e a oração (data/intercessor-oracoes.json, com fonte).
 *
 *   data/intercessor-oracoes.json + data/santos/<slug>.json + datas de build-paginas-santos.mjs
 *     --> intercessor/index.html   (gerado, fora do git: rode antes do deploy, depois de build-paginas-santos)
 *
 * Versionados: intercessor/intercessor.css, intercessor/intercessor.js e os selos em assets/img/intercessor/
 * (scripts/build-selos-intercessor.py). Os santos abrem por /intercessor/#<id>.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { esc } from '../liturgiadiaria/render.mjs';
import { carregar } from './build-paginas-santos.mjs';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const SITE = 'https://santadoutrina.com';
const ENDERECO = `${SITE}/intercessor/`;
const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
const diaMes = md => `${Number(md.slice(3))} de ${MESES[Number(md.slice(0, 2)) - 1]}`;
const VERSAO = Date.now().toString(36); // evita CSS/JS velho em cache depois de um deploy
const RESUMO_MAX = 460;


const NAO_LATINO = /[Ͱ-Ͽ֐-ۿሀ-፿]/;
const ETIMOLOGIA = /[Ͱ-Ͽ֐-ۿሀ-፿]|hebraico|grego|latim|árabe|transl\.|português (?:europeu|brasileiro)/i;
/** Tira os parênteses de etimologia, mesmo aninhados. Parêntese que a Wikipédia não fechou (Rafael): corta até
 *  a primeira vírgula depois do último caractere não latino do começo. */
function semEtimologia(texto) {
  let saida = '', grupo = '', nivel = 0;
  for (const c of texto) {
    if (c === '(') nivel++;
    if (nivel) grupo += c; else saida += c;
    if (c === ')' && nivel && !--nivel) {
      saida = ETIMOLOGIA.test(grupo) ? saida.replace(/\s+$/, '') : saida + grupo;
      grupo = '';
    }
  }
  if (grupo && ETIMOLOGIA.test(grupo)) {
    const ultimo = Math.max(...[...grupo.slice(0, 160)].map((c, k) => (NAO_LATINO.test(c) ? k : -1))); // o nome estrangeiro vem logo no começo
    const virgula = grupo.indexOf(', ', ultimo);
    return virgula < 0 ? saida : `${saida.replace(/\s+$/, '')}${semEtimologia(grupo.slice(virgula))}`;
  }
  return saida + grupo;
}

/** Primeiro parágrafo do artigo, sem os parênteses de etimologia (hebraico, grego, árabe…), cortado numa frase. */
export function resumoCurto(texto) {
  const t = semEtimologia(texto).replace(/\s{2,}/g, ' ').replace(/\s+([,.;])/g, '$1').trim();
  if (t.length <= RESUMO_MAX) return t;
  // Frase termina em . ! ? seguido de espaço e maiúscula (não corta em "O.S.A" nem em "S. Pedro").
  const frases = t.split(/(?<=[a-zà-ú)\]»"”\d]{2}[.!?])\s+(?=[A-ZÀ-Ú«"“])/);
  let saida = '';
  for (const f of frases) {
    if (saida && (`${saida} ${f}`).length > RESUMO_MAX) break;
    saida = saida ? `${saida} ${f}` : f;
  }
  return saida;
}

/** Texto da oração: parágrafo em linha em branco. As quebras simples (versos curtos das fontes) viram espaço,
 *  para a oração correr em parágrafos; com formato "versos" (o Responsório, rimado), ficam linha por linha. */
const oracaoHtml = (texto, formato) => texto.trim().split(/\n\s*\n/)
  .map(p => `<p>${p.split('\n').map(l => esc(l.trim())).join(formato === 'versos' ? '<br>\n' : ' ')}</p>`).join('\n');

export // Outros nomes que o povo digita na busca (não aparecem na lista; só ajudam a achar).
const APELIDOS = {
  'nossa-senhora-aparecida': 'Aparecida Mãe Rainha do Brasil',
  'imaculado-coracao-de-maria': 'Coração Imaculado Nossa Senhora',
  'santa-teresinha': 'Teresa do Menino Jesus Lisieux Terezinha',
  'santa-faustina': 'Kowalska Misericórdia',
  'sao-luis-de-montfort': 'Luiz Grignion',
  'sao-carlo-acutis': 'Carlos Carlinhos',
  'sao-josemaria-escriva': 'José Maria Opus Dei',
  'santo-antonio': 'Pádua Lisboa Antonio',
  'sao-pio-de-pietrelcina': 'Padre Pio',
  'sao-joao-paulo-ii': 'Papa Wojtyla João Paulo 2 Segundo',
  'santa-gianna-beretta-molla': 'Joana',
  'sao-joao-bosco': 'Dom Bosco',
  'santa-catarina-de-sena': 'Siena',
  'sao-paulo-apostolo': 'Saulo',
  'sao-miguel-arcanjo': 'Anjo',
  'sao-gabriel-arcanjo': 'Anjo',
  'sao-rafael-arcanjo': 'Anjo',
};

// Fundo do cabeçalho: filas de selos correndo em sentidos alternados (marquee). Cada fila repete a lista duas
// vezes para o laço de -50% fechar sem emenda; cada fila começa num selo diferente para não alinhar as colunas.
const FILAS = 5;
function filasDeSelos(santos) {
  const minis = santos.map(s => s.mini);
  return Array.from({ length: FILAS }, (_, i) => {
    const giro = (i * 7) % minis.length;
    const ordem = [...minis.slice(giro), ...minis.slice(0, giro)];
    const imgs = [...ordem, ...ordem].map(m => `<img src="${m}" width="220" height="273" alt="" decoding="async">`).join('');
    return `<div class="in-fila${i % 2 ? ' in-fila-volta' : ''}" style="--dur:${90 + i * 12}s">${imgs}</div>`;
  }).join('');
}

function montar() {
  const ctx = carregar();
  const dados = JSON.parse(fs.readFileSync(path.join(RAIZ, 'data', 'intercessor-oracoes.json'), 'utf8')).santos;
  return dados.map(e => {
    const s = ctx.santos.find(x => `/santos/${x.slug}/` === e.pagina);
    if (!s) throw new Error(`intercessor: ${e.nome} aponta para ${e.pagina}, que não existe em /santos/`);
    if (!e.texto?.trim() || !/^https:\/\//.test(e.fonte_url || '')) throw new Error(`intercessor: ${e.nome} sem oração ou sem fonte`);
    const artigo = e.artigo ? s.dados.artigos.find(a => a.titulo === e.artigo) : s.dados.artigos[0];
    if (!artigo) throw new Error(`intercessor: ${e.nome}: artigo "${e.artigo}" não está em ${s.slug}.json`);
    return {
      ...e, artigo, resumo: resumoCurto(artigo.resumo[0]),
      quando: e.quando || `Celebrado em ${diaMes(s.md)}`,
      img: `/assets/img/intercessor/${String(e.selo).padStart(2, '0')}.webp`,
      mini: `/assets/img/intercessor/mini/${String(e.selo).padStart(2, '0')}.webp`,
      frente: `/assets/img/intercessor/frente/${String(e.selo).padStart(2, '0')}.webp`,
    };
  });
}

// Créditos de cada santo (resumo da Wikipédia, CC BY-SA, e fonte da oração) ficam juntos no rodapé, numa lista
// recolhida: a licença exige o crédito e o link do artigo, mas não precisa ficar no meio da leitura.
function fonteHtml(s) {
  const fonte = `<a href="${esc(s.fonte_url)}" target="_blank" rel="noopener">${esc(s.fonte_curta || new URL(s.fonte_url).hostname)}</a>`;
  const traducao = /tradução nossa/.test(s.adaptacao || '') ? ' (tradução nossa do italiano)'
    : s.adaptacao ? ' (adaptada ao português do Brasil)' : '';
  return `
        <li><strong>${esc(s.nome)}</strong>: resumo de <a href="${esc(s.artigo.url)}" target="_blank" rel="noopener">${esc(s.artigo.titulo)}</a>, na Wikipédia; oração de ${fonte}${traducao}.</li>`;
}

function santoHtml(s) {
  return `
    <article class="in-santo" id="${s.id}" data-nome="${esc(s.nome)}">
      <button class="in-selo" type="button" aria-controls="in-modal" aria-label="${esc(s.nome)}: vida e oração">
        <img src="${s.frente}" srcset="${s.mini} 220w, ${s.frente} 480w" sizes="(max-width: 760px) 30vw, 240px" width="480" height="596" alt="Selo de ${esc(s.nome)}" loading="lazy" decoding="async">
      </button>
      <div class="in-detalhe" hidden>
        <img class="in-detalhe-selo" src="${s.img}" width="640" height="794" alt="Selo de ${esc(s.nome)}" loading="lazy" decoding="async">
        <div class="in-detalhe-texto">
          <h2 class="in-nome">${esc(s.nome)}</h2>
          <p class="in-quando">${esc(s.quando)}</p>
          <p class="in-resumo">${esc(s.resumo)}</p>
          <section class="in-oracao" aria-label="Oração">
            <h3>${esc(s.titulo_oracao.replace(/\s*\(.*\)\s*$/, ''))}</h3>
            ${oracaoHtml(s.texto, s.formato)}
          </section>
          ${botaoWhatsapp(textoSanto(s), 'Compartilhar no WhatsApp', 'santo', s)}
        </div>
      </div>
    </article>`;
}

const ICONE_WHATSAPP = '<svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" aria-hidden="true"><path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 0 1-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 0 1-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 0 1 2.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0 0 12.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 0 0 5.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 0 0-3.48-8.413Z"/></svg>';
const whatsapp = texto => `https://wa.me/?text=${encodeURIComponent(texto)}`;
// O teste é a roleta do Reel. O HTML sai com os textos sem o Reel (só a página); ao abrir, intercessor.js lê
// /data/intercessor-reel.json e, se houver url, refaz os links com o Reel (os mesmos textos, em intercessor.js).
const CONVITE = `Qual é o seu santo intercessor para 2027? Reze, tire um print do selo e descubra a vida e a oração do santo que saiu para você: ${ENDERECO}`;
const textoSanto = s => `Meu santo intercessor para 2027 é ${s.nome} 🙏 Veja a vida e a oração e descubra o seu: ${ENDERECO}#${s.id}`;
function botaoWhatsapp(texto, rotulo, onde, santo) {
  const dados = santo ? ` data-nome="${esc(santo.nome)}" data-id="${santo.id}"` : '';
  return `<a class="in-whats" href="${esc(whatsapp(texto))}" target="_blank" rel="noopener" data-onde="${onde}"${dados}>${ICONE_WHATSAPP}<span>${rotulo}</span></a>`;
}

export function pagina(santos) {
  const titulo = 'Seu santo intercessor para 2027: a vida e a oração de cada santo';
  const descricao = 'Tirou o print no Reel do @liturgia_hoje? Encontre o santo que saiu para você, leia um resumo da vida dele e reze a oração. 24 santos, de Nossa Senhora Aparecida a Santa Catarina de Sena.';
  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'CollectionPage', '@id': ENDERECO, url: ENDERECO, name: titulo, description: descricao, inLanguage: 'pt-BR',
        isPartOf: { '@type': 'WebSite', name: 'Santa Doutrina', url: `${SITE}/` },
        primaryImageOfPage: { '@type': 'ImageObject', url: `${SITE}/assets/img/intercessor/og.jpg`, width: 1200, height: 630 },
        mainEntity: { '@type': 'ItemList', itemListElement: santos.map((s, k) => ({ '@type': 'ListItem', position: k + 1, name: s.nome, url: `${ENDERECO}#${s.id}` })) },
      },
    ],
  };
  const ld = JSON.stringify(jsonLd, null, 2).replace(/<\//g, '<\\/').replace(/\n/g, '\n  ');
  const opcoes = santos.map(s => `
          <li role="option" id="op-${s.id}" data-id="${s.id}"${APELIDOS[s.id] ? ` data-busca="${esc(APELIDOS[s.id])}"` : ''}><img src="${s.mini}" width="44" height="55" alt="" loading="lazy">${esc(s.nome)}</li>`).join('');

  return `<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">
  <title>${esc(titulo)}</title>
  <meta name="description" content="${esc(descricao)}">
  <link rel="canonical" href="${ENDERECO}">

  <meta property="og:title"       content="Seu santo intercessor para 2027">
  <meta property="og:description" content="${esc(descricao)}">
  <meta property="og:type"        content="website">
  <meta property="og:url"         content="${ENDERECO}">
  <meta property="og:image"       content="${SITE}/assets/img/intercessor/og.jpg">
  <meta property="og:image:type"  content="image/jpeg">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta property="og:site_name"   content="Liturgia Diária · Santa Doutrina">
  <meta property="og:locale"      content="pt_BR">
  <meta name="twitter:card"        content="summary_large_image">
  <meta name="twitter:image"       content="${SITE}/assets/img/intercessor/og.jpg">

  <link rel="icon" type="image/png" sizes="32x32" href="/assets/img/liturgia-icone-32.png?v=3">
  <link rel="apple-touch-icon" href="/assets/img/liturgia-icone-180.png?v=3">
  <meta name="theme-color" content="#7d1f18">
  <link rel="preload" href="/assets/fonts/instrument-serif-italic.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="preload" href="/assets/fonts/creato-display-500.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="stylesheet" href="/intercessor/intercessor.css?v=${VERSAO}">

  <script type="application/ld+json">
  ${ld}
  </script>
  <script defer src="https://umami.danielerick.com/script.js" data-website-id="28c35f85-bd1b-4ea9-8f52-fc98d33b4974"></script>
  <script type="module" src="/intercessor/intercessor.js?v=${VERSAO}"></script>
</head>
<body>
  <header class="in-cabeca">
    <div class="in-fundo" aria-hidden="true"><div class="in-fundo-filas">${filasDeSelos(santos)}</div></div>
    <a class="in-marca" href="/liturgiadiaria/" aria-label="Liturgia Diária (@liturgia_hoje)"><img src="/assets/img/liturgia-icone.svg" width="56" height="56" alt=""></a>
    <h1 class="in-titulo"><span>Seu santo intercessor</span> <span>para 2027</span></h1>
    <p class="in-faixa">Rezou e tirou o print?<span class="in-faixa-mais"> Encontre o seu santo</span></p>
    <p class="in-intro">Encontre o selo que saiu para você: a vida do santo e uma oração para rezar com ele ao longo do ano.</p>
    <p class="in-convite">${botaoWhatsapp(CONVITE, 'Compartilhar no WhatsApp', 'topo')}</p>
  </header>

  <main>
    <div class="in-busca" role="search">
      <label class="in-busca-rotulo" for="in-campo">Qual santo saiu no seu print?</label>
      <div class="in-combo">
        <input id="in-campo" type="search" role="combobox" aria-expanded="false" aria-controls="in-lista" aria-autocomplete="list" autocomplete="off" placeholder="Digite ou escolha o santo">
        <button class="in-combo-abrir" type="button" aria-label="Mostrar todos os santos" aria-controls="in-lista" tabindex="-1"></button>
        <ul id="in-lista" role="listbox" aria-label="Santos" hidden>${opcoes}
        </ul>
      </div>
      <p class="in-convite">${botaoWhatsapp(CONVITE, 'Compartilhar no WhatsApp', 'busca')}</p>
      <div class="in-escolhido" aria-live="polite"></div>
    </div>

    <section class="in-grade" aria-label="Os 24 santos">${santos.map(santoHtml).join('')}
    </section>
  </main>

  <dialog id="in-modal" class="in-modal" aria-label="Santo intercessor">
    <button class="in-fechar" type="button" aria-label="Fechar">×</button>
    <div class="in-modal-corpo"></div>
  </dialog>

  <footer class="in-rodape">
    <p>As orações vêm da Santa Sé, de santuários e de ordens religiosas. Os resumos da vida são adaptados da <a href="https://pt.wikipedia.org/" target="_blank" rel="noopener">Wikipédia</a>, sob a licença <a href="https://creativecommons.org/licenses/by-sa/4.0/deed.pt_BR" target="_blank" rel="noopener">CC BY-SA 4.0</a>. Pinturas do acervo da Liturgia Diária.</p>
    <details class="in-fontes">
      <summary>Fontes de cada santo</summary>
      <ul>${santos.map(fonteHtml).join('')}
      </ul>
    </details>
    <p><a href="/santos/">Santo do dia</a> · <a href="/liturgiadiaria/">Liturgia Diária</a> · <a href="/">Santa Doutrina</a></p>
  </footer>
</body>
</html>
`;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === fs.realpathSync(process.argv[1])) {
  const santos = montar();
  const destino = path.join(RAIZ, 'intercessor', 'index.html');
  fs.mkdirSync(path.dirname(destino), { recursive: true });
  fs.writeFileSync(destino, pagina(santos));
  console.log(`intercessor/index.html: ${santos.length} santos`);
}
