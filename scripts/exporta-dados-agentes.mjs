#!/usr/bin/env node
/**
 * scripts/exporta-dados-agentes.mjs — exporta, de hora em hora, os números e o estado do projeto para uma pasta
 * que os agentes do OpenBot (usuário `openbot` da VPS, sem acesso ao Docker nem ao banco) só leem.
 * Roda no host da VPS como root, pelo cron:
 *
 *   40 * * * * cd /opt/mediaserver/catecismo && /usr/bin/node scripts/exporta-dados-agentes.mjs >> /var/log/exporta-dados-agentes.log 2>&1
 *
 * Saída em DADOS_AGENTES (padrão /var/lib/openbot-dados), grupo `openbot`, só leitura para o grupo:
 *   site.json        Umami: visitas por dia (28 dias, com e sem Lorena), páginas, origens, cidades, aparelhos, eventos
 *   instagram.json   @liturgia_hoje pela API: conta por dia (28 dias), últimos 40 posts com métricas, público
 *   semanal.txt      resumo-semanal.mjs --ensaio (visitas 7 dias, push, Instagram, conteúdo pronto até)
 *   redes.txt        resumo-diario.mjs --ensaio (Instagram e YouTube de ontem)
 *   saude.txt        saude-liturgia.mjs --ensaio
 *   videos.txt       Reels que entraram nas últimas 26 h e a semana de Reels (com extras, .json e capas)
 *   logs.txt         fim dos logs das lives, do publicador do Instagram e do push
 *   atualizado.txt   quando foi a última exportação
 * Nenhum token é lido para cá: os scripts de origem já não imprimem segredos.
 */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const SAIDA = process.env.DADOS_AGENTES || '/var/lib/openbot-dados';
const GRUPO = process.env.DADOS_AGENTES_GRUPO || 'openbot';
const REELS = path.join(RAIZ, 'liturgiadiaria', 'instagram', 'reels');
fs.mkdirSync(SAIDA, { recursive: true });

