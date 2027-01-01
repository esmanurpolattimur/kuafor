"""Kaşsız işlenen alın bölgesini oyunun yüz karelerine yerleştirir; yüzün kalanı değişmez.

Kullanım: python kassiz_birlestir.py <alin.png> <yuz_acik.png> <goz_kapali.png>
alin.png: karakter.blend'de Kas nesneleri gizliyken 2048'lik kadrajın x -0.72..0.72, z 0.46..0.80 bölgesi.
"""
import sys

import numpy as np
from PIL import Image

FRAME, N = 3.5, 2048
X0, Y1 = -0.72, 0.80
EYE = (0.336, 0.276, 0.328, 0.2)            # kapalı göz karesinin yeri (face.gdshader eye_rect)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


strip = np.asarray(Image.open(sys.argv[1]).convert("RGBA"), float)
face = np.asarray(Image.open(sys.argv[2]).convert("RGBA"), float).copy()
left, top = round((X0 / FRAME + 0.5) * N), round((0.5 - Y1 / FRAME) * N)
h, w = strip.shape[:2]
y, x = np.mgrid[0:h, 0:w]
px = ((x + left + 0.5) / N - 0.5) * FRAME
py = (0.5 - (y + top + 0.5) / N) * FRAME
ax = np.abs(px)
# Kaşın çevresi: dışına çıkıldıkça eski piksele döner
mask = smooth(0.06, 0.11, ax) * smooth(0.68, 0.62, ax) * smooth(0.475, 0.515, py) * smooth(0.785, 0.745, py)
old = face[top:top + h, left:left + w]
free = (ax < 0.05) & (py > 0.5) & (py < 0.76)
print("kaş dışında ortalama fark: %.2f / 255" % np.abs(strip - old)[free][:, :3].mean())
m = (mask * (strip[..., 3] / 255))[..., None]
old[..., :3] = old[..., :3] * (1 - m[..., :1]) + strip[..., :3] * m[..., :1]
Image.fromarray(face.round().astype(np.uint8)).save(sys.argv[2], optimize=True)

# Kapalı göz karesi: göz kapağının üstünde kalan kaş bölgesi açık kareden gelir
shut = np.asarray(Image.open(sys.argv[3]).convert("RGBA"), float).copy()
sh, sw = shut.shape[:2]
y, x = np.mgrid[0:sh, 0:sw]
u, v = EYE[0] + (x + 0.5) / sw * EYE[2], EYE[1] + (y + 0.5) / sh * EYE[3]
img = Image.fromarray(face.round().astype(np.uint8))
part = np.asarray(img.transform((sw, sh), Image.AFFINE, (EYE[2] / sw * N, 0, EYE[0] * N, 0, EYE[3] / sh * N, EYE[1] * N), Image.BICUBIC), float)
py, ax = (0.5 - v) * FRAME, np.abs(u - 0.5) * FRAME
m = (smooth(0.50, 0.545, py))[..., None]
shut[..., :3] = shut[..., :3] * (1 - m) + part[..., :3] * m
Image.fromarray(shut.round().astype(np.uint8)).save(sys.argv[3], optimize=True)
