"""Clipe de light leak sobre preto (para sobrepor em modo screen), o mesmo desenho da transição 'leak' do
evangelho-ilustrado.py, com um clarão quente no meio para esconder o corte de imagem por baixo.

  python3 scripts/reels/leak-clip.py saida.mp4 [semente=1] [segundos=1.6] [largura=1920] [altura=1080]
"""
import subprocess, sys
import numpy as np
saida = sys.argv[1]; seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
T = float(sys.argv[3]) if len(sys.argv) > 3 else 1.6
W = int(sys.argv[4]) if len(sys.argv) > 4 else 1920; H = int(sys.argv[5]) if len(sys.argv) > 5 else 1080
FPS = 30; N = int(T * FPS)
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
VAZAMENTOS = [((255, 120, 40), (0.95, 0.65), 0.00, 1.00), ((235, 60, 90), (0.70, 0.5), 0.10, 0.75), ((255, 196, 110), (0.55, 0.38), 0.05, 0.85)]
r = np.random.default_rng(seed); ang = np.radians(r.uniform(18, 38)) * (1 if seed % 2 else -1)
ca, sa = np.cos(ang), np.sin(ang)
x, y = (XX - W / 2) / W, (YY - H / 2) / H
u, v = x * ca + y * sa, -x * sa + y * ca
cvs = [r.uniform(-0.3, 0.3) for _ in VAZAMENTOS]; dus = [r.uniform(-0.1, 0.1) for _ in VAZAMENTOS]
ff = subprocess.Popen(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                       '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p', saida], stdin=subprocess.PIPE)
for q in range(N):
    p = q / (N - 1); luz = np.zeros((H, W, 3), np.float32)
    for k, (cor, (lu, lv), atraso, forca) in enumerate(VAZAMENTOS):
        s = min(1.0, max(0.0, (p - atraso) / (1 - atraso)))
        g = np.exp(-(((u - (-1.1 + 2.2 * s + dus[k])) / lu) ** 2 + ((v - cvs[k]) / lv) ** 2) * 2.2) * forca * np.sin(np.pi * s) ** 0.8
        luz += np.array(cor, np.float32) * g[..., None]
    feixe = np.exp(-(((u - (-1.2 + 2.4 * p)) / 0.07) ** 2)) * np.exp(-(v / 0.9) ** 2) * np.sin(np.pi * p) ** 1.2
    luz += np.array([255, 214, 160], np.float32) * feixe[..., None] * 0.9
    luz += np.array([255, 200, 140], np.float32) * 0.55 * np.exp(-((p - 0.5) / 0.12) ** 2)   # clarão no meio: o corte some
    ff.stdin.write(np.clip(luz, 0, 255).astype(np.uint8).tobytes())
ff.stdin.close(); ff.wait(); print('ok', saida, N, 'quadros')
