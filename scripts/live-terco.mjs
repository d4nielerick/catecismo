#!/usr/bin/env node
/**
 * scripts/live-terco.mjs — lives diárias no YouTube (Liturgia Diária): Terço da Misericórdia às 15h e às 3h e Terço mariano (mistérios do dia) às 18h, de Brasília.
 * Roda no host da VPS pelo cron, aos 50 min de toda hora (o cron segue o fuso de Berlim; o script decide pela hora de Brasília):
 *
 *   50 * * * * cd /opt/mediaserver/catecismo && node scripts/live-terco.mjs >> /var/log/live-terco.log 2>&1
 *
 * Se a próxima hora cheia em Brasília é uma das HORAS: cria a transmissão agendada para HH:00 (aparece como "Em breve" e
 * avisa os inscritos), põe a capa, liga ao stream fixo do canal e, às HH:00, transmite o vídeo pronto com o ffmpeg
 * (-re, sem recodificar). A transmissão começa sozinha quando o sinal chega e termina sozinha no fim do vídeo.
 *
 *   node scripts/live-terco.mjs --agora     # transmite já (teste), sem esperar a hora
 *   node scripts/live-terco.mjs --agora --nao-listado   # teste: só quem tem o link vê
 *   node scripts/live-terco.mjs --ensaio    # só mostra o que faria
 *
 * Credenciais: YT_CREDENCIAIS (padrão /opt/mediaserver/apoio-dados/youtube.json, o mesmo do publicar-youtube.mjs).
 * Vídeo e capa: LIVE_DIR (padrão /opt/mediaserver/lives/), fora do rsync do site. A chave do stream nunca é impressa.
 * Exige o canal liberado para lives (youtube.com/features).
 */
import fs from 'node:fs';
import { spawn } from 'node:child_process';
import { hojeBrasilia, avisar } from './lib-vigia.mjs';

const HORAS = [15, 3, 18];   // 15h e 3h: Terço da Misericórdia; 18h: Terço mariano com os mistérios do dia
const DIR = process.env.LIVE_DIR || '/opt/mediaserver/lives';
const ESTADO = `${DIR}/estado.json`;
const YT = process.env.YT_CREDENCIAIS || '/opt/mediaserver/apoio-dados/youtube.json';
const agora = process.argv.includes('--agora'), ensaio = process.argv.includes('--ensaio');
const log = (...a) => console.log(new Date().toISOString(), ...a);
const espera = ms => new Promise(r => setTimeout(r, ms));

// próxima hora cheia em Brasília
const prox = new Date(Math.ceil(Date.now() / 3600e3) * 3600e3);
const iHora = process.argv.indexOf('--hora');   // teste: --agora --hora 18
const { dia, hora } = iHora > 0 ? { ...hojeBrasilia(prox), hora: +process.argv[iHora + 1] } : hojeBrasilia(prox);
if (!agora && !HORAS.includes(hora)) process.exit(0);
const inicio = agora ? new Date(Date.now() + 60e3) : prox;
// Terço mariano: mistérios do dia da semana (gozosos seg/sáb, dolorosos ter/sex, gloriosos qua/dom, luminosos qui)
const SEMANA = ['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado'];
const MIST = ['gloriosos', 'gozosos', 'dolorosos', 'gloriosos', 'luminosos', 'dolorosos', 'gozosos'];
const ds = new Date(`${dia}T12:00:00Z`).getUTCDay();
const mariano = hora === 18, mist = MIST[ds];
const NOME = mariano ? 'Terço mariano' : 'Terço da Misericórdia';
const VIDEO = mariano ? `${DIR}/rosario-${mist}.mp4` : `${DIR}/terco-misericordia-live.mp4`;
const CAPA = mariano ? `${DIR}/capa-${mist}${mist === 'luminosos' ? '' : '-azul'}.jpg` : `${DIR}/capa-misericordia.jpg`;
const DESCRICAO = mariano ? `${DIR}/descricao-${mist}.txt` : `${DIR}/descricao-misericordia.txt`;
const titulo = mariano ? `Terço de hoje · Mistérios ${mist[0].toUpperCase() + mist.slice(1)} · ${SEMANA[ds]}, 18h · Santo Rosário ao vivo`
  : hora === 3 ? 'Terço da Misericórdia · 3h da madrugada · Jesus, eu confio em vós'
  : 'Terço da Misericórdia · 15h, a Hora da Misericórdia · Jesus, eu confio em vós';
