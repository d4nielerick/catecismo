"""Vídeo horizontal (1920×1080) da Liturgia do dia para o YouTube: todas as leituras narradas, com o texto
de cada linha na tela no tempo da voz (data/liturgia-audio/<dia>/*.json) e as pinturas do Evangelho do dia
(Reels de cenas) na coluna da esquerda.

  python3 scripts/reels/liturgia-horizontal.py AAAA-MM-DD [saida.mp4] [--ate SEGUNDOS]

Partes, na ordem: abertura (celebração e data), 1ª leitura, salmo, 2ª leitura (se houver), Evangelho.
Cada parte abre com um cartão de 2,5 s (nome da leitura e referência). O texto atual fica em destaque, a
linha anterior e a seguinte aparecem apagadas. Imagens: instagram-posts/reels-cenas/flow/cena-<dia>-N-x.jpg
conforme instagram-posts/reels-cenas/escolhas.json; sem elas, só o fundo escuro.
Sai também <saida>.capitulos.txt com os tempos de cada leitura (para a descrição do YouTube).
"""
import json, re, subprocess, sys, tempfile, textwrap
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

RAIZ = Path(__file__).resolve().parents[2]
FONTES = RAIZ / 'scripts' / 'fontes'
dia = sys.argv[1]
saida = Path(sys.argv[2]) if len(sys.argv) > 2 and not sys.argv[2].startswith('--') else RAIZ / f'{dia}-horizontal.mp4'
ate = float(sys.argv[sys.argv.index('--ate') + 1]) if '--ate' in sys.argv else None
W, H = 1920, 1080
COL = 608                       # coluna da pintura (9:16 na altura toda)
X0, X1 = COL + 110, W - 110     # área do texto
OURO, CREME, BR, APAG = (232, 196, 120), (226, 206, 170), (250, 244, 232), (150, 128, 104)
FUNDO = (24, 19, 15)
CARTAO, PAUSA = 2.5, 0.6

def fonte(estilo, tam):
    arq = {'serif': 'InstrumentSerif-Regular.ttf', 'italico': 'InstrumentSerif-Italic.ttf'}.get(estilo, 'Inter-Variable.ttf')
    return ImageFont.truetype(str(FONTES / arq), tam)

liturgia = json.loads((RAIZ / 'data' / 'liturgia' / f'{dia}.json').read_text())
AUD = RAIZ / 'data' / 'liturgia-audio' / dia
PARTES = [('primeira-leitura', 'Primeira leitura'), ('salmo', 'Salmo responsorial'), ('segunda-leitura', 'Segunda leitura'), ('evangelho', 'Evangelho')]
partes = [(arq, nome, json.loads((AUD / f'{arq}.json').read_text())) for arq, nome in PARTES if (AUD / f'{arq}.json').exists()]
if not partes: sys.exit(f'{dia}: sem áudio em {AUD}')

# pinturas do Evangelho (Reels de cenas)
CENAS = RAIZ / 'instagram-posts' / 'reels-cenas'
esc = json.loads((CENAS / 'escolhas.json').read_text()).get(dia, []) if (CENAS / 'escolhas.json').exists() else []
pinturas = [CENAS / 'flow' / f'cena-{dia}-{e}.jpg' for e in esc]
pinturas = [p for p in pinturas if p.exists()]

LADO = 'esq'   # de que lado fica a pintura; alterna a cada leitura
def area():    # faixa horizontal do texto, do lado oposto à pintura
    return (COL + 110, W - 110) if LADO == 'esq' else (110, W - COL - 110)

