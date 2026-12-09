/**
 * liturgiadiaria/convite-apoio.mjs — um convite discreto para doar, só para quem já usa a liturgia.
 *
 * Regras (tudo no aparelho, localStorage "lp-apoio"; nada vai para o servidor):
 *  - conta os dias diferentes em que a pessoa abriu a página (últimos 60 dias);
 *  - a partir do 5º dia, mostra um cartão no pé da tela quando ela termina o Evangelho
 *    (leu o dia), nunca por cima de outra janela ou do áudio;
 *  - "Agora não" adia 30 dias; depois da 2ª recusa, 90 dias;
 *  - quem doou pelo site não vê de novo por 180 dias;
 *  - ?apoio=1 na URL mostra na hora (para testar).
 * Eventos do Umami: apoio-convite (visto), apoio-convite-sim, apoio-convite-nao.
 */
import { evento } from '/liturgiadiaria/metricas.mjs';

const CHAVE = 'lp-apoio';
const DIAS_MINIMOS = 5;
const JANELA = 60;

const hojeLocal = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const diasDesde = iso => (Date.parse(hojeLocal()) - Date.parse(iso)) / 864e5;
const ler = () => { try { return JSON.parse(localStorage.getItem(CHAVE)) || {}; } catch { return {}; } };
const gravar = e => { try { localStorage.setItem(CHAVE, JSON.stringify(e)); } catch { /* sem armazenamento: não convida */ } };

/** Anota a visita de hoje e devolve o estado. */
function registrarVisita() {
  const e = ler();
  const hoje = hojeLocal();
  e.dias = [...new Set([...(e.dias || []), hoje])].filter(d => diasDesde(d) < JANELA).sort().slice(-JANELA);
  gravar(e);
  return e;
}

function podeConvidar(e) {
  if (new URLSearchParams(location.search).has('apoio')) return true;
  if ((e.dias || []).length < DIAS_MINIMOS) return false;
  if (e.doou && diasDesde(e.doou) < 180) return false;
  if (e.visto && diasDesde(e.visto) < ((e.recusas || 0) >= 2 ? 90 : 30)) return false;
  return true;
}

/** Chamado pelo menu quando um pagamento é confirmado na página. */
export function marcarDoacao() { const e = ler(); e.doou = hojeLocal(); gravar(e); }

let cartao = null;

function fechar(resposta) {
  if (!cartao) return;
  const e = ler();
  if (resposta === 'nao') e.recusas = (e.recusas || 0) + 1;
  gravar(e);
  evento(resposta === 'sim' ? 'apoio-convite-sim' : 'apoio-convite-nao');
  cartao.classList.add('saindo');
  const c = cartao; cartao = null;
  setTimeout(() => c.remove(), 260);
}

function mostrar(abrirApoio, dias) {
  // não disputa a tela com o tour, o menu, a janela de compartilhar ou o áudio
  if (cartao || document.querySelector('dialog[open]')) return false;
  const e = ler(); e.visto = hojeLocal(); gravar(e);
  evento('apoio-convite', { dias });
  cartao = document.createElement('aside');
  cartao.className = 'lp-convite';
  cartao.setAttribute('role', 'dialog');
  cartao.setAttribute('aria-labelledby', 'lp-convite-t');
  cartao.innerHTML = `
    <button type="button" class="lp-convite-x" data-r="nao" aria-label="Fechar"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/></svg></button>
    ${dias >= 2 ? `<p class="lp-convite-sobre">Você já leu a liturgia aqui em ${dias} dias</p>` : ''}
    <h2 id="lp-convite-t">Ajude a manter a Liturgia Diária no ar</h2>
    <p class="lp-convite-txt">O site é gratuito e sem anúncios. Se ele faz parte do seu dia, uma doação de qualquer valor ajuda a mantê-lo funcionando.</p>
    <div class="lp-convite-acoes">
      <button type="button" class="lp-convite-sim" data-r="sim">Quero ajudar</button>
      <button type="button" class="lp-convite-nao" data-r="nao">Agora não</button>
    </div>`;
  cartao.addEventListener('click', ev => {
    const r = ev.target.closest('[data-r]')?.dataset.r;
    if (!r) return;
    fechar(r);
    if (r === 'sim') setTimeout(abrirApoio, 200);
  });
  cartao.addEventListener('keydown', ev => { if (ev.key === 'Escape') fechar('nao'); });
  document.body.append(cartao);
  return true;
}

/** `abrirApoio`: abre o menu na parte do apoio. */
export function iniciarConvite(abrirApoio) {
  const e = registrarVisita();
  if (!podeConvidar(e)) return;
  const dias = Math.max(e.dias.length, 1);
  let feito = false;
  const tentar = () => {
    if (feito) return;
    if (mostrar(abrirApoio, dias)) { feito = true; obs.disconnect(); }
  };
  // terminou o Evangelho (o fim das leituras do dia): a última linha já subiu acima do rodapé da tela
  let agendado = false;
  const aoRolar = () => {
    const ev = document.querySelector('.card-evangelho .leitura-texto');   // o texto do Evangelho, não o comentário que vem depois
    if (!agendado && ev && ev.getBoundingClientRect().bottom < innerHeight * 0.85) { agendado = true; setTimeout(() => { agendado = false; tentar(); }, 1500); }
  };
  addEventListener('scroll', aoRolar, { passive: true });
  const obs = { disconnect: () => removeEventListener('scroll', aoRolar) };
}
