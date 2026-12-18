export function dispositivoAppleMovel() {
  const nav = globalThis.navigator;
  return /iPhone|iPad|iPod/.test(nav?.userAgent || '')
    || (nav?.platform === 'MacIntel' && nav.maxTouchPoints > 1);
}

// Chrome 135+ aceita uma faixa de áudio em SpeechRecognition.start(track).
// Nos navegadores que ignoram o argumento, o reconhecedor é o único dono do microfone.
export function aceitaFaixa() {
  return !dispositivoAppleMovel() && Number(navigator.userAgent.match(/Chrom(?:e|ium)\/(\d+)/)?.[1]) >= 135
    && !!navigator.mediaDevices?.getUserMedia && !!window.AudioContext;
}

export async function captarAmbiente(aoNivel, signal) {
  const contexto = new AudioContext();
  let fluxo, saida, medicao, prazo;
  let fechado = false;
  function parar() {
    if (fechado) return;
    fechado = true;
    signal?.removeEventListener('abort', parar);
    clearTimeout(prazo);
    clearInterval(medicao);
    for (const s of [fluxo, saida?.stream]) s?.getTracks().forEach(t => t.stop());
    if (contexto.state !== 'closed') contexto.close().catch(() => {});
  }
  try {
    // Sem retorno aos alto-falantes. Não cancelar a voz que chega pela caixa da igreja.
    signal?.addEventListener('abort', parar, { once: true });
    const entradaPronta = navigator.mediaDevices.getUserMedia({
      audio: { channelCount: { ideal: 1 }, autoGainControl: { ideal: true },
        echoCancellation: { ideal: false }, noiseSuppression: { ideal: true } },
    }).then(s => {
      if (fechado) { s.getTracks().forEach(t => t.stop()); throw new Error('Escuta encerrada'); }
      fluxo = s;
    });
    await Promise.race([
      Promise.all([entradaPronta, contexto.resume()]),
      new Promise((_, rejeitar) => { prazo = setTimeout(() => rejeitar(new Error('Entrada indisponível')), 15000); }),
      new Promise((_, rejeitar) => signal?.addEventListener('abort', () => rejeitar(new Error('Escuta encerrada')), { once: true })),
    ]);
    clearTimeout(prazo);
    const entrada = contexto.createMediaStreamSource(fluxo);
    const graves = contexto.createBiquadFilter();
    graves.type = 'highpass';
    graves.frequency.value = 100;
    const medidor = contexto.createAnalyser();
    medidor.fftSize = 1024;
    const ganho = contexto.createGain();
    ganho.gain.value = 2;
    const limitador = contexto.createDynamicsCompressor();
    limitador.threshold.value = -12;
    limitador.ratio.value = 8;
    saida = contexto.createMediaStreamDestination();
    entrada.connect(graves).connect(medidor).connect(ganho).connect(limitador).connect(saida);
    const amostras = new Float32Array(medidor.fftSize);
    medicao = setInterval(() => {
      medidor.getFloatTimeDomainData(amostras);
      let energia = 0;
      for (const x of amostras) energia += x * x;
      aoNivel(Math.sqrt(energia / amostras.length));
    }, 180);
    return { faixa: saida.stream.getAudioTracks()[0], parar };
  } catch (e) { parar(); throw e; }
}
