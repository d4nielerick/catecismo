/**
 * scripts/build-santos.mjs — resumos da Wikipédia para as celebrações da Liturgia Diária.
 *
 * data/santos-fonte.json   { "celebração": ["Título do artigo na pt.wikipedia", …] }  (curado à mão)
 *   --este script (rede)-->  data/santos/indice.json   { "celebração": "slug" }
 *                            data/santos/<slug>.json   { celebracao, artigos: [{ titulo, url, resumo, imagem }] }
 *
 * Roda offline, quando a lista muda (precisa de rede; o CI só confere a coerência dos arquivos em
 * verifica-liturgia.mjs). A página /liturgiadiaria/ lê o índice e abre o resumo num modal, com
 * crédito e link para o artigo (texto CC BY-SA 4.0). Título inexistente ou página de desambiguação
 * faz o script falhar: corrija o título em santos-fonte.json.
 *
 * data/santos-ajustes.json corrige o texto por artigo ({ artigo, de, para, motivo, fonte? }): erro de escrita,
 * trecho cortado ou fato errado. Nunca edite data/santos/ à mão: registre o ajuste e rode o script.
 *
 * Com "texto" (lista de parágrafos) no lugar de de/para, o ajuste troca o resumo inteiro do artigo.
 * data/santos-imagens.json dá a pintura do artigo (nome do arquivo no Wikimedia Commons) quando a da
 * Wikipédia falta ou não serve; com "/assets/img/cards/…", usa uma pintura do próprio site (1280 × 960).
 *
 *   node scripts/build-santos.mjs                        baixa tudo de novo
 *   node scripts/build-santos.mjs "Epifania do Senhor"   baixa só essas celebrações
 *   node scripts/build-santos.mjs --ajustes              sem rede: só reaplica os ajustes
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const FONTE = path.join(RAIZ, 'data', 'santos-fonte.json');
const SAIDA = path.join(RAIZ, 'data', 'santos');
const AJUSTES = path.join(RAIZ, 'data', 'santos-ajustes.json');
const IMAGENS = path.join(RAIZ, 'data', 'santos-imagens.json');
const API = 'https://pt.wikipedia.org/w/api.php';
const AGENTE = 'santadoutrina-liturgia/1.0 (https://santadoutrina.com/liturgiadiaria/)';
const RESUMO_MIN = 650;
const RESUMO_PARAGRAFOS = 3;

export const slug = s => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
  .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

async function consultar(titulos) {
  const params = new URLSearchParams({
    action: 'query', format: 'json', formatversion: '2', redirects: '1',
    prop: 'extracts|pageimages|pageprops|info', inprop: 'url',
    exintro: '1', explaintext: '1', exlimit: 'max',
    piprop: 'thumbnail', pithumbsize: '480', ppprop: 'disambiguation',
    titles: titulos.join('|'),
  });
  const r = await fetch(`${API}?${params}`, { headers: { 'User-Agent': AGENTE } });
  if (!r.ok) throw new Error(`Wikipédia ${r.status}`);
  const j = await r.json();
  // Título pedido → título final (normalização e redirecionamento).
  const destino = new Map(titulos.map(t => [t, t]));
  for (const n of j.query.normalized ?? []) destino.set(n.from, n.to);
  for (const [t, atual] of destino) {
    const red = (j.query.redirects ?? []).find(x => x.from === atual);
    if (red) destino.set(t, red.to);
  }
  const paginas = new Map(j.query.pages.map(p => [p.title, p]));
  return new Map(titulos.map(t => [t, paginas.get(destino.get(t))]));
}

/** As pinturas escolhidas à mão, pelo nome do arquivo no Wikimedia Commons. */
async function pinturasDoCommons(arquivos) {
  const params = new URLSearchParams({
    action: 'query', format: 'json', formatversion: '2', prop: 'imageinfo', iiprop: 'url|size', iiurlwidth: '500',
    titles: arquivos.map(a => `File:${a}`).join('|'),
  });
  const r = await fetch(`https://commons.wikimedia.org/w/api.php?${params}`, { headers: { 'User-Agent': AGENTE } });
  if (!r.ok) throw new Error(`Wikimedia Commons ${r.status}`);
  const j = await r.json();
  const pedido = new Map((j.query.normalized ?? []).map(n => [n.to, n.from]));
  return new Map(j.query.pages.filter(p => p.imageinfo).map(p => {
    const i = p.imageinfo[0];
    return [(pedido.get(p.title) ?? p.title).replace(/^File:/, ''), { src: i.thumburl.split('?')[0], largura: i.thumbwidth, altura: i.thumbheight }];
  }));
}

function resumir(extrato) {
  const paragrafos = (extrato || '').split('\n').map(p => p.trim()).filter(p => p.length > 40);
  const saida = [];
  for (const p of paragrafos) {
    saida.push(p.replace(/\s*\(\s*\)/g, '').replace(/\s{2,}/g, ' '));
    if (saida.join(' ').length >= RESUMO_MIN || saida.length >= RESUMO_PARAGRAFOS) break;
  }
  return saida;
}

