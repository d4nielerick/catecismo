// /intercessor/ — computador: grade de selos, tocar abre o modal; celular: busca com lista, o santo escolhido
// aparece abaixo. O conteúdo de cada santo já está no HTML (div.in-detalhe), aqui só é copiado e mostrado.
// O santo aberto fica no endereço (/intercessor/#santa-rita-de-cassia), para compartilhar.

const celular = matchMedia('(max-width: 760px)');
const santos = [...document.querySelectorAll('.in-santo')];
const porId = new Map(santos.map(s => [s.id, s]));
const modal = document.getElementById('in-modal');
const corpo = modal.querySelector('.in-modal-corpo');
const campo = document.getElementById('in-campo');
const lista = document.getElementById('in-lista');
const combo = campo.closest('.in-combo');
const escolhido = document.querySelector('.in-escolhido');
const opcoes = [...lista.querySelectorAll('[role="option"]')];

const normal = s => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
const evento = (nome, dados) => window.umami?.track?.(nome, dados);

// Link do Reel (a roleta do teste): /data/intercessor-reel.json. Com url, os botões do WhatsApp passam a mandar o Reel.
const PAGINA = 'https://santadoutrina.com/intercessor/';
const comReel = (b, reel) => b.dataset.onde === 'santo'
  ? `Meu santo intercessor para 2027 é ${b.dataset.nome} 🙏 Faça o seu teste: ${reel} · Veja a vida e a oração: ${PAGINA}#${b.dataset.id}`
  : `Qual é o seu santo intercessor para 2027? Reze, tire um print na roleta e descubra: ${reel}`;
