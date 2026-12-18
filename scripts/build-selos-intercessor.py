"""scripts/build-selos-intercessor.py — os 24 selos do Reel "seu santo intercessor para 2027" como imagens da
página /intercessor/.

Monta cada selo como o Reel (instagram-posts/explicativos/selos/v2/monta.py: fundo do Figma + pintura com o
canto escurecido + nome + traço + "rogai por nós"), recorta só o selo picotado e torna o vermelho em volta
transparente, para ele assentar sobre o fundo da página.

  instagram-posts/explicativos/selos/  (só local: pinturas e peças do Figma; não vai para o ar)
    --> assets/img/intercessor/NN.webp         selo inteiro, 640 px de largura, com "rogai por nós" (modal)
    --> assets/img/intercessor/frente/NN.webp  480 px, sem "rogai por nós" (grade da página)
    --> assets/img/intercessor/mini/NN.webp    220 px, sem "rogai por nós" (grade no celular, lista e fundo)

Roda só quando um selo muda. Lê as peças, nunca escreve na pasta do Reel.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
R = RAIZ / 'instagram-posts/explicativos/selos'
F = R / 'figma/recebido'
P = R / 'pinturas'
C = RAIZ / 'assets/img/cards'
SAIDA = RAIZ / 'assets/img/intercessor'

# Mesma ordem e mesmos recortes de SANTOS em monta.py (o índice é o do nome-NN.png).
SANTOS = [(C / 'aparecida.webp', .5), (P / 'imaculado-coracao.jpg', .5), (P / 'lourdes.jpg', .5), (P / 'fatima-d.png', .5), (P / 'jose.jpg', .5),
          (P / 'rita.jpg', .5), (C / 'santa-teresinha.webp', .62), (P / 'faustina.jpg', .5), (P / 'clara.jpg', .5), (P / 'francisco.jpg', .5), (P / 'bento.jpg', .5),
          (P / 'montfort.jpg', .5), (P / 'gabriel.jpg', .5), (P / 'miguel.jpg', .5), (P / 'rafael.jpg', .5), (C / 'sao-carlo-acutis.webp', .6), (P / 'josemaria.jpg', .5),
          (P / 'paulo.jpg', .5), (P / 'antonio.jpg', .5), (P / 'pio-recorte.jpg', .5), (P / 'joao-paulo-ii.jpg', .5), (P / 'gianna.jpg', .5), (P / 'dom-bosco.jpg', .5), (P / 'catarina.jpg', .5)]

pos = json.load(open(F / 'pos.json'))
px, py, pw, ph = [round(v) for v in pos['pintura']]


def pintura(n, cx):
    im = Image.open(n).convert('RGB')
    w, h = im.size
    cw = h * pw / ph
    if cw <= w:
        x0 = min(max(cx * w - cw / 2, 0), w - cw)
        im = im.crop((int(x0), 0, int(x0 + cw), h))
    else:
        ch = w * ph / pw
        y0 = (h - ch) * 0.3
        im = im.crop((0, int(y0), w, int(y0 + ch)))
    im = im.resize((pw, ph), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    yy, xx = np.mgrid[0:ph, 0:pw]
    tl = np.clip(1 - np.hypot(xx / (pw * 0.8), yy / (ph * 0.34)), 0, 1)  # canto onde fica o nome
    a *= (1 - 0.6 * tl ** 0.8)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype('uint8'))


fundo = Image.open(F / 'fundo.png').convert('RGB')
fix = {k: Image.open(F / f'{k}.png').convert('RGBA') for k in ['rogai', 'traco']}

# Máscara do selo: o papel creme (e a pintura dentro dele) contra o vermelho do fundo.
f = np.asarray(fundo).astype(np.float32)
vermelho = (f[..., 0] - f[..., 1])  # ~85 no fundo, ~6 no creme
alfa = np.clip((70 - vermelho) / 40, 0, 1)
ys, xs = np.where(alfa > 0.5)
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
caixa = (x0, y0, x1, y1)
mascara = Image.fromarray((alfa * 255).astype('uint8')).crop(caixa)

(SAIDA / 'mini').mkdir(parents=True, exist_ok=True)
(SAIDA / 'frente').mkdir(parents=True, exist_ok=True)
for i, (n, cx) in enumerate(SANTOS):
    q = fundo.copy()
    q.paste(pintura(n, cx), (px, py))
    nm = Image.open(F / f'nome-{i:02d}.png').convert('RGBA')
    nx, ny, _, nh = pos['nomes'][i]
    if nh < 45:
        ny += 40  # nome de uma linha encosta no traço
    q.paste(nm, (round(nx), round(ny)), nm)
    x, y, _, _ = pos['traco']
    q.paste(fix['traco'], (round(x), round(y)), fix['traco'])
    sem = q.copy()  # a frente da página mostra só o nome; o "rogai por nós" fica no modal
    x, y, _, _ = pos['rogai']
    q.paste(fix['rogai'], (round(x), round(y)), fix['rogai'])
    for base, saidas in [(q, [(640, SAIDA)]), (sem, [(480, SAIDA / 'frente'), (220, SAIDA / 'mini')])]:
        selo = base.crop(caixa).convert('RGBA')
        selo.putalpha(mascara)
        for largura, pasta in saidas:
            alt = round(selo.height * largura / selo.width)
            selo.resize((largura, alt), Image.LANCZOS).save(pasta / f'{i:02d}.webp', quality=82, method=6)
print(f'assets/img/intercessor: {len(SANTOS)} selos, caixa {caixa}, {x1 - x0}x{y1 - y0}')

# Imagem de compartilhamento (1200x630): o título do Reel à esquerda, três selos em leque à direita.
from PIL import ImageDraw, ImageFont
FONTES = Path.home() / 'Library/Fonts'
og = Image.new('RGB', (1200, 630), (125, 31, 24))
g = np.asarray(og).astype(np.float32)
yy, xx = np.mgrid[0:630, 0:1200]
g *= (1.12 - 0.3 * np.hypot((xx - 600) / 900, yy / 700))[..., None]  # o mesmo degradê da página
og = Image.fromarray(np.clip(g, 0, 255).astype('uint8')).convert('RGBA')
for k, (i, ang, x, y) in enumerate([(13, 9, 690, 70), (0, -7, 885, 40), (5, 2, 790, 120)]):
    s = Image.open(SAIDA / f'{i:02d}.webp').convert('RGBA')
    s = s.resize((300, round(s.height * 300 / s.width)), Image.LANCZOS).rotate(ang, expand=True, resample=Image.BICUBIC)
    sombra = Image.new('RGBA', s.size, (30, 4, 2, 0))
    sombra.putalpha(s.getchannel('A').point(lambda v: v * 0.45))
    og.alpha_composite(sombra, (x + 8, y + 14))
    og.alpha_composite(s, (x, y))
d = ImageDraw.Draw(og)
creme = (246, 240, 228)
sans = ImageFont.truetype(str(FONTES / 'CreatoDisplay-Medium.otf'), 30)
serif = ImageFont.truetype(str(FONTES / 'InstrumentSerif-Italic.ttf'), 132)
d.text((80, 150), 'S E U', font=sans, fill=creme)
d.text((70, 180), 'santo', font=serif, fill=creme)
d.text((70, 300), 'intercessor', font=serif, fill=creme)
d.text((80, 455), 'P A R A   2 0 2 7', font=sans, fill=creme)
og.convert('RGB').save(SAIDA / 'og.jpg', quality=86)
print('assets/img/intercessor/og.jpg')
