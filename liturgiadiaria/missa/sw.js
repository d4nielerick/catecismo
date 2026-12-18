// Escopo próprio para o protótipo funcionar offline sem alterar o worker da Liturgia Diária.
const PREFIXO = 'modo-missa-interface-';
// Aumentar a versão quando a interface mudar para trocar o conjunto salvo de uma vez.
const CACHE = PREFIXO + 'v5';
const ESCOPO = new URL(self.registration.scope);
const PAGINA = ESCOPO.pathname;
const RECURSOS = [
  PAGINA,
  ...['missa.mjs', 'missa.css', 'ouvir.mjs', 'captacao.mjs', 'seguir.mjs', 'prefacios.mjs', 'oracoes-especiais.mjs', 'offline.mjs']
    .map(nome => new URL(nome, ESCOPO).pathname),
  '/liturgiadiaria/render.mjs',
  '/liturgiadiaria/liturgiadiaria.css',
  '/assets/css/main.css',
  '/assets/fonts/inria-serif-400.woff2',
  '/assets/fonts/inria-serif-400-italic.woff2',
  '/assets/fonts/inria-serif-700.woff2',
  '/assets/img/liturgia-divisor.svg',
  '/assets/img/liturgia-icone-32.png?v=3',
];

self.addEventListener('install', evento => {
  evento.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    await cache.addAll(RECURSOS.map(u => new Request(u, { cache: 'reload' })));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', evento => {
  evento.waitUntil((async () => {
    const anteriores = (await caches.keys()).filter(nome => nome.startsWith(PREFIXO) && nome !== CACHE);
    await Promise.all(anteriores.map(nome => caches.delete(nome)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', evento => {
  const pedido = evento.request;
  const url = new URL(pedido.url);
  if (pedido.method !== 'GET' || url.origin !== ESCOPO.origin) return;
  const paginaMissa = pedido.mode === 'navigate' && [PAGINA, `${PAGINA}index.html`].includes(url.pathname);
  const recurso = paginaMissa ? PAGINA : url.pathname + url.search;
  if (!RECURSOS.includes(recurso)) return;

  evento.respondWith((async () => {
    try { return await fetch(pedido); }
    catch (erro) {
      const guardado = await (await caches.open(CACHE)).match(recurso);
      if (guardado) return guardado;
      throw erro;
    }
  })());
});