if (ensaio) { log('ensaio:', titulo, 'início', inicio.toISOString(), fs.existsSync(VIDEO) ? 'vídeo ok' : 'SEM VÍDEO'); process.exit(0); }

const TAGS = ['terço da misericórdia', 'divina misericórdia', 'santa faustina', 'terço rezado', 'terço ao vivo',
  'jesus eu confio em vós', 'oração', 'reza', 'liturgia diária'];
const TAGS_MARIANO = ['terço', 'terço de hoje', 'santo terço', 'terço mariano', 'rosário', 'santo rosário', 'terço ao vivo',
  'terço rezado', 'nossa senhora', 'oração', 'reza', 'oração da noite', 'terço das 18h', 'ave maria', 'liturgia diária'];
const TAGS_HORA = { 15: ['hora da misericórdia', 'oração das 15h', 'terço das 15h'],
  3: ['oração da madrugada', 'terço da madrugada', 'oração para ansiedade', 'ansiedade', 'solidão', 'oração para dormir', 'oração das 3h'] };
const metadados = (title, description, h) => ({ title, description, categoryId: '29',
  defaultLanguage: 'pt-BR', defaultAudioLanguage: 'pt-BR', tags: h === 18 ? [...TAGS_MARIANO, `mistérios ${mist}`] : [...TAGS, ...(TAGS_HORA[h] || [])] });

async function token() {
  const c = JSON.parse(fs.readFileSync(YT, 'utf8'));
  const r = await (await fetch(c.token_uri || 'https://oauth2.googleapis.com/token', { method: 'POST',
    body: new URLSearchParams({ client_id: c.client_id, client_secret: c.client_secret, refresh_token: c.refresh_token, grant_type: 'refresh_token' }) })).json();
  if (!r.access_token) throw new Error(`token recusado (${r.error})`);
  return r.access_token;
}

