"""Sobe a pintura no quadro 9:16 para o assunto ficar acima dos letterings (que vão de y 1040 a 1450 em 1920).
Corta `frac` do topo e completa a base com as últimas linhas da própria pintura, esticadas e escurecidas.

  python3 scripts/reels/sobe-pintura.py entrada.jpg saida.jpg [frac=0.16]
"""
import sys
import numpy as np
from PIL import Image, ImageFilter
ent, sai = sys.argv[1], sys.argv[2]; frac = float(sys.argv[3]) if len(sys.argv) > 3 else 0.16
im = Image.open(ent).convert('RGB'); w, h = im.size; d = int(h * frac)
corpo = im.crop((0, d, w, h))
base = im.crop((0, h - max(40, d // 3), w, h)).resize((w, d)).filter(ImageFilter.GaussianBlur(18))
b = np.asarray(base, np.float32) * np.linspace(0.75, 0.25, d)[:, None, None]
nova = Image.new('RGB', (w, h)); nova.paste(corpo, (0, 0)); nova.paste(Image.fromarray(b.astype(np.uint8)), (0, h - d))
# emenda suave entre a pintura e a base
a = np.asarray(nova, np.float32); z = h - d; m = 60
a[z - m:z] *= np.linspace(1, 0.8, m)[:, None, None]
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(sai, quality=95)
