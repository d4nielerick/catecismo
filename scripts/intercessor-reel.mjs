#!/usr/bin/env node
/**
 * Grava o link do Reel "tire um print" (santo intercessor 2027) em data/intercessor-reel.json, que a página
 * /intercessor/ lê ao abrir para os botões do WhatsApp mandarem o Reel.
 *
 * Acha o id da mídia no log do publicador (/var/log/instagram-liturgia.log, linha
 * "AAAA-MM-DD HHh · reel extra[ N] publicado (mídia <id>)" do dia indicado) e pede o permalink à API do Instagram
 * com IG_LITURGIA_TOKEN (nunca impresso). Se o arquivo já tem url, não faz nada: pode rodar várias vezes.
 *
 *   IG_LITURGIA_TOKEN=… node scripts/intercessor-reel.mjs --dia 2026-12-14 [--log /var/log/instagram-liturgia.log]
 *   … --midia <id>      usa este id em vez de procurar no log
 *   … --ensaio          mostra o que gravaria, sem gravar
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const ARQUIVO = path.join(RAIZ, 'data', 'intercessor-reel.json');
const API = 'https://graph.instagram.com/v23.0';

const arg = nome => { const i = process.argv.indexOf(`--${nome}`); return i > 0 ? process.argv[i + 1] : undefined; };
const ensaio = process.argv.includes('--ensaio');
const dia = arg('dia');
const log = arg('log') || '/var/log/instagram-liturgia.log';
if (!/^\d{4}-\d{2}-\d{2}$/.test(dia || '')) { console.error('use --dia AAAA-MM-DD'); process.exit(2); }

const atual = JSON.parse(fs.readFileSync(ARQUIVO, 'utf8'));
if (atual.url) { console.log(`já tem o Reel: ${atual.url}`); process.exit(0); }

let midia = arg('midia');
if (!midia) {
  const linhas = fs.existsSync(log) ? fs.readFileSync(log, 'utf8').split('\n') : [];
  const re = new RegExp(`^${dia} \\d+h · reel extra(?: \\d)? publicado \\(mídia (\\d+)\\)`);
  midia = linhas.map(l => l.match(re)?.[1]).filter(Boolean).pop();
  if (!midia) { console.log(`${dia}: reel extra ainda não publicado`); process.exit(0); }
}

const token = process.env.IG_LITURGIA_TOKEN;
if (!token) { console.error('IG_LITURGIA_TOKEN ausente'); process.exit(1); }
const r = await fetch(`${API}/${midia}?fields=permalink,media_type&access_token=${encodeURIComponent(token)}`);
const d = await r.json().catch(() => ({}));
if (!r.ok || !d.permalink) { console.error(`API: ${r.status} ${d.error?.message || 'sem permalink'}`); process.exit(1); }
if (!/^https:\/\/(www\.)?instagram\.com\/(reel|p)\//.test(d.permalink)) { console.error(`permalink inesperado: ${d.permalink}`); process.exit(1); }

const novo = { ...atual, url: d.permalink, midia, gravado: new Date().toISOString() };
if (ensaio) { console.log('gravaria:', novo); process.exit(0); }
fs.writeFileSync(ARQUIVO, JSON.stringify(novo, null, 2) + '\n');
console.log(`${dia}: Reel gravado em data/intercessor-reel.json: ${d.permalink}`);
