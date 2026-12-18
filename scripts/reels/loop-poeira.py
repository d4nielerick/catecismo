"""Loop de fundo (sobreposição em modo screen) para os vídeos horizontais: poeira dourada subindo devagar,
com brilho que pisca, e uma luz quente larga que respira. Fundo preto (no screen, preto não muda nada).
O loop fecha sem emenda: tudo é periódico no tempo T.

  python3 scripts/reels/loop-poeira.py saida.mp4 [segundos=12] [largura=1920] [altura=1080]
"""
import subprocess, sys
import numpy as np
saida = sys.argv[1]; T = float(sys.argv[2]) if len(sys.argv) > 2 else 12.0
W = int(sys.argv[3]) if len(sys.argv) > 3 else 1920; H = int(sys.argv[4]) if len(sys.argv) > 4 else 1080
FPS = 30; N = int(T * FPS)
r = np.random.default_rng(7)
P = 70
x0, y0 = r.uniform(0, W, P), r.uniform(0, H, P)
volta = r.integers(1, 3, P)                       # quantas vezes cada partícula atravessa a tela no loop (inteiro: fecha sem emenda)
raio = r.uniform(1.2, 5.5, P) ** 1.2
forca = r.uniform(0.25, 0.9, P) * (raio < 3) + r.uniform(0.08, 0.3, P) * (raio >= 3)   # grandes = bokeh fraco
fase, osc = r.uniform(0, 2 * np.pi, P), r.integers(1, 4, P)
cor = np.array([255, 214, 150], np.float32)
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
ff = subprocess.Popen(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                       '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p', saida], stdin=subprocess.PIPE)
for q in range(N):
    s = q / N                                       # 0..1 ao longo do loop
    luz = np.zeros((H, W), np.float32)
    # luz quente larga, respirando e deslizando devagar
    gx = W * (0.55 + 0.25 * np.sin(2 * np.pi * s)); gy = H * (0.35 + 0.1 * np.cos(2 * np.pi * s))
    luz += 0.10 * (0.7 + 0.3 * np.sin(2 * np.pi * 2 * s)) * np.exp(-(((XX - gx) / (W * 0.45)) ** 2 + ((YY - gy) / (H * 0.6)) ** 2))
    for k in range(P):
        x = (x0[k] + 18 * np.sin(2 * np.pi * osc[k] * s + fase[k])) % W
        y = (y0[k] - volta[k] * (H + 40) * s) % (H + 40) - 20
        b = forca[k] * (0.55 + 0.45 * np.sin(2 * np.pi * osc[k] * 2 * s + fase[k]))
        R = int(raio[k] * 4) + 2
        xa, xb, ya, yb = max(0, int(x) - R), min(W, int(x) + R), max(0, int(y) - R), min(H, int(y) + R)
        if xa >= xb or ya >= yb: continue
        luz[ya:yb, xa:xb] += b * np.exp(-(((XX[ya:yb, xa:xb] - x) ** 2 + (YY[ya:yb, xa:xb] - y) ** 2) / (raio[k] ** 2)))
    ff.stdin.write(np.clip(luz[..., None] * cor, 0, 255).astype(np.uint8).tobytes())
ff.stdin.close(); ff.wait(); print('ok', saida, N, 'quadros')
