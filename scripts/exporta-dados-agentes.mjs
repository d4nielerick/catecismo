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
