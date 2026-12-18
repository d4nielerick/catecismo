/**
 * ouvir.mjs — "Acompanhar pelo áudio" do Modo Missa (experimental).
 *
 * Usa o reconhecimento de voz do navegador (Web Speech API, pt-BR). No Chrome o áudio vai para os
 * servidores do Google; no Safari, para os da Apple. Nada é gravado aqui: só o texto reconhecido
 * passa por este módulo, e só os últimos instantes ficam na memória.
 *
 * A missa tem ordem fixa e cada parte começa com frases conhecidas ("Corações ao alto", "Eis o
 * mistério da fé"…). Em vez de transcrever a missa, o módulo espera, nas próximas partes, uma das
 * frases-âncora de cada uma e avança quando ouve. Nunca volta sozinho.
 */

import { aceitaFaixa, captarAmbiente, dispositivoAppleMovel } from './captacao.mjs';

export const suportado = () => !!(window.SpeechRecognition || window.webkitSpeechRecognition);

/** Minúsculas, sem acento e sem pontuação: "Corações ao alto!" → "coracoes ao alto". */
export const normalizar = s => String(s || '').normalize('NFD').replace(/\p{M}/gu, '')
  .toLowerCase().replace(/[^a-z0-9 ]+/g, ' ').replace(/\s+/g, ' ').trim();

/** As primeiras N palavras de um texto de leitura (sem números de versículo nem "R."). */
export function comeco(texto, n = 4) {
  const palavras = normalizar(String(texto || '').replace(/^R\.?\s*/m, '').replace(/\b\d+[a-z]?\b/g, ' ')).split(' ').filter(Boolean);
  return palavras.slice(0, n).join(' ');
}

// Frases-âncora de cada parte (como se ouvem nas missas no Brasil; servem só para reconhecer)
export const ANCORAS = {
  'Entrada': ['em nome do pai', 'a graca de nosso senhor', 'o senhor esteja convosco', 'bendito seja deus que nos reuniu'],
  'Ato penitencial': ['confesso a deus', 'reconhecamos', 'por minha culpa', 'tenha compaixao de nos'],
  'Senhor, tende piedade': ['senhor tende piedade', 'senhor piedade', 'kyrie'],
  'Glória': ['gloria a deus nas alturas'],
  'Oração do dia': ['oremos'],
  'Salmo responsorial': ['salmo'],
  'Aclamação ao Evangelho': ['aleluia'],
  'Evangelho': ['o senhor esteja convosco', 'proclamacao do evangelho', 'evangelho de jesus cristo segundo'],
  'Homilia': ['palavra da salvacao'],
  'Profissão de fé': ['creio em deus pai', 'creio em um so deus'],
  'Oração dos fiéis': ['escutai a nossa prece', 'senhor escutai', 'ouvi nos senhor', 'oracao da comunidade'],
  'Apresentação das oferendas': ['bendito sejais senhor deus do universo', 'pelo pao que recebemos', 'orai irmaos'],
  'Prefácio e Santo': ['o senhor esteja convosco', 'coracoes ao alto', 'nosso coracao esta em deus', 'demos gracas ao senhor nosso deus', 'e nosso dever e nossa salvacao'],
  'Oração Eucarística': ['fonte de toda santidade', 'pai de misericordia a quem', 'proclamamos a vossa grandeza', 'na verdade vos sois santo', 'na verdade o pai vos sois santo'],
  'Consagração': ['tomai todos e comei', 'isto e o meu corpo'],
  'Mistério da fé': ['eis o misterio da fe', 'misterio da fe', 'anunciamos senhor a vossa morte', 'vinde senhor jesus'],
  'Pai-Nosso': ['pai nosso que estais', 'pai nosso que estas', 'santificado seja o vosso nome', 'obedientes a palavra do salvador', 'ousamos dizer'],
  'Paz e Cordeiro de Deus': ['a paz do senhor esteja sempre', 'cordeiro de deus que tirais', 'o amor de cristo nos uniu'],
  'Eis o Cordeiro de Deus': ['felizes os convidados', 'eu nao sou digno'],
  'Comunhão': ['o corpo de cristo'],
  'Oração depois da comunhão': ['oremos'],
  'Bênção e despedida': ['o senhor esteja convosco', 'abencoe vos deus todo poderoso', 'ide em paz', 'o senhor vos acompanhe'],
};

// Qual Oração Eucarística começou (as primeiras palavras de cada uma, no texto usado no Brasil)
export const ANCORAS_OE = {
  R: ['desde a origem do mundo'],
  R2: ['mao que estendeis aos pecadores', 'caminho pelo qual nos chega a vossa paz'],
  I: ['pai de misericordia a quem sobem', 'a quem sobem nossos louvores', 'pai cheio de clemencia', 'estes sacrificios santos e sem mancha'],
  II: ['fonte de toda santidade', 'fonte de toda a santidade'],
  III: ['tudo o que criastes', 'deus do universo e tudo', 'com razao vos louva'],
  IV: ['proclamamos a vossa grandeza', 'porque sois grande', 'o cuidado do mundo inteiro', 'obras com sabedoria e amor', 'a vossa imagem e lhe confiastes'],
};

