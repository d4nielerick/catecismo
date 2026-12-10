#!/usr/bin/env node
/**
 * scripts/publicar-instagram.mjs — publica o card do dia no @liturgia_hoje (API do Instagram com
 * login do Instagram). Roda na VPS de hora em hora, como o push: só publica depois das 6h de
 * Brasília e uma vez por dia (registro em IG_ESTADO, padrão /dados/instagram.json).
 *
 *   node scripts/publicar-instagram.mjs            # o card de hoje, se ainda não saiu
 *   node scripts/publicar-instagram.mjs --agora    # ignora a hora e o registro (teste)
 *   node scripts/publicar-instagram.mjs --ensaio   # só mostra o que publicaria
 *
 * Se existir liturgiadiaria/instagram/reels/<dia>.mp4, publica também o Reel do dia (estado separado),
 * com a capa reels/capas/<dia>.jpg quando houver (scripts/reels/capa-reel.py).
 * O card e a legenda vêm de liturgiadiaria/instagram/<dia>.jpg|.json (build-instagram-liturgia.py);
 * a API busca a imagem pelo endereço público do site. Token: IG_LITURGIA_TOKEN (nunca impresso).
 *
 * Reels extras do dia (ex.: o Evangelho ilustrado de domingo): reels/<dia>-2.mp4 com a legenda e a hora em
 * reels/<dia>-2.json ({ legenda, hora }) e a capa em reels/capas/<dia>-2.jpg; sai a partir da `hora`
 * de Brasília (padrão 12), uma vez (estado `reel2`). Um segundo extra no mesmo dia: <dia>-3.* (estado `reel3`).
 *
 * Colab: reels/colaboradores.json (só na VPS, como os Reels) diz quem convidar em cada post, por dia ou sempre:
 *   { "sempre": { "card": [], "reel": [], "reel2": [] }, "2026-11-29": { "reel2": ["postscatolicos"] } }
 * Até 3 contas públicas por post, sem @; a conta convidada aceita o convite no app dela. O Reel extra também
 * aceita "colaboradores" no próprio reels/<dia>-2.json (ou -3.json).
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const API = 'https://graph.instagram.com/v23.0';
const SITE = 'https://santadoutrina.com/liturgiadiaria/instagram';
const ESTADO = process.env.IG_ESTADO || '/dados/instagram.json';
const HORA = 6;
const agora = process.argv.includes('--agora');
const ensaio = process.argv.includes('--ensaio');

const brasilia = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23' })
  .formatToParts(new Date()).reduce((o, p) => ({ ...o, [p.type]: p.value }), {});
const dia = process.env.IG_DIA || `${brasilia.year}-${brasilia.month}-${brasilia.day}`;   // IG_DIA só para ensaio
const estado = (() => { try { return JSON.parse(fs.readFileSync(ESTADO, 'utf8')); } catch { return {}; } })();
const arqLegenda = path.join(RAIZ, 'liturgiadiaria', 'instagram', `${dia}.json`);
const arqReel = path.join(RAIZ, 'liturgiadiaria', 'instagram', 'reels', `${dia}.mp4`);
const fazCard = fs.existsSync(arqLegenda) && (agora || estado.ultimo !== dia);
const fazReel = fs.existsSync(arqReel) && fs.existsSync(arqLegenda) && (agora || estado.reel !== dia);
const PASTA_REELS = path.join(RAIZ, 'liturgiadiaria', 'instagram', 'reels');
// extras do dia: <dia>-2 e <dia>-3, cada um com estado próprio (reel2, reel3) e a sua hora
const extras = [2, 3].map(n => {
  const arq = path.join(PASTA_REELS, `${dia}-${n}.json`);
  if (!fs.existsSync(arq) || !fs.existsSync(arq.replace(/\.json$/, '.mp4'))) return null;
  const j = JSON.parse(fs.readFileSync(arq, 'utf8'));
  const capa = fs.existsSync(path.join(PASTA_REELS, 'capas', `${dia}-${n}.jpg`)) ? `${SITE}/reels/capas/${dia}-${n}.jpg` : null;
  return { ...j, chave: `reel${n}`, video: `${SITE}/reels/${dia}-${n}.mp4`, capa };
}).filter(Boolean);
const arqColab = path.join(RAIZ, 'liturgiadiaria', 'instagram', 'reels', 'colaboradores.json');
const tabColab = fs.existsSync(arqColab) ? JSON.parse(fs.readFileSync(arqColab, 'utf8')) : {};
const colab = tipo => {
  const lista = [...(tabColab.sempre?.[tipo] || []), ...(tabColab[dia]?.[tipo] || []),
                 ...(extras.find(e => e.chave === tipo)?.colaboradores || [])].map(u => u.replace(/^@/, ''));
  return [...new Set(lista)].slice(0, 3);
};
const comColab = (params, tipo) => (colab(tipo).length ? { ...params, collaborators: JSON.stringify(colab(tipo)) } : params);
const fazExtras = extras.filter(e => agora || (estado[e.chave] !== dia && +brasilia.hour >= (e.hora ?? 12)));
if (!agora && +brasilia.hour < HORA) process.exit(0);
if (!fazCard && !fazReel && !fazExtras.length) {
  if (!fs.existsSync(arqLegenda)) console.log(`${dia}: sem card gerado (rode build-instagram-liturgia.py e faça o deploy)`);
  process.exit(0);
}
const { legenda } = JSON.parse(fs.readFileSync(arqLegenda, 'utf8'));
const imagem = `${SITE}/${dia}.jpg`;
const video = `${SITE}/reels/${dia}.mp4`;
const arqCapa = path.join(RAIZ, 'liturgiadiaria', 'instagram', 'reels', 'capas', `${dia}.jpg`);
const capa = fs.existsSync(arqCapa) ? `${SITE}/reels/capas/${dia}.jpg` : null;   // scripts/reels/capa-reel.py
if (ensaio) {
  console.log(fazCard ? imagem : '(card já saiu)', fazReel ? video : '(sem reel)', fazReel ? capa || '(sem capa)' : '', '\n', legenda);
  for (const t of ['card', 'reel', ...extras.map(e => e.chave)]) if (colab(t).length) console.log(`colab ${t}:`, colab(t).join(', '));
  for (const e of extras) console.log(`\n${e.chave} (${e.hora ?? 12}h, ${fazExtras.includes(e) ? 'sai agora' : 'ainda não'}):`, e.video, e.capa || '(sem capa)', '\n', e.legenda);
  process.exit(0);
}

const token = process.env.IG_LITURGIA_TOKEN;
if (!token) { console.error('IG_LITURGIA_TOKEN ausente'); process.exit(1); }
const chamar = async (rota, params = {}, metodo = 'POST') => {
  const u = new URL(`${API}${rota}`);
  const corpo = new URLSearchParams({ ...params, access_token: token });
  const r = metodo === 'GET' ? await fetch(`${u}?${corpo}`) : await fetch(u, { method: 'POST', body: corpo });
  const j = await r.json();
  if (!r.ok || j.error) throw new Error(`${rota}: ${j.error?.message || r.status}`);
  return j;
};

// grava antes de publicar: se o cron repetir no meio, não sai duplicado
let novoEstado = { ...estado };
const gravar = () => fs.writeFileSync(ESTADO, JSON.stringify(novoEstado, null, 2));
let falhou = false;
if (fazCard) {
novoEstado.ultimo = dia; gravar();
try {
  const { id: container } = await chamar('/me/media', comColab({ image_url: imagem, caption: legenda }, 'card'));
  for (let i = 0; i < 20; i++) {   // a Meta baixa e processa a imagem antes de deixar publicar
    const { status_code } = await chamar(`/${container}`, { fields: 'status_code' }, 'GET');
    if (status_code === 'FINISHED') break;
    if (status_code === 'ERROR' || status_code === 'EXPIRED') throw new Error(`container ${status_code}`);
    await new Promise(r => setTimeout(r, 3000));
  }
  const { id } = await chamar('/me/media_publish', { creation_id: container });
  console.log(`${dia} ${brasilia.hour}h · publicado (mídia ${id})`);
} catch (e) {
  console.error(`${dia} ${brasilia.hour}h · falhou: ${e.message}`);
  novoEstado.ultimo = estado.ultimo; gravar(); falhou = true;
}
}


// Reel: o Instagram baixa o vídeo do endereço público e processa (pode levar alguns minutos)
async function publicarReel(chave, url, texto, capaUrl, rotulo) {
  novoEstado[chave] = dia; gravar();
  try {
    const { id: container } = await chamar('/me/media', comColab({ media_type: 'REELS', video_url: url, caption: texto, share_to_feed: 'true', ...(capaUrl && { cover_url: capaUrl }) }, chave));
    for (let i = 0; i < 60; i++) {
      const { status_code } = await chamar(`/${container}`, { fields: 'status_code' }, 'GET');
      if (status_code === 'FINISHED') break;
      if (status_code === 'ERROR' || status_code === 'EXPIRED') throw new Error(`reel ${status_code}`);
      await new Promise(r => setTimeout(r, 5000));
    }
    const { id } = await chamar('/me/media_publish', { creation_id: container });
    console.log(`${dia} ${brasilia.hour}h · ${rotulo} publicado (mídia ${id})`);
  } catch (e) {
    novoEstado[chave] = estado[chave]; gravar(); falhou = true;
    console.error(`${dia} ${brasilia.hour}h · ${rotulo} falhou: ${e.message}`);
  }
}
if (fazReel) await publicarReel('reel', video, legenda, capa, 'reel');
for (const e of fazExtras) await publicarReel(e.chave, e.video, e.legenda, e.capa, `reel extra ${e.chave.slice(4)}`);
if (falhou) process.exit(1);
