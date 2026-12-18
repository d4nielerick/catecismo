import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizar, identificaOE, ouvir } from './ouvir.mjs';
import { cortar, rastreador, semelhanca } from './seguir.mjs';
import { sugestaoPrefacio } from './prefacios.mjs';

test('reconhece a oração mesmo com a troca que o microfone fez entre vossa e nossa', () => {
  assert.equal(identificaOE('pai santo proclamamos a nossa grandeza'), 'IV');
  assert.equal(identificaOE('pai cheio de clemencia'), 'I');
  assert.equal(identificaOE('o senhor a vossa nossa grandeza'), null);
});

test('a frase avança com erro e omissão, sem andar por palavras comuns', () => {
  const texto = 'Proclamamos a vossa grandeza. Fizestes todas as vossas obras com sabedoria e amor.';
  const frases = cortar(texto).map(([a, b]) => normalizar(texto.slice(a, b)).split(' '));
  const r = rastreador(frases);
  assert.equal(semelhanca('fizeste', 'fizestes'), 0.6);
  assert.equal(r.ouvir('senhor deus pai santo de a que e em'), null);
  const fala = 'proclamamos nossa grandeza fizeste todas as obras com sabedoria e amor'.split(' ');
  let anterior = -1;
  fala.forEach((_, i) => {
    r.ouvir(fala.slice(0, i + 1).join(' '));
    assert.ok(r.estado().frase >= anterior);
    anterior = r.estado().frase;
  });
  assert.equal(anterior, 1);
  assert.ok(r.estado().noFim);
});

test('o refrão seguinte fica depois da estrofe já cantada', () => {
  const refrao = 'bendizei minha alma ao senhor';
  const partes = [refrao, 'coroa tua vida de bondade e compaixao', refrao, 'renova tua juventude como a aguia', refrao];
  const r = rastreador(partes.map(f => f.split(' ')));
  const fala = [];
  partes.forEach((f, i) => {
    let antes = r.estado().frase;
    for (const w of f.split(' ')) {
      fala.push(w);
      r.ouvir(fala.slice(-40).join(' '));
      assert.ok(r.estado().frase >= antes);
      antes = r.estado().frase;
    }
    assert.equal(r.estado().frase, i);
  });
});

test('ditado fragmentado, reinício da sessão e parada manual', async () => {
  let rec, texto;
  class Ditado {
    constructor() { rec = this; }
    start() { this.onstart(); }
    abort() {}
  }
  const anterior = globalThis.window;
  globalThis.window = { SpeechRecognition: Ditado };
  const controle = ouvir({ aoOuvir: t => { texto = t; }, aoMudar() {} });
  try {
    await new Promise(resolve => queueMicrotask(resolve));
    const palavra = w => rec.onresult({ results: [[{ transcript: w }]] });
    palavra('proclamamos'); palavra('a'); palavra('vossa');
    rec.onend();
    await new Promise(resolve => setTimeout(resolve, 380));
    palavra('grandeza');
    assert.equal(texto, 'proclamamos a vossa grandeza');
    controle.parar();
    assert.equal(rec.onresult, null);
  } finally { controle.parar(); globalThis.window = anterior; }
});

test('no iPhone, confirma a captura e só retoma o ditado quando a página volta', () => {
  const sessoes = [], estados = [];
  const documento = new EventTarget();
  documento.hidden = false;
  class Ditado {
    constructor() { sessoes.push(this); }
    start(...faixas) {
      assert.deepEqual(faixas, []);
      this.onstart();
    }
    abort() {}
  }
  const propriedades = Object.getOwnPropertyDescriptors(globalThis);
  const ambiente = { window: { SpeechRecognition: Ditado }, document: documento, navigator: { userAgent: 'iPhone' } };
  for (const [nome, value] of Object.entries(ambiente)) {
    Object.defineProperty(globalThis, nome, { configurable: true, value });
  }
  const controle = ouvir({ aoOuvir() {}, aoMudar: estado => estados.push(estado) });
  try {
    assert.deepEqual(estados, ['aguardando']);
    sessoes[0].onaudiostart();
    assert.equal(estados.at(-1), 'ouvindo');
    documento.hidden = true;
    sessoes[0].onaudioend();
    sessoes[0].onend();
    documento.dispatchEvent(new Event('visibilitychange'));
    assert.equal(sessoes.length, 1);
    documento.hidden = false;
    documento.dispatchEvent(new Event('visibilitychange'));
    assert.equal(sessoes.length, 2);
    assert.equal(estados.at(-1), 'aguardando');
    sessoes[1].onaudiostart();
    assert.equal(estados.at(-1), 'ouvindo');
  } finally {
    controle.parar();
    for (const nome of Object.keys(ambiente)) {
      if (propriedades[nome]) Object.defineProperty(globalThis, nome, propriedades[nome]);
      else delete globalThis[nome];
    }
  }
});

test('sugestão distingue a vigília da missa da manhã e respeita o prefácio próprio', () => {
  const dia = { data: '2026-12-24', tempo: 'Tempo do Advento' };
  assert.equal(sugestaoPrefacio(dia, 'II', false, {}), 'Advento II');
  assert.equal(sugestaoPrefacio(dia, 'II', false, { nome: 'Missa da Vigília' }), 'Natal I');
  assert.equal(sugestaoPrefacio(dia, 'IV', false, {}), 'Oração Eucarística IV');
});