fetch('/data/intercessor-reel.json', { cache: 'no-cache' }).then(r => r.ok ? r.json() : null).then(d => {
  const reel = d?.url;
  if (!/^https:\/\/(www\.)?instagram\.com\/(reel|p)\//.test(reel || '')) return;
  for (const b of document.querySelectorAll('.in-whats')) b.href = `https://wa.me/?text=${encodeURIComponent(comReel(b, reel))}`;
}).catch(() => {});

// Quem toca em "WhatsApp" (topo, busca ou dentro de um santo): conta quantas vezes o teste foi passado adiante.
document.addEventListener('click', e => {
  const b = e.target.closest('.in-whats');
  if (!b) return;
  const santo = b.closest('.in-detalhe') ? location.hash.slice(1) : undefined;
  evento('intercessor-whatsapp', { onde: b.dataset.onde, ...(santo && { santo }) });
});

function detalhe(id) {
  const d = porId.get(id).querySelector('.in-detalhe').cloneNode(true);
  d.hidden = false;
  d.querySelector('.in-nome').id = 'in-nome-aberto';
  return d;
}

function marcar(id) {
  const url = id ? `#${id}` : location.pathname;
  if (location.hash !== (id ? `#${id}` : '')) history.replaceState(null, '', url);
}

// ── Computador: modal ──
let aberto = null;
function abrirModal(id) {
  aberto = id;
  corpo.replaceChildren(detalhe(id));
  modal.setAttribute('aria-labelledby', 'in-nome-aberto');
  if (!modal.open) modal.showModal();
  corpo.scrollTop = 0;
  marcar(id);
  evento('intercessor-abrir', { santo: id, modo: 'modal' });
}
for (const s of santos) s.querySelector('.in-selo').addEventListener('click', () => abrirModal(s.id));
modal.querySelector('.in-fechar').addEventListener('click', () => modal.close());
modal.addEventListener('click', e => { if (e.target === modal) modal.close(); }); // fora da caixa
modal.addEventListener('close', () => {
  marcar(null);
  porId.get(aberto)?.querySelector('.in-selo')?.focus();
});

// ── Celular: busca com lista ──
let ativa = -1;
const visiveis = () => opcoes.filter(o => !o.hidden);

function abrirLista() {
  lista.hidden = false;
  campo.setAttribute('aria-expanded', 'true');
  combo.dataset.aberto = '';
}
function fecharLista() {
  lista.hidden = true;
  campo.setAttribute('aria-expanded', 'false');
  delete combo.dataset.aberto;
  destacar(-1);
}
function destacar(k) {
  const vis = visiveis();
  opcoes.forEach(o => o.setAttribute('aria-selected', 'false'));
  ativa = k;
  if (k >= 0 && vis[k]) {
    vis[k].setAttribute('aria-selected', 'true');
    vis[k].scrollIntoView({ block: 'nearest' });
    campo.setAttribute('aria-activedescendant', vis[k].id);
  } else campo.removeAttribute('aria-activedescendant');
}
// Cada palavra digitada precisa ser o começo de uma palavra do nome ou dos apelidos (data-busca):
// "rit" acha Santa Rita; "joao paulo", "padre pio", "s jose" também funcionam.
const textoBusca = new Map(opcoes.map(o => [o, normal(`${o.textContent} ${o.dataset.busca || ''}`).split(/[^a-z0-9]+/)]));
function filtrar(texto = campo.value) {
  const q = normal(texto.trim());
  const palavras = q.split(/[\s.]+/).filter(Boolean);
  for (const o of opcoes) o.hidden = palavras.length > 0 && !palavras.every(p => textoBusca.get(o).some(w => w.startsWith(p)));
  lista.querySelector('.in-vazio')?.remove();
  if (!visiveis().length) lista.insertAdjacentHTML('beforeend', '<li class="in-vazio" role="presentation">Nenhum santo com esse nome. Apague para ver a lista.</li>');
  destacar(q && visiveis().length ? 0 : -1);
}
function escolher(id, { rolar = true } = {}) {
  const s = porId.get(id);
  campo.value = s.dataset.nome;
  fecharLista();
  escolhido.replaceChildren(detalhe(id));
  marcar(id);
  if (rolar) escolhido.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth', block: 'start' });
  evento('intercessor-abrir', { santo: id, modo: 'busca' });
}

// A busca sobe para o topo ao focar: o teclado não cobre a lista.
const subirBusca = () => campo.closest('.in-busca').scrollIntoView({ block: 'start', behavior: 'smooth' });
// Ao focar, a lista mostra todos (mesmo com um santo já escolhido no campo); o texto fica selecionado para trocar.
campo.addEventListener('focus', () => { campo.select(); filtrar(''); abrirLista(); setTimeout(subirBusca, 250); });
campo.addEventListener('input', () => { filtrar(); abrirLista(); });
campo.addEventListener('keydown', e => {
  const vis = visiveis();
  if (e.key === 'ArrowDown') { e.preventDefault(); abrirLista(); destacar(Math.min(ativa + 1, vis.length - 1)); }
  else if (e.key === 'ArrowUp') { e.preventDefault(); destacar(Math.max(ativa - 1, 0)); }
  else if (e.key === 'Enter') { e.preventDefault(); const o = vis[ativa] || (vis.length === 1 && vis[0]); if (o) { escolher(o.dataset.id); campo.blur(); } }
  else if (e.key === 'Escape' && !lista.hidden) { e.preventDefault(); fecharLista(); } // não deixa o campo de busca apagar o texto
});
combo.querySelector('.in-combo-abrir').addEventListener('click', () => {
  if (lista.hidden) { filtrar(''); abrirLista(); campo.focus({ preventScroll: true }); } else fecharLista();
});
// No mouse, o campo não perde o foco ao clicar numa opção. No toque, nada é bloqueado: a lista precisa rolar.
lista.addEventListener('mousedown', e => e.preventDefault());
lista.addEventListener('click', e => {
  const o = e.target.closest('[role="option"]');
  if (o) { escolher(o.dataset.id); campo.blur(); }
});
document.addEventListener('pointerdown', e => { if (!combo.contains(e.target)) fecharLista(); });

// ── Endereço com #santo ──
function abrirDoEndereco() {
  const id = decodeURIComponent(location.hash.slice(1));
  if (!porId.has(id)) return;
  if (celular.matches) escolher(id, { rolar: true });
  else abrirModal(id);
}
addEventListener('hashchange', abrirDoEndereco);
abrirDoEndereco();