async function principal() {
  const tok = await token();
  const api = async (metodo, rota, q, corpo, tipo = 'application/json') => {
    const r = await fetch(`https://www.googleapis.com/${rota}?${new URLSearchParams(q)}`, { method: metodo,
      headers: { Authorization: `Bearer ${tok}`, 'Content-Type': tipo }, body: corpo && (tipo === 'application/json' ? JSON.stringify(corpo) : corpo) });
    const j = r.status === 204 ? {} : await r.json();
    if (j.error) throw new Error(`${rota}: ${j.error.message}`);
    return j;
  };
  // stream fixo (uma chave para todas as lives), guardado no estado
  const est = fs.existsSync(ESTADO) ? JSON.parse(fs.readFileSync(ESTADO, 'utf8')) : {};
  let stream = est.stream && (await api('GET', 'youtube/v3/liveStreams', { part: 'cdn', id: est.stream })).items?.[0];
  if (!stream) {
    stream = await api('POST', 'youtube/v3/liveStreams', { part: 'snippet,cdn,contentDetails' },
      { snippet: { title: 'Terço (VPS)' }, cdn: { ingestionType: 'rtmp', resolution: 'variable', frameRate: 'variable' }, contentDetails: { isReusable: true } });
    est.stream = stream.id; fs.writeFileSync(ESTADO, JSON.stringify(est));
  }
  const b = await api('POST', 'youtube/v3/liveBroadcasts', { part: 'snippet,status,contentDetails' }, {
    snippet: { title: titulo, description: fs.readFileSync(DESCRICAO, 'utf8'), scheduledStartTime: inicio.toISOString() },
    status: { privacyStatus: process.argv.includes('--nao-listado') ? 'unlisted' : 'public', selfDeclaredMadeForKids: false },
    contentDetails: { enableAutoStart: true, enableAutoStop: false, enableDvr: true, recordFromStart: true, latencyPreference: 'normal' } });
  log('transmissão criada', `https://youtu.be/${b.id}`, titulo);
  await api('POST', 'youtube/v3/liveBroadcasts/bind', { part: 'id', id: b.id, streamId: stream.id });
  // a transmissão nasce sem tags, em pt-PT e em "Entretenimento": acerta pelo vídeo (videos.update)
  // o YouTube às vezes recusa (Forbidden) logo depois de criar; o que falhar é tentado de novo no fim da live
  const aplicaTags = async () => { try { await api('PUT', 'youtube/v3/videos', { part: 'snippet' }, { id: b.id, snippet: metadados(titulo, fs.readFileSync(DESCRICAO, 'utf8'), hora) }); return true; }
    catch (e) { log('tags/idioma não aplicados:', e.message); return false; } };
  const aplicaCapa = async () => { try { await api('POST', 'upload/youtube/v3/thumbnails/set', { videoId: b.id }, fs.readFileSync(CAPA), 'image/jpeg'); return true; }
    catch (e) { log('capa não aplicada:', e.message); return false; } };
  let tagsOk = await aplicaTags(), capaOk = await aplicaCapa();
  const ing = stream.cdn.ingestionInfo;
  await espera(Math.max(0, inicio - Date.now() - 15e3));
  // sem autoStop: uma queda curta do RTMP não encerra a live (26/11, 3h: o YouTube derrubou a conexão aos 8 min e a
  // live acabou ali). Envio por RTMPS desde 13/12/2026 (pelo RTMP o YouTube derrubava 28 de 35 lives). Se o ffmpeg cair, volta a transmitir do ponto em que parou (5 s antes), até 6 vezes; no fim, o
  // script encerra a transmissão.
  let pos = 0, tentativas = 0, cod;
  while (true) {
    log(pos ? `retomando em ${pos.toFixed(0)} s (tentativa ${tentativas})` : 'transmitindo');
    const ini = Date.now();
    const ff = spawn('ffmpeg', ['-v', 'error', ...(pos ? ['-ss', pos.toFixed(1)] : []), '-re', '-i', VIDEO, '-c', 'copy', '-f', 'flv',
      `${ing.rtmpsIngestionAddress || ing.ingestionAddress}/${ing.streamName}`], { stdio: ['ignore', 'inherit', 'inherit'] });
    cod = await new Promise(r => ff.on('close', r));
    if (cod !== 0) log(`queda depois de ${((Date.now() - ini) / 1e3).toFixed(0)} s de envio (vídeo em ${(pos + (Date.now() - ini) / 1e3).toFixed(0)} s), saída ${cod}`);
    if (cod === 0 || ++tentativas > 6) break;
    pos = Math.max(0, pos + (Date.now() - ini) / 1e3 - 5);
    await espera(5e3);
  }
  await espera(20e3);   // deixa o YouTube receber o fim antes de encerrar
  try { await api('POST', 'youtube/v3/liveBroadcasts/transition', { broadcastStatus: 'complete', id: b.id, part: 'status' }); }
  catch (e) { log('não encerrou pela API:', e.message); }
  if (!tagsOk && (tagsOk = await aplicaTags())) log('tags/idioma aplicados no fim');
  if (!capaOk && (capaOk = await aplicaCapa())) log('capa aplicada no fim');
  if (cod !== 0) throw new Error(`ffmpeg saiu com ${cod} depois de ${tentativas - 1} retomadas`);
  log('fim da transmissão', `https://youtu.be/${b.id}`);
}

try { await principal(); }
catch (e) {
  log('FALHOU', e.message);
  await avisar(`⚠️ Live do ${NOME} (${String(hora).padStart(2, '0')}h) falhou: ${e.message}`);
  process.exit(1);
}
