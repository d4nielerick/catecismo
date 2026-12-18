"""Para retratos que ocupam o quadro inteiro: reduz a pintura e a encosta no alto, sobre uma cópia
ampliada, desfocada e escurecida dela mesma, para o assunto ficar acima dos letterings (y 1040–1450 em 1920).

  python3 scripts/reels/reduz-pintura.py entrada.jpg saida.jpg [escala=0.6]
"""
import sys
import numpy as np
from PIL import Image, ImageFilter
ent, sai = sys.argv[1], sys.argv[2]; esc = float(sys.argv[3]) if len(sys.argv) > 3 else 0.6
im = Image.open(ent).convert('RGB'); w, h = im.size
fundo = im.resize((int(w * 1.3), int(h * 1.3))).crop((int(w * .15), int(h * .15), int(w * .15) + w, int(h * .15) + h)).filter(ImageFilter.GaussianBlur(40))
fundo = Image.fromarray((np.asarray(fundo, np.float32) * 0.6).astype(np.uint8))
pw, ph = int(w * esc), int(h * esc); p = im.resize((pw, ph), Image.LANCZOS)
x, y = (w - pw) // 2, int(h * 0.06)
# máscara com bordas suaves
m = np.ones((ph, pw), np.float32); f = 90
for i in range(f):
    v = (i + 1) / f; m[i, :] = np.minimum(m[i, :], v); m[-1 - i, :] = np.minimum(m[-1 - i, :], v); m[:, i] = np.minimum(m[:, i], v); m[:, -1 - i] = np.minimum(m[:, -1 - i], v)
fundo.paste(p, (x, y), Image.fromarray((m * 255).astype(np.uint8)))
fundo.save(sai, quality=95)