// Admite uma palavra trocada, a mais ou omitida entre duas palavras distintivas.
// Ex.: "proclamamos a nossa grandeza", ouvido de longe, conserva os dois extremos.
export function identificaOE(texto) {
  const ouvido = texto.split(' ').slice(-16);
  for (const [oe, frases] of Object.entries(ANCORAS_OE)) {
    for (const frase of frases) {
      if ((` ${ouvido.join(' ')} `).includes(` ${frase} `)) return oe;
      const w = frase.split(' ');
      if (w.length < 4 || w[0].length < 5 || w.at(-1).length < 5) continue;
      for (let i = 0; i < ouvido.length; i++) {
        if (ouvido[i] !== w[0]) continue;
        for (const delta of [-1, 0, 1]) {
          const fim = i + w.length - 1 + delta;
          if (ouvido[fim] !== w.at(-1)) continue;
          const meio = ouvido.slice(i + 1, fim);
          const modelo = w.slice(1, -1);
          let a = 0, b = 0, erros = 0;
          while (a < modelo.length && b < meio.length) {
            if (modelo[a] === meio[b]) { a++; b++; continue; }
            erros++;
            if (delta <= 0) a++;
            if (delta >= 0) b++;
          }
          if (erros + modelo.length - a + meio.length - b <= 1) return oe;
        }
      }
    }
  }
  return null;
}

/**
 * Liga o reconhecimento. `aoOuvir(textoNormalizado, final)` recebe cada pedaço reconhecido;
 * `aoMudar(estado, detalhe)` recebe 'aguardando' | 'ouvindo' | 'erro'. Devolve { parar }.
 */