function grava(nome, conteudo) {
  const final = path.join(SAIDA, nome), tmp = `${final}.tmp`;
  fs.writeFileSync(tmp, conteudo);
  fs.chmodSync(tmp, 0o640);
  try { execFileSync('chgrp', [GRUPO, tmp]); } catch { /* grupo ainda não existe */ }
  fs.renameSync(tmp, final);
}
const roda = (cmd, args, opts = {}) => {
  try { return execFileSync(cmd, args, { cwd: RAIZ, encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'], timeout: 180e3, ...opts }); }
  catch (e) { return `(falhou: ${String(e.stderr || e.message).split('\n').filter(Boolean).slice(-2).join(' | ')})\n${e.stdout || ''}`; }
};

// ── Umami ────────────────────────────────────────────────────────────────────
function sql(consulta) {
  const saida = execFileSync('docker', ['exec', '-i', 'umami-db', 'sh', '-c', 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -At -F "|" -v ON_ERROR_STOP=1'],
    { input: consulta, encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'] });
  return saida.trim().split('\n').filter(Boolean).map(l => l.split('|'));
}
try {
  const base = `from website_event e join session s on s.session_id = e.session_id and s.website_id = e.website_id`;
  const fora = `coalesce(s.city, '') <> 'Lorena'`;
  const lit = `e.url_path like '/liturgiadiaria%'`;
  const dia = `(e.created_at at time zone 'America/Sao_Paulo')::date`;
  const ult = n => `e.created_at >= now() - interval '${n} days'`;
  const tabela = (linhas, campos) => linhas.map(l => Object.fromEntries(campos.map((c, i) => [c, /^-?\d+$/.test(l[i] ?? '') ? +l[i] : l[i]])));
  const site = {
    geradoEm: new Date().toISOString(),
    nota: 'Umami de santadoutrina.com. "fora" = sem as visitas de Lorena (a cidade do Daniel). Visitas = sessões distintas.',
    porDia: tabela(sql(`select ${dia}, count(distinct e.session_id) filter (where e.event_type = 1),
        count(distinct e.session_id) filter (where e.event_type = 1 and ${fora}), count(*) filter (where e.event_type = 1),
        count(distinct e.session_id) filter (where e.event_type = 1 and ${lit}),
        count(distinct e.session_id) filter (where e.event_type = 1 and ${lit} and ${fora})
      ${base} where ${ult(28)} group by 1 order by 1;`), ['dia', 'visitas', 'visitasFora', 'paginas', 'liturgia', 'liturgiaFora']),
    paginas7d: tabela(sql(`select e.url_path, count(distinct e.session_id), count(*) ${base}
      where ${ult(7)} and e.event_type = 1 and ${fora} group by 1 order by 2 desc limit 30;`), ['pagina', 'visitas', 'vistas']),
    origens7d: tabela(sql(`select coalesce(nullif(e.referrer_domain, ''), '(direto)'), count(distinct e.session_id) ${base}
      where ${ult(7)} and e.event_type = 1 and ${fora} and coalesce(e.referrer_domain, '') not like '%santadoutrina%' group by 1 order by 2 desc limit 20;`), ['origem', 'visitas']),
    cidades7d: tabela(sql(`select coalesce(s.city, '?'), coalesce(s.country, '?'), count(distinct e.session_id) ${base}
      where ${ult(7)} and e.event_type = 1 group by 1, 2 order by 3 desc limit 20;`), ['cidade', 'pais', 'visitas']),
    aparelhos7d: tabela(sql(`select coalesce(s.device, '?'), coalesce(s.os, '?'), coalesce(s.browser, '?'), count(distinct e.session_id) ${base}
      where ${ult(7)} and e.event_type = 1 and ${fora} group by 1, 2, 3 order by 4 desc limit 15;`), ['aparelho', 'sistema', 'navegador', 'visitas']),
    eventos7d: tabela(sql(`select e.event_name, count(*), count(distinct e.session_id) filter (where ${fora}) ${base}
      where ${ult(7)} and e.event_type = 2 group by 1 order by 2 desc limit 40;`), ['evento', 'total', 'sessoesFora']),
    eventosPorDia14d: tabela(sql(`select ${dia}, e.event_name, count(*) ${base}
      where ${ult(14)} and e.event_type = 2 group by 1, 2 order by 1, 2;`), ['dia', 'evento', 'total']),
  };
  grava('site.json', JSON.stringify(site, null, 1));
} catch (e) {
  grava('site.json', JSON.stringify({ geradoEm: new Date().toISOString(), erro: `não consegui ler o Umami: ${String(e.message).split('\n')[0]}` }));
}

// ── Instagram @liturgia_hoje (API oficial, com o token do publicador; o token não sai daqui) ──
try {
  const tok = process.env.IG_LITURGIA_TOKEN
    || fs.readFileSync('/opt/mediaserver/.env', 'utf8').match(/^IG_LITURGIA_TOKEN=["']?([^"'\n]+)/m)?.[1];
  if (!tok) throw new Error('sem IG_LITURGIA_TOKEN');
  const API = 'https://graph.instagram.com/v23.0';
  const get = async (rota, params = {}) => {
    const r = await fetch(`${API}${rota}?${new URLSearchParams({ ...params, access_token: tok })}`);
    const j = await r.json();
    if (!r.ok || j.error) throw new Error(j.error?.message || `HTTP ${r.status}`);
    return j;
  };
  const valor = x => x.total_value?.value ?? x.values?.[0]?.value ?? null;
  const diaBr = t => new Date(t).toLocaleDateString('sv-SE', { timeZone: 'America/Sao_Paulo' });
  const conta = await get('/me', { fields: 'username,followers_count,follows_count,media_count' });

  // conta por dia (28 dias); dias com mais de 3 dias não mudam mais: ficam num cache
  const CACHE = '/var/lib/exporta-dados-agentes-ig.json';
  let cache = {};
  try { cache = JSON.parse(fs.readFileSync(CACHE, 'utf8')); } catch { /* primeiro uso */ }
  const metricas = 'reach,views,profile_views,accounts_engaged,total_interactions,likes,comments,shares,saves,follows_and_unfollows,website_clicks';
  const porDia = [];
  for (let i = 28; i >= 1; i--) {
    const dia = diaBr(Date.now() - i * 864e5);
    if (!cache[dia] || i <= 3) {
      const desde = Math.floor(new Date(`${dia}T03:00:00Z`) / 1000);
      try {
        const { data } = await get('/me/insights', { metric: metricas, period: 'day', metric_type: 'total_value', since: String(desde), until: String(desde + 86400) });
        cache[dia] = Object.fromEntries(data.map(x => [x.name, valor(x)]));
      } catch (e) { cache[dia] = { erro: e.message }; }
    }
    porDia.push({ dia, ...cache[dia] });
  }
  for (const d of Object.keys(cache)) if (d < porDia[0].dia) delete cache[d];
  fs.writeFileSync(CACHE, JSON.stringify(cache));
  try {   // seguidores novos por dia (a Meta só dá os últimos 30 dias)
    const ate = Math.floor(Date.now() / 1000);
    const { data } = await get('/me/insights', { metric: 'follower_count', period: 'day', since: String(ate - 29 * 86400), until: String(ate) });
    for (const v of data[0]?.values || []) {
      const d = porDia.find(x => x.dia === diaBr(new Date(v.end_time) - 864e5));
      if (d) d.novosSeguidores = v.value;
    }
  } catch { /* indisponível */ }

  // posts recentes, com as métricas de cada um
  const { data: midias = [] } = await get('/me/media', { fields: 'id,timestamp,media_type,media_product_type,caption,permalink,like_count,comments_count', limit: '40' });
  const posts = [];
  for (const m of midias) {
    const reel = m.media_product_type === 'REELS';
    let ins = {};
    try {
      const { data } = await get(`/${m.id}/insights`, { metric: reel
        ? 'reach,views,saved,shares,total_interactions,ig_reels_avg_watch_time'
        : 'reach,views,saved,shares,total_interactions,profile_visits,follows' });
      ins = Object.fromEntries(data.map(x => [x.name, valor(x)]));
    } catch { /* métrica indisponível para este tipo */ }
    if (ins.ig_reels_avg_watch_time != null) { ins.tempoMedioAssistidoSeg = +(ins.ig_reels_avg_watch_time / 1000).toFixed(1); delete ins.ig_reels_avg_watch_time; }
    posts.push({ quando: new Date(m.timestamp).toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo' }), tipo: reel ? 'Reel' : m.media_type === 'CAROUSEL_ALBUM' ? 'carrossel' : 'card',
      legenda: (m.caption || '').split('\n')[0].slice(0, 90), link: m.permalink, curtidas: m.like_count, comentarios: m.comments_count, ...ins });
  }

  // público (seguidores): cidade, idade, gênero
  const publico = {};
  for (const b of ['city', 'age', 'gender']) {
    try {
      const { data } = await get('/me/insights', { metric: 'follower_demographics', period: 'lifetime', timeframe: 'this_month', metric_type: 'total_value', breakdown: b });
      publico[b] = (data[0]?.total_value?.breakdowns?.[0]?.results || []).map(r => ({ [b]: r.dimension_values?.[0], seguidores: r.value }))
        .sort((x, y) => y.seguidores - x.seguidores).slice(0, 15);
    } catch { /* precisa de 100+ seguidores; indisponível às vezes */ }
  }

  grava('instagram.json', JSON.stringify({
    geradoEm: new Date().toISOString(),
    nota: 'Instagram @liturgia_hoje pela API oficial. porDia = conta inteira no dia (Brasília); posts = últimos 40, métricas acumuladas desde a publicação; tempoMedioAssistidoSeg só em Reels.',
    conta: { usuario: conta.username, seguidores: conta.followers_count, seguindo: conta.follows_count, posts: conta.media_count },
    porDia, posts, publico,
  }, null, 1));
} catch (e) {
  grava('instagram.json', JSON.stringify({ geradoEm: new Date().toISOString(), erro: `não consegui ler o Instagram: ${e.message}` }));
}

// ── Resumos já existentes, em modo de ensaio (imprimem sem mandar ao Telegram) ──
grava('semanal.txt', roda('node', ['scripts/resumo-semanal.mjs', '--ensaio']));
grava('redes.txt', roda('node', ['scripts/resumo-diario.mjs', '--ensaio']));
grava('saude.txt', roda('node', ['scripts/saude-liturgia.mjs', '--ensaio']));

// ── Vídeos: o que entrou e a semana de Reels ─────────────────────────────────
try {
  const agora = Date.now(), linhas = ['Entraram nas últimas 26 h:'];
  const arquivos = [...fs.readdirSync(REELS).map(n => path.join(REELS, n)), ...fs.readdirSync(path.join(REELS, 'capas')).map(n => path.join(REELS, 'capas', n))]
    .filter(f => fs.statSync(f).isFile()).map(f => ({ f, st: fs.statSync(f) })).filter(({ st }) => agora - st.mtimeMs < 26 * 3600e3)
    .sort((a, b) => a.st.mtimeMs - b.st.mtimeMs);
  for (const { f, st } of arquivos) linhas.push(`  ${new Date(st.mtimeMs).toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo' })}  ${path.relative(REELS, f)}  (${(st.size / 1e6).toFixed(1)} MB)`);
  if (!arquivos.length) linhas.push('  nada');
  linhas.push('Próximos 7 dias:');
  for (let i = 0; i <= 7; i++) {
    const d = new Date(agora + i * 864e5).toLocaleDateString('sv-SE', { timeZone: 'America/Sao_Paulo' });
    const tem = n => fs.existsSync(path.join(REELS, n));
    let l = `  ${d}: ${tem(`${d}.mp4`) ? 'Reel ok' : 'SEM REEL'}${tem(`capas/${d}.jpg`) ? '' : ' (sem capa)'}`;
    if (tem(`${d}-2.mp4`)) {
      let hora = '';
      try { hora = ` às ${JSON.parse(fs.readFileSync(path.join(REELS, `${d}-2.json`), 'utf8')).hora}h`; } catch { /* sem json */ }
      l += ` · extra${hora}${tem(`${d}-2.json`) ? '' : ' SEM .json'}${tem(`capas/${d}-2.jpg`) ? '' : ' SEM capa'}`;
    }
    linhas.push(l);
  }
  grava('videos.txt', linhas.join('\n') + '\n');
} catch (e) { grava('videos.txt', `não consegui ler ${REELS}: ${e.message}\n`); }

// ── Fim dos logs ─────────────────────────────────────────────────────────────
const cauda = (arq, n) => roda('tail', ['-n', String(n), arq]);
grava('logs.txt', [
  '== lives (/var/log/live-terco.log)', roda('sh', ['-c', 'grep -E "transmissão criada|fim da|FALHOU|retomando" /var/log/live-terco.log | tail -12']),
  '== Instagram (/var/log/instagram-liturgia.log)', cauda('/var/log/instagram-liturgia.log', 25),
  '== push (/var/log/push-liturgia.log)', cauda('/var/log/push-liturgia.log', 6),
].join('\n'));
grava('atualizado.txt', `${new Date().toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo' })} (Brasília)\n`);
console.log(new Date().toISOString(), 'exportado em', SAIDA);
