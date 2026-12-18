// Guarda o conteúdo que a página realmente carregou, inclusive as orações locais
// quando estão disponíveis. O service worker de /missa/ guarda a interface.
const CACHE_DIAS = 'modo-missa-dias-v1';
const MAX_DIAS = 14;
const chave = d => new URL(`./dia-offline/${d}.json`, import.meta.url);

export async function lerMissaSalva(d) {
  try {
    const cache = await caches.open(CACHE_DIAS);
    const resposta = await cache.match(chave(d));
    return resposta ? await resposta.json() : null;
  } catch { return null; }
}

async function ativarWorker() {
  const registro = navigator.onLine
    ? await navigator.serviceWorker.register('./sw.js')
    : await navigator.serviceWorker.getRegistration();
  if (registro?.scope !== new URL('./', import.meta.url).href) return false;
  const worker = registro.installing || registro.waiting || registro.active;
  if (!worker) return false;

  return new Promise(resolve => {
    function verificar() {
      if (!['activated', 'redundant'].includes(worker.state)) return;
      worker.removeEventListener('statechange', verificar);
      resolve(worker.state === 'activated');
    }

    worker.addEventListener('statechange', verificar);
    verificar();
  });
}

export async function prepararMissaOffline(d, dados) {
  try {
    if (!(await ativarWorker())) return false;
    const cache = await caches.open(CACHE_DIAS);
    await cache.put(chave(d), new Response(JSON.stringify(dados), {
      headers: { 'Content-Type': 'application/json' },
    }));
    const datas = await cache.keys();
    const antigas = datas.filter(req => req.url !== chave(d).href);
    await Promise.all(antigas.slice(0, Math.max(0, datas.length - MAX_DIAS)).map(req => cache.delete(req)));
    return true;
  } catch { return false; }
}