def fundo(pintura=None, escurecer=0.0):
    im = Image.new('RGB', (W, H), FUNDO)
    if pintura:
        p = Image.open(pintura).convert('RGB')
        bg = p.resize((W, round(W * p.height / p.width))).crop((0, 0, W, H)) if p.height / p.width > H / W else p.resize((W, H))
        bg = ImageEnhance.Brightness(bg.filter(ImageFilter.GaussianBlur(40))).enhance(0.28)
        im.paste(bg)
        esc = max(COL / p.width, H / p.height)          # cobre a coluna inteira (as pinturas são 3:4 ou 9:16)
        col = p.resize((round(p.width * esc), round(p.height * esc)))
        x = (col.width - COL) // 2; y = (col.height - H) // 2
        col = col.crop((x, y, x + COL, y + H))
        if escurecer: col = ImageEnhance.Brightness(col).enhance(1 - escurecer)
        xc = 0 if LADO == 'esq' else W - COL
        im.paste(col, (xc, 0))
        # sombra suave na borda da coluna, do lado do texto
        sombra = Image.new('L', (60, H)); ds = ImageDraw.Draw(sombra)
        for x in range(60): ds.line([(x, 0), (x, H)], fill=int(120 * (1 - x / 60)))
        if LADO == 'dir': sombra = sombra.transpose(Image.FLIP_LEFT_RIGHT)
        im.paste(Image.new('RGB', (60, H), (0, 0, 0)), (COL if LADO == 'esq' else W - COL - 60, 0), sombra)
    return im

def centro(d, txt, f, y, cor, x0=None, x1=None):
    a0, a1 = area(); x0 = a0 if x0 is None else x0; x1 = a1 if x1 is None else x1
    w = d.textlength(txt, font=f); d.text(((x0 + x1 - w) / 2, y), txt, font=f, fill=cor)

def quebra(d, txt, f, larg):
    linhas, l = [], ''
    for p in txt.split():
        t = (l + ' ' + p).strip()
        if d.textlength(t, font=f) <= larg: l = t
        else: linhas.append(l); l = p
    linhas += [l]
    if len(linhas) > 1:   # equilibra as linhas (nada de uma palavra sozinha embaixo)
        n = len(linhas)
        for alvo in range(int(larg * 0.55), larg, 20):
            ls, l = [], ''
            for p in txt.split():
                t = (l + ' ' + p).strip()
                if d.textlength(t, font=f) <= alvo: l = t
                else: ls.append(l); l = p
            ls += [l]
            if len(ls) <= n and all(ls): return ls
    return linhas

def cabecalho(d, nome, ref):
    x0, x1 = area()
    f1, f2 = fonte('inter', 22), fonte('italico', 40)
    d.text((x0, 70), nome.upper(), font=f1, fill=OURO)
    d.text((x0, 104), ref, font=f2, fill=CREME)
    fr = fonte('inter', 20); marca = 'Liturgia Diária · liturgia.santadoutrina.com'
    d.text((x1 - d.textlength(marca, font=fr), 74), marca, font=fr, fill=APAG)

APAGADA = (128, 112, 96)   # palavra da linha atual que o narrador ainda não disse
def quadro_linha(base, nome, ref, ant, atual, prox, acesas=None):
    """Linha atual grande; com `acesas`, só as primeiras `acesas` palavras ficam claras (karaokê)."""
    im = base.copy(); d = ImageDraw.Draw(im)
    cabecalho(d, nome, ref)
    f = fonte('serif', 64); fa = fonte('serif', 40)
    x0, x1 = area(); larg = x1 - x0
    bl = quebra(d, atual, f, larg)
    alt = len(bl) * 78
    y = (H - alt) / 2 + 20
    if ant:
        la = quebra(d, ant, fa, larg)[-2:]
        ya = y - 40 - len(la) * 52
        for t in la: centro(d, t, fa, ya, (110, 94, 78)); ya += 52
    n = 0; esp = d.textlength(' ', font=f)
    for t in bl:
        ws = t.split(); x = (x0 + x1 - d.textlength(t, font=f)) / 2
        for w in ws:
            d.text((x, y), w, font=f, fill=BR if acesas is None or n < acesas else APAGADA)
            x += d.textlength(w, font=f) + esp; n += 1
        y += 78
    if prox:
        yp = y + 36
        for t in quebra(d, prox, fa, larg)[:2]: centro(d, t, fa, yp, (110, 94, 78)); yp += 52
    return im

