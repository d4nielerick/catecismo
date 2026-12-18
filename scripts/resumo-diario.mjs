#!/usr/bin/env node
/**
 * scripts/resumo-diario.mjs — resumo diário de desempenho do Instagram (@liturgia_hoje) e do YouTube
 * (Liturgia Diária) no Telegram, pelo Haddock (lib-vigia.mjs). Roda na VPS, no host, de manhã; sem IA.
 *
 *   node scripts/resumo-diario.mjs            # monta e manda
 *   node scripts/resumo-diario.mjs --ensaio   # monta e imprime (não grava o retrato do dia)
 *
 * Conta "ontem" no fuso de Brasília. Seguidores, inscritos e visualizações são comparados com o retrato
 * guardado na execução anterior (RESUMO_ESTADO, padrão /var/lib/resumo-diario.json); no primeiro dia não há
 * variação. Instagram: IG_LITURGIA_TOKEN do ambiente ou de /opt/mediaserver/.env. YouTube: YT_CREDENCIAIS
 * (padrão /opt/mediaserver/apoio-dados/youtube.json, o mesmo do publicar-youtube.mjs). Nenhum token é impresso.
 * Os números públicos do YouTube chegam com algumas horas de atraso e os inscritos vêm arredondados.
 */
import fs from 'node:fs';
import { hojeBrasilia, somaDias, avisar, dataCurta } from './lib-vigia.mjs';

const ENV = '/opt/mediaserver/.env';
const ESTADO = process.env.RESUMO_ESTADO || '/var/lib/resumo-diario.json';
const YT = process.env.YT_CREDENCIAIS || '/opt/mediaserver/apoio-dados/youtube.json';
const ensaio = process.argv.includes('--ensaio');
const { dia: hoje } = hojeBrasilia();
const ontem = somaDias(hoje, -1);
const fmt = n => Number(n || 0).toLocaleString('pt-BR');
const delta = (agora, antes) => (antes == null ? '' : ` (${agora - antes >= 0 ? '+' : ''}${fmt(agora - antes)})`);
const diaBr = ts => hojeBrasilia(new Date(ts)).dia;
const primeiraLinha = (t, n = 60) => {
  const l = (t || '').split('\n')[0].trim();
  return l.length > n ? `${l.slice(0, n - 1)}…` : l;
};
const ler = (arq, padrao = {}) => { try { return JSON.parse(fs.readFileSync(arq, 'utf8')); } catch { return padrao; } };
const antes = ler(ESTADO);
const retrato = { dia: hoje, ig: {}, yt: { videos: {} } };
const secoes = [];