/** Aplica os ajustes do artigo e tira as sobras da Wikipédia. Rodar de novo não muda mais nada. */
export function arrumar(titulo, resumo, ajustes) {
  let t = (ajustes.find(a => a.artigo === titulo && a.texto)?.texto ?? resumo).join('\n');
  for (const a of ajustes) if (a.artigo === titulo && a.de) t = t.replace(a.de, () => a.para);
  return t
    .replace(/\s*\[carece de fontes\]\??/g, '')
    .replace(/,\n(?=\p{Ll})/gu, ', ')                        // parágrafo partido no meio da frase
    .replace(/(^|[.!?]["”]?\s)[^.!?\n]*:$/gmu, '$1')          // "O Catecismo afirma:" sem a citação
    .replace(/ +([.,;])/g, '$1').replace(/(?<!\.)\.\.(?!\.)/g, '.')
    .split('\n').map(p => p.trim()).filter(Boolean);
}

/** O que não pode sobrar num resumo (conferido também por verifica-liturgia.mjs). */
export function defeitos(titulo, resumo, ajustes) {
  const t = resumo.join('\n');
  const erros = [];
  if (JSON.stringify(arrumar(titulo, resumo, ajustes)) !== JSON.stringify(resumo)) erros.push('ajuste ou limpeza por aplicar');
  if (/carece de fontes|\[\d+\]/.test(t)) erros.push('marca de edição da Wikipédia');
  if (resumo.some(p => /[:,;]$/.test(p))) erros.push('parágrafo cortado');
  if (resumo.some(p => /^\p{Ll}/u.test(p))) erros.push('parágrafo começa no meio da frase');
  if ((t.match(/\(/g) || []).length !== (t.match(/\)/g) || []).length) erros.push('parêntese aberto');
  return erros;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === fs.realpathSync(process.argv[1])) {
  const fonte = JSON.parse(fs.readFileSync(FONTE, 'utf8'));
  const ajustes = JSON.parse(fs.readFileSync(AJUSTES, 'utf8'));
  const gravar = (s, dados) => fs.writeFileSync(path.join(SAIDA, `${s}.json`), `${JSON.stringify(dados, null, 2)}\n`);

  const pedidas = process.argv.slice(2);
  if (pedidas.includes('--ajustes')) {
    for (const c of Object.keys(fonte)) {
      const dados = JSON.parse(fs.readFileSync(path.join(SAIDA, `${slug(c)}.json`), 'utf8'));
      for (const a of dados.artigos) a.resumo = arrumar(a.titulo, a.resumo, ajustes);
      gravar(slug(c), dados);
    }
    console.log(`data/santos: ${ajustes.length} ajustes aplicados`);
    process.exit(0);
  }
  const desconhecida = pedidas.find(c => !fonte[c]);
  if (desconhecida) { console.error(`✗ santos: "${desconhecida}" não está em data/santos-fonte.json`); process.exit(1); }
  const alvo = pedidas.length ? Object.fromEntries(pedidas.map(c => [c, fonte[c]])) : fonte;
  const titulos = [...new Set(Object.values(alvo).flat())];
  const paginas = new Map();
  for (let i = 0; i < titulos.length; i += 20) {
    for (const [t, p] of await consultar(titulos.slice(i, i + 20))) paginas.set(t, p);
  }

  const imagens = JSON.parse(fs.readFileSync(IMAGENS, 'utf8'));
  const arquivos = titulos.map(t => imagens[paginas.get(t)?.title]).filter(a => a && !a.startsWith('/'));
  const pinturas = arquivos.length ? await pinturasDoCommons(arquivos) : new Map();

  for (const a of Object.values(imagens).filter(x => x.startsWith('/'))) pinturas.set(a, { src: `https://santadoutrina.com${a}`, largura: 1280, altura: 960 });

  const erros = arquivos.filter(a => !pinturas.has(a)).map(a => `"${a}": não existe no Wikimedia Commons (data/santos-imagens.json)`);
  for (const t of titulos) {
    const p = paginas.get(t);
    if (!p || p.missing || p.invalid) erros.push(`"${t}": artigo não existe`);
    else if (p.pageprops && 'disambiguation' in p.pageprops) erros.push(`"${t}": página de desambiguação`);
    else if (!resumir(p.extract).length) erros.push(`"${t}": sem texto de introdução`);
  }
  if (erros.length) {
    console.error(`✗ santos: ${erros.length} item(ns) a corrigir`);
    console.error(erros.map(e => `  ${e}`).join('\n'));
    process.exit(1);
  }

  if (!pedidas.length) fs.rmSync(SAIDA, { recursive: true, force: true });
  fs.mkdirSync(SAIDA, { recursive: true });
  const indice = {};
  for (const [celebracao, lista] of Object.entries(fonte)) {
    const s = slug(celebracao);
    indice[celebracao] = s;
    if (!alvo[celebracao]) continue;
    const artigos = lista.map(t => {
      const p = paginas.get(t);
      const cru = resumir(p.extract);
      for (const a of ajustes.filter(x => x.artigo === p.title && x.de && !cru.join('\n').includes(x.de))) {
        console.warn(`  aviso: "${p.title}" mudou na Wikipédia; confira o ajuste "${a.de.slice(0, 50)}"`);
      }
      return {
        titulo: p.title,
        url: p.canonicalurl || p.fullurl,
        resumo: arrumar(p.title, cru, ajustes),
        imagem: imagens[p.title] ? pinturas.get(imagens[p.title]) : p.thumbnail ? { src: p.thumbnail.source.split('?')[0], largura: p.thumbnail.width, altura: p.thumbnail.height } : null,
      };
    });
    gravar(s, { celebracao, artigos });
  }
  fs.writeFileSync(path.join(SAIDA, 'indice.json'), `${JSON.stringify(indice, null, 2)}\n`);
  console.log(`data/santos: ${Object.keys(indice).length} celebrações, ${titulos.length} artigos da Wikipédia`);
}