def quadro_cartao(base, nome, ref, extra=None):
    im = base.copy(); d = ImageDraw.Draw(im)
    centro(d, nome.upper(), fonte('inter', 28), 430, OURO)
    centro(d, ref, fonte('italico', 96), 480, BR)
    if extra: centro(d, extra, fonte('serif', 40), 620, CREME)
    return im

with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp); lista = []; audios = []; t = 0.0; capitulos = []; cortes = []; segmentos = []   # cortes: onde entra o light leak
    def quadro(im, dur):
        global t
        n = len(lista); arq = tmp / f'{n:04d}.png'; im.save(arq); lista.append((arq, dur)); t += dur
    def silencio(dur):
        arq = tmp / f's{len(audios)}.wav'
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'anullsrc=r=44100:cl=mono', '-t', f'{dur:.3f}', '-c:a', 'pcm_s16le', str(arq)], check=True)
        audios.append(arq)
    # abertura
    data_br = f"{int(dia[8:])} de {['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'][int(dia[5:7]) - 1]} de {dia[:4]}"
    _p1 = RAIZ / 'instagram-posts' / 'liturgia-horizontal' / dia / 'primeira-leitura.jpg'
    base0 = fundo(pinturas[0] if pinturas else (_p1 if _p1.exists() else None))
    im = base0.copy(); d = ImageDraw.Draw(im)
    centro(d, 'LITURGIA DIÁRIA', fonte('inter', 28), 400, OURO)
    for k, l in enumerate(textwrap.wrap(liturgia.get('celebracao', ''), 26)): centro(d, l, fonte('italico', 96), 450 + k * 104, BR)
    centro(d, data_br, fonte('serif', 44), 470 + 104 * len(textwrap.wrap(liturgia.get('celebracao', ''), 26)), CREME)
    quadro(im, 4.0); silencio(4.0)
    PROPRIAS = RAIZ / 'instagram-posts' / 'liturgia-horizontal' / dia   # pintura própria de cada leitura e tempos das palavras
    for idx, (arq, nome, j) in enumerate(partes):
        LADO = 'esq' if idx % 2 == 0 else 'dir'
        propria = PROPRIAS / f'{arq}.jpg'
        pint = propria if propria.exists() else (pinturas[min(idx, len(pinturas) - 1)] if pinturas else None)
        if arq == 'evangelho' and pinturas and not propria.exists(): pint = pinturas[0]
        base = fundo(pint, escurecer=0.0 if (arq == 'evangelho' or propria.exists()) else 0.35)
        # tempo de cada palavra (Whisper), guardado fora de data/ para não mexer no json do site
        cache = PROPRIAS / f'{arq}.palavras.json'
        if not cache.exists():
            PROPRIAS.mkdir(parents=True, exist_ok=True)
            subprocess.run([sys.executable, '-W', 'ignore', str(RAIZ / 'scripts' / 'reels' / 'alinhar-palavras.py'), str(AUD / f'{arq}.mp3'), '--saida', str(cache)], check=True)
        j = json.loads(cache.read_text()) if cache.exists() else j
        ref = j.get('referencia', '')
        capitulos.append((t, f'{nome} ({ref})')); cortes.append(t); ini_parte = t
        quadro(quadro_cartao(base, nome, ref), CARTAO); silencio(CARTAO)
        ls = j['linhas']
        # no Evangelho, a pintura troca ao longo do texto
        trocas = [round(len(ls) * k / len(pinturas)) for k in range(len(pinturas))] if arq == 'evangelho' and pinturas and not propria.exists() else [0]
        for k, l in enumerate(ls):
            if arq == 'evangelho' and pinturas and not propria.exists() and k in trocas: base = fundo(pinturas[trocas.index(k)])
            fim = ls[k + 1]['t0'] if k + 1 < len(ls) else j['duracao']
            ant, prox = (ls[k - 1]['texto'] if k else None), (ls[k + 1]['texto'] if k + 1 < len(ls) else None)
            # karaokê: um quadro por palavra, que se acende quando o narrador a diz
            toks = [m.start() for m in re.finditer(r'\S+', l['texto'])]
            tp = {p['i']: p['t0'] for p in l.get('palavras', [])}
            tempos, ult = [], l['t0']
            for i in toks: ult = max(ult, tp.get(i, ult)); tempos.append(min(ult, fim))
            if not l.get('palavras'): tempos = [l['t0'] + (l['t1'] - l['t0']) * n / len(toks) for n in range(len(toks))]
            marcos = [l['t0']] + tempos + [fim]
            for n in range(len(toks) + 1):
                dur = marcos[n + 1] - marcos[n]
                if dur <= 0.001: continue
                quadro(quadro_linha(base, nome, ref, ant, l['texto'], prox, acesas=n), dur)
        wav = tmp / f'n{len(audios)}.wav'   # tudo no mesmo formato (wav 44,1 kHz mono) antes de emendar
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', str(AUD / f'{arq}.mp3'), '-ar', '44100', '-ac', '1', '-c:a', 'pcm_s16le', str(wav)], check=True)
        audios.append(wav)
        quadro(base, PAUSA); silencio(PAUSA)
        segmentos.append((ini_parte, t))   # para a barra de progresso
        if ate and t > ate: break
    # encerramento: a voz já terminou; cartão final enquanto a trilha desce e a imagem some
    ev_propria = PROPRIAS / 'evangelho.jpg'
    LADO = 'esq'; im = fundo(pinturas[0] if pinturas else (ev_propria if ev_propria.exists() else None)); d = ImageDraw.Draw(im)
    centro(d, 'LITURGIA DIÁRIA', fonte('inter', 28), 330, OURO)
    centro(d, 'As leituras de cada dia,', fonte('italico', 84), 380, BR)
    centro(d, 'com áudio e o Evangelho comentado', fonte('serif', 46), 500, CREME)
    centro(d, 'pelos Padres da Igreja', fonte('serif', 46), 556, CREME)
    centro(d, 'liturgia.santadoutrina.com', fonte('inter', 34), 660, OURO)
    centro(d, 'Inscreva-se para receber a liturgia todos os dias', fonte('serif', 34), 730, APAG)
    cortes.append(t); FIM = 7.0; quadro(im, FIM); silencio(FIM)
    conc = tmp / 'v.txt'
    conc.write_text(''.join(f"file '{a}'\nduration {d:.3f}\n" for a, d in lista) + f"file '{lista[-1][0]}'\n")
    acon = tmp / 'a.txt'; acon.write_text(''.join(f"file '{a}'\n" for a in audios))
    voz = tmp / 'voz.wav'
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', str(acon), '-c:a', 'pcm_s16le', str(voz)], check=True)
    # trilha de violino por baixo, 15 dB abaixo da voz (mesma regra do evangelho-ilustrado.py); tudo normalizado a -16 LUFS
    TRILHA = RAIZ / 'scripts' / 'reels' / 'trilha-violino.mp3'
    def lufs(arq):
        r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', str(arq), '-af', 'ebur128', '-f', 'null', '-'], capture_output=True, text=True)
        import re; return float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r.stderr)[-1])
    vol = round(10 ** ((lufs(AUD / 'evangelho.mp3') - 15 - lufs(TRILHA)) / 20), 4)
    LOOP = RAIZ / 'scripts' / 'reels' / 'transicoes' / 'loop-poeira-1080p.mp4'   # poeira e luz em loop (loop-poeira.py), em modo screen
    fc = (f'[2:a]volume={vol},afade=t=in:st=0:d=2,afade=t=out:st={max(0, t - 5):.2f}:d=5[m];'
          f'[1:a]equalizer=f=160:t=q:w=1.2:g=2.5,aecho=0.85:0.9:28|47|71:0.16|0.11|0.07,aformat=channel_layouts=stereo,apad[v];[v][m]amix=inputs=2:duration=shortest:normalize=0,'
          f'atrim=0:{t:.3f},loudnorm=I=-16:TP=-1.5:LRA=11[a];'
          f'[0:v]fps=30,format=gbrp[b];[3:v]fps=30,format=gbrp,trim=duration={t:.3f}[l];'
          f'[b][l]blend=all_mode=screen[x0];')
    # light leak entre as leituras: o clipe (leak-clip.py) fica centrado no corte, em modo screen
    LEAKS = [RAIZ / 'scripts' / 'reels' / 'transicoes' / f'leak-{n}-1080p.mp4' for n in (1, 2, 3)]
    MEIO = 0.8
    entradas_leak = []
    for n, c in enumerate(c for c in cortes if (not ate or c < ate)):
        ini = max(0.0, c - MEIO); entradas_leak += ['-i', str(LEAKS[n % len(LEAKS)])]
        fc += (f'[{4 + n}:v]fps=30,format=gbrp,tpad=start_duration={ini:.3f}:color=black[k{n}];'
               f'[x{n}][k{n}]blend=all_mode=screen:shortest=0:repeatlast=0[x{n + 1}];')
    nk = len(entradas_leak) // 2
    # barra de progresso como a do story: um segmento por leitura, a atual vai se preenchendo
    MARG, VAO, BY, BH = 40, 10, 26, 5
    sw = (W - 2 * MARG - VAO * (len(segmentos) - 1)) / len(segmentos)
    barra, cmds = [], []
    for n, (a, b) in enumerate(segmentos):
        bx = MARG + n * (sw + VAO)
        barra.append(f"drawbox=x={bx:.0f}:y={BY}:w={sw:.0f}:h={BH}:color=white@0.28:t=fill:enable='between(t,{segmentos[0][0]:.2f},{t - 0.01:.2f})'")
        barra.append(f"drawbox@f{n}=x={bx:.0f}:y={BY}:w=1:h={BH}:color=0xF2D9A6@0.95:t=fill:enable='between(t,{a:.3f},{t:.2f})'")
        # o drawbox não recalcula a largura sozinho: manda a largura nova 15 vezes por segundo
        k = 0
        while a + k / 15 <= b + 0.07:
            tt = a + k / 15; cmds.append(f'{tt:.3f} drawbox@f{n} w {max(1, round(sw * min(1, (tt - a) / (b - a))))};'); k += 1
    arq_cmd = tmp / 'barra.cmd'; arq_cmd.write_text('\n'.join(cmds) + '\n')
    barra.insert(0, f"sendcmd=f='{arq_cmd}'")
    fc += f'[x{nk}]format=yuv420p,{",".join(barra)},noise=alls=3:allf=t,fade=t=out:st={max(0, t - 2):.2f}:d=2[vid]'
    cmd = ['ffmpeg', '-loglevel', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', str(conc), '-i', str(voz),
           '-stream_loop', '-1', '-i', str(TRILHA), '-stream_loop', '-1', '-i', str(LOOP), *entradas_leak, '-filter_complex', fc, '-map', '[vid]', '-map', '[a]',
           '-c:v', 'libx264', '-preset', 'medium', '-crf', '22', '-r', '30', '-pix_fmt', 'yuv420p',
           '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart']
    cmd += ['-t', f'{min(t, ate) if ate else t:.3f}']
    subprocess.run(cmd + [str(saida)], check=True)
mm = lambda s: f'{int(s // 60)}:{int(s % 60):02d}'
Path(str(saida) + '.capitulos.txt').write_text('0:00 Abertura\n' + ''.join(f'{mm(a)} {b}\n' for a, b in capitulos))
print('ok', saida, f'{t:.1f} s', len(pinturas), 'pinturas')