// ── Instagram ────────────────────────────────────────────────────────────────
const tokenIg = process.env.IG_LITURGIA_TOKEN
  || (fs.existsSync(ENV) && fs.readFileSync(ENV, 'utf8').match(/^IG_LITURGIA_TOKEN=["']?([^"'\n]+)/m)?.[1]);
if (tokenIg) {
  const API = 'https://graph.instagram.com/v23.0';
  const get = async (rota, params) => {
    const r = await fetch(`${API}${rota}?${new URLSearchParams({ ...params, access_token: tokenIg })}`);
    const j = await r.json();
    if (!r.ok || j.error) throw new Error(j.error?.message || r.status);
    return j;
  };
  const insights = async (id, metricas) => {
    try {
      const { data } = await get(`/${id}/insights`, { metric: metricas });
      return Object.fromEntries(data.map(x => [x.name, x.values?.[0]?.value ?? x.total_value?.value ?? 0]));
    } catch { return {}; }
  };
  try {
    const conta = await get('/me', { fields: 'followers_count,media_count' });
    retrato.ig.seguidores = conta.followers_count;
    const { data: midias = [] } = await get('/me/media', {
      fields: 'id,timestamp,media_product_type,caption,like_count,comments_count', limit: '30' });
    const tipo = m => (m.media_product_type === 'REELS' ? 'Reel' : 'card');
    const linhas = ['📸 Instagram @liturgia_hoje',
      `• ${fmt(conta.followers_count)} seguidores${delta(conta.followers_count, antes.ig?.seguidores)}`];

    // alcance e visitas ao perfil do dia (conta inteira); a Meta às vezes não devolve: aí fica de fora
    try {
      const desde = Math.floor(new Date(`${ontem}T03:00:00Z`) / 1000), ate = desde + 86400;
      const { data } = await get('/me/insights', { metric: 'reach,profile_views,accounts_engaged', period: 'day',
        metric_type: 'total_value', since: String(desde), until: String(ate) });
      const v = Object.fromEntries(data.map(x => [x.name, x.total_value?.value ?? x.values?.[0]?.value ?? 0]));
      linhas.push(`• ontem: alcance ${fmt(v.reach)} · visitas ao perfil ${fmt(v.profile_views)} · contas que interagiram ${fmt(v.accounts_engaged)}`);
    } catch { /* métrica da conta indisponível */ }

    const deOntem = midias.filter(m => diaBr(m.timestamp) === ontem);
    if (deOntem.length) linhas.push('', 'Posts de ontem:');
    for (const m of deOntem.reverse()) {
      const v = await insights(m.id, 'reach,views,saved,shares');
      linhas.push(`• ${tipo(m)} "${primeiraLinha(m.caption, 45)}": ${fmt(v.views)} visualizações · alcance ${fmt(v.reach)} · ❤️ ${fmt(m.like_count)} · 💬 ${fmt(m.comments_count)} · salvos ${fmt(v.saved)} · compart. ${fmt(v.shares)}`);
    }
    if (!deOntem.length) linhas.push('• nenhum post ontem');

    // melhor dos últimos 7 dias, por visualizações
    const semana = midias.filter(m => Date.now() - new Date(m.timestamp) < 7 * 864e5);
    let melhor = null;
    for (const m of semana) {
      const v = await insights(m.id, 'views');
      if (!melhor || (v.views || 0) > melhor.views) melhor = { ...m, views: v.views || 0 };
    }
    if (melhor?.views) linhas.push('', `🏆 Melhor dos 7 dias: ${tipo(melhor)} de ${dataCurta(diaBr(melhor.timestamp), hoje)}, ${fmt(melhor.views)} visualizações: "${primeiraLinha(melhor.caption, 50)}"`);
    secoes.push(linhas.join('\n'));
  } catch (e) {
    secoes.push(`📸 Instagram: não consegui ler (${e.message})`);
  }
}

// ── YouTube ──────────────────────────────────────────────────────────────────
const yt = ler(YT, null);
if (yt?.refresh_token) {
  try {
    const t = await (await fetch(yt.token_uri || 'https://oauth2.googleapis.com/token', { method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: yt.client_id, client_secret: yt.client_secret, refresh_token: yt.refresh_token, grant_type: 'refresh_token' }) })).json();
    if (!t.access_token) throw new Error(`token recusado (${t.error})`);
    const get = async (rota, params) => {
      const r = await fetch(`https://www.googleapis.com/youtube/v3/${rota}?${new URLSearchParams(params)}`, { headers: { Authorization: `Bearer ${t.access_token}` } });
      const j = await r.json();
      if (!r.ok || j.error) throw new Error(j.error?.message || r.status);
      return j;
    };
    const { items: [canal] } = await get('channels', { part: 'snippet,statistics,contentDetails', mine: 'true' });
    const st = canal.statistics;
    retrato.yt.inscritos = +st.subscriberCount;
    retrato.yt.views = +st.viewCount;
    const uploads = canal.contentDetails.relatedPlaylists.uploads;
    const { items: lista = [] } = await get('playlistItems', { part: 'contentDetails', playlistId: uploads, maxResults: '50' });
    const ids = lista.map(i => i.contentDetails.videoId);
    const { items: videos = [] } = ids.length ? await get('videos', { part: 'snippet,statistics,status', id: ids.join(',') }) : {};
    for (const v of videos) retrato.yt.videos[v.id] = +v.statistics.viewCount || 0;

    const linhas = [`▶️ YouTube ${canal.snippet.title}`,
      `• ${fmt(st.subscriberCount)} inscritos${delta(+st.subscriberCount, antes.yt?.inscritos)} · ${fmt(st.viewCount)} visualizações no total${delta(+st.viewCount, antes.yt?.views)}`];
    const deOntem = videos.filter(v => diaBr(v.snippet.publishedAt) === ontem);
    if (deOntem.length) linhas.push('', 'Vídeos de ontem:');
    for (const v of deOntem) {
      const s = v.statistics, priv = v.status.privacyStatus !== 'public' ? (v.status.publishAt ? ' (🗓 agendado)' : ' (🔒 não está público)') : '';
      linhas.push(`• "${primeiraLinha(v.snippet.title, 50)}"${priv}: ${fmt(s.viewCount)} visualizações · 👍 ${fmt(s.likeCount)} · 💬 ${fmt(s.commentCount)}`);
    }
    if (!deOntem.length) linhas.push('• nenhum vídeo ontem');
    // quem mais ganhou visualizações desde o retrato anterior
    if (antes.yt?.videos) {
      const ganhos = videos.map(v => ({ v, g: (+v.statistics.viewCount || 0) - (antes.yt.videos[v.id] ?? 0) }))
        .filter(x => x.g > 0).sort((a, b) => b.g - a.g).slice(0, 3);
      if (ganhos.length) linhas.push('', '🔥 Mais vistos nas últimas 24 h:', ...ganhos.map(({ v, g }) => `• +${fmt(g)} "${primeiraLinha(v.snippet.title, 50)}"`));
    }
    // agendado = privado com data de publicação marcada (os horizontais); travado = privado sem data
    const agendados = videos.filter(v => v.status.privacyStatus !== 'public' && v.status.publishAt).length;
    // travado = privado sem data, enviado nos últimos 3 dias (os privados de propósito, mais antigos, não entram)
    const travados = videos.filter(v => v.status.privacyStatus !== 'public' && !v.status.publishAt
      && Date.now() - new Date(v.snippet.publishedAt) < 3 * 864e5).length;
    if (agendados) linhas.push('', `🗓 ${agendados} vídeo(s) agendados`);
    if (travados) linhas.push(`⚠️ ${travados} vídeo(s) privados sem agendamento: conferir no YouTube Studio`);
    secoes.push(linhas.join('\n'));
  } catch (e) {
    secoes.push(`▶️ YouTube: não consegui ler (${e.message})`);
  }
}

const texto = `📊 Resumo de ${dataCurta(ontem, hoje)}\n\n${secoes.join('\n\n')}`;
const ok = await avisar(texto, { ensaio });
if (!ensaio && ok) fs.writeFileSync(ESTADO, JSON.stringify(retrato));
console.log(`${hoje} · resumo diário ${ensaio ? 'impresso' : ok ? 'enviado' : 'FALHOU'}`);
if (!ok) process.exit(1);