export function ouvir({ aoOuvir, aoMudar, aoDiagnostico = () => {}, aoSinal = () => {} }) {
  const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
  const appleMovel = dispositivoAppleMovel();
  const documento = globalThis.document;
  let ligado = true, rec, captacao, timer, prazoCaptura;
  let sessoesBreves = 0;
  let sessoes = 0, falhas = 0, anterior = '', ultimaFala = 0;
  const controle = new AbortController();
  const diagnostico = evento => aoDiagnostico({ sessoes, evento });

  function desligarEventos(sessao) {
    sessao.onend = sessao.onerror = sessao.onresult = sessao.onstart = null;
    sessao.onsoundstart = sessao.onsoundend = sessao.onaudiostart = sessao.onaudioend = sessao.onspeechstart = null;
  }

  function parar() {
    ligado = false;
    controle.abort();
    clearTimeout(timer);
    clearTimeout(prazoCaptura);
    documento?.removeEventListener('visibilitychange', aoVoltar);
    captacao?.parar();
    captacao = null;
    if (rec) {
      desligarEventos(rec);
      try { rec.abort(); } catch {}
      rec = null;
    }
  }
  function erro(mensagem) { parar(); aoMudar('erro', mensagem); }

  function aoVoltar() {
    if (!ligado || documento.hidden || rec) return;
    clearTimeout(timer);
    sessoesBreves = 0;
    aoMudar('aguardando', 'Retomando a escuta…');
    comecar();
  }

  function comecar() {
    if (!ligado || (appleMovel && documento?.hidden)) return;
    rec = new SR();
    const iniciouEm = Date.now();
    let gravando = false, teveResultado = false;
    rec.lang = 'pt-BR';
    rec.continuous = rec.interimResults = true;
    rec.maxAlternatives = 1;
    sessoes++;
    diagnostico('início');
    let prefixo = anterior;
    const fimAnterior = ultimaFala;
    let primeiro = true;
    let palavraAnterior = '', isoladas = [];
    function capturaIniciou() {
      if (gravando) return;
      gravando = true;
      clearTimeout(prazoCaptura);
      aoMudar('ouvindo');
    }
    // No iPhone, iniciar o reconhecedor e receber áudio são eventos distintos.
    rec.onstart = () => {
      if (!appleMovel) capturaIniciou();
      else if (!gravando) aoMudar('aguardando', 'Conectando ao microfone…');
    };
    rec.onaudiostart = () => { gravando = false; capturaIniciou(); };
    rec.onspeechstart = () => { capturaIniciou(); aoSinal(true, true); };
    rec.onaudioend = () => {
      aoSinal(false, true);
      if (!appleMovel) return;
      clearTimeout(prazoCaptura);
      aoMudar('aguardando', 'A escuta foi interrompida. Retomando…');
      prazoCaptura = setTimeout(() => erro('A escuta foi interrompida. Toque em Ouvir para retomar.'), 4500);
    };
    rec.onsoundstart = () => aoSinal(true, true);
    rec.onsoundend = () => aoSinal(false, true);
    rec.onresult = e => {
      falhas = 0;
      if (primeiro && Date.now() - fimAnterior > 2800) prefixo = '';
      primeiro = false;
      const partes = [];
      for (let i = e.results.length - 1; i >= 0 && partes.length < 40; i--) {
        partes.push(e.results[i][0].transcript);
      }
      let frase = normalizar(partes.reverse().join(' '));
      if (!frase) return;
      teveResultado = true;
      capturaIniciou();
      // Alguns ditados entregam apenas o fragmento atual. A lista cumulativa normal
      // continua sendo a fonte quando o serviço revisa uma hipótese de várias palavras.
      if (!aceitaFaixa() && e.results.length === 1 && !frase.includes(' ')) {
        if (Date.now() - ultimaFala > 2800) isoladas = [];
        if (isoladas.length && palavraAnterior.length >= 3 && frase.startsWith(palavraAnterior)) isoladas[isoladas.length - 1] = frase;
        else if (frase !== palavraAnterior || !isoladas.length) isoladas.push(frase);
        isoladas = isoladas.slice(-40);
        palavraAnterior = frase;
        frase = isoladas.join(' ');
      } else { palavraAnterior = ''; isoladas = []; }
      anterior = normalizar(prefixo + ' ' + frase).split(' ').slice(-40).join(' ');
      ultimaFala = Date.now();
      aoOuvir(anterior, e.results[e.results.length - 1].isFinal);
    };
    rec.onerror = e => {
      diagnostico(e.error);
      if (['not-allowed', 'service-not-allowed'].includes(e.error)) erro(appleMovel
        ? 'Permita o microfone para este site no Safari e confira se o Ditado está ativado no iPhone.'
        : 'Permita o microfone e o reconhecimento de fala nos ajustes do navegador.');
      else if (e.error === 'audio-capture' && captacao) {
        captacao.parar();
        captacao = null;
        aoMudar('aguardando', 'Tentando o microfone do navegador…');
      } else if (e.error === 'audio-capture') erro('O microfone está indisponível. Confira a entrada de áudio e toque em Ouvir.');
      else if (e.error === 'network' && ++falhas >= 3) erro('O serviço de voz não respondeu. Confira a conexão e toque em Ouvir para tentar novamente.');
      else if (e.error === 'network') aoMudar('aguardando', 'Reconectando ao serviço de voz…');
      else if (!['aborted', 'no-speech'].includes(e.error)) erro('O reconhecimento de fala está indisponível neste navegador.');
    };
    rec.onend = () => {
      desligarEventos(rec);
      rec = null;
      clearTimeout(prazoCaptura);
      aoSinal(false, true);
      if (!ligado) return;
      if (appleMovel && documento?.hidden) return;
      if (appleMovel) {
        sessoesBreves = !teveResultado && Date.now() - iniciouEm < 2000 ? sessoesBreves + 1 : 0;
        if (sessoesBreves >= 3) {
          erro('O Safari interrompeu o microfone. Toque em Ouvir para tentar de novo.');
          return;
        }
        aoMudar('aguardando', 'Retomando a escuta…');
      }
      timer = setTimeout(comecar, Math.min(4000, 300 * (1 + falhas + sessoesBreves)));
    };
    try {
      if (appleMovel) prazoCaptura = setTimeout(() => erro('O Safari não liberou o microfone. Confira a permissão do site e toque em Ouvir.'), 15000);
      if (captacao) rec.start(captacao.faixa); else rec.start();
    }
    catch {
      rec = null;
      clearTimeout(prazoCaptura);
      if (captacao) { captacao.parar(); captacao = null; }
      if (++falhas >= 3) erro('Não foi possível iniciar a escuta. Toque em Ouvir para tentar novamente.');
      else timer = setTimeout(comecar, 500);
    }
  }
  async function iniciar() {
    if (!ligado) return;
    if (aceitaFaixa()) {
      try {
        const c = await captarAmbiente(nivel => { if (ligado && nivel >= 0.003) aoSinal(true); }, controle.signal);
        if (!ligado) { c.parar(); return; }
        captacao = c;
      } catch (e) {
        if (!ligado) return;
        if (e.name === 'NotAllowedError') { erro('Permita o uso do microfone nos ajustes do navegador.'); return; }
        diagnostico('usando a entrada de voz do navegador');
      }
    }
    comecar();
  }
  if (appleMovel) {
    documento?.addEventListener('visibilitychange', aoVoltar);
    comecar();
  } else queueMicrotask(iniciar);
  return { parar };
}
