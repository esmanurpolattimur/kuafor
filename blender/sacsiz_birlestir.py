"""Saçsız işlenmiş başı onaylı portreyle birleştirir: yüz, boyun ve omuz portredeki hâliyle kalır,
saç çizgisinin dışı, kulaklar ve kafa çevresi yeni görüntüden gelir.
Kullanım: python sacsiz_birlestir.py <bas.png> <yuz_acik.png> <yuz_sacsiz.png> <sac_maske.png>
                                    [<açı klasörü> <bas_tur.png>]
sac_maske: R tokalı saçın, G saç diplerinin yeri; boyanınca bu yerler renk değiştirir.
bas_tur: sacsiz_turu.py'nin on iki karesi, dörderli üç sıra.
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

bald, face, out, mask, *tour = sys.argv[1:]
a = np.asarray(Image.open(face).convert("RGBA"), float)
b = np.asarray(Image.open(bald).convert("RGBA"), float)
n = len(a)
FRAME = 3.5                                 # portrenin eni (birim)
y, x = np.mgrid[:n, :n]
x = np.abs((x + 0.5) / n - 0.5) * FRAME
y = (0.5 - (y + 0.5) / n) * FRAME
# Yüz ovali, mask_layer.gd'deki ölçülerle; saç gölgesi düşen kenar yeni görüntüden gelsin diye biraz dar
FACE_Y = [-0.80, -0.50, -0.30, 0.0, 0.35, 0.60, 0.75, 0.84]
FACE_W = [0.66, 0.66, 0.60, 0.60, 0.55, 0.45, 0.28, 0.0]
inside = np.interp(y, FACE_Y, FACE_W) - x
k = np.clip(inside / 0.09, 0, 1)
k = k * k * (3 - 2 * k)
neck = np.clip((-0.42 - y) / 0.15, 0, 1)    # çenenin altında saç yok
k = np.maximum(k, neck)[..., None]
# Saç dipleri tellerin rengine yaklaşsın
lum = b[..., :3].mean(-1)
dip = np.clip((105 - lum) / 45, 0, 1) * np.clip((y - 0.36) / 0.06, 0, 1)
b[..., :3] *= 1 + dip[..., None] * (np.array([1.12, 0.80, 0.66]) - 1)
mix = a * k + b * (1 - k)
Image.fromarray(mix.round().astype("uint8"), "RGBA").save(out, optimize=True)
print("yüzde fark", np.abs(mix - a)[inside > 0.09].max())

# ---------------------------------------------------------------- saçın yeri
lum_a, lum_m = a[..., :3].mean(-1), mix[..., :3].mean(-1)
apart = np.abs(a[..., :3] * a[..., 3:] - mix[..., :3] * mix[..., 3:]).mean(-1) / 255 + np.abs(a[..., 3] - mix[..., 3]) * .5
skin = np.clip((a[..., 0] - a[..., 2] - 62) / 25, 0, 1) * np.clip((lum_a - 120) / 30, 0, 1)      # alnın ve kulağın parlak yeri
grey = np.clip(1 - np.abs(a[..., 0] - a[..., 2]) / 14, 0, 1) * np.clip((lum_a - 95) / 30, 0, 1)      # gümüş tokalar
dark = np.clip((118 - lum_a) / 30, 0, 1)
up = np.clip((y - .30) / .06, 0, 1)
outside = np.clip((.02 - inside) / .05, 0, 1)
hair = np.maximum(np.clip((apart - 5) / 14, 0, 1), dark * up) * (1 - skin) * (1 - grey) * np.maximum(outside, dark * np.clip((y - .55) / .05, 0, 1)) * (y > -.05)
roots = np.clip((118 - lum_m) / 45, 0, 1) * np.maximum(outside, np.clip((y - .62) / .05, 0, 1)) * np.clip((y - .36) / .06, 0, 1)
m = np.zeros((n, n, 3), np.uint8)
m[..., 0], m[..., 1] = (hair * 255).round(), (roots * 255).round()
Image.fromarray(m).filter(ImageFilter.GaussianBlur(1.5)).resize((1024, 1024), Image.LANCZOS).save(mask, optimize=True)

# ---------------------------------------------------------------- dönüş kareleri
if tour:
    size, sheet = 1024, Image.new("RGBA", (4096, 3072))
    for i in range(12):
        if i == 0:
            im = Image.open(out).resize((size, size), Image.LANCZOS)
        else:
            c = np.asarray(Image.open(f"{tour[0]}/bas_{i:02d}.png").convert("RGBA").resize((size, size), Image.LANCZOS), float).copy()
            yy = (0.5 - (np.arange(size) + .5) / size)[:, None] * FRAME
            xx = ((np.arange(size) + .5) / size - .5)[None] * FRAME
            # Başın arkası: dönüşe göre solda, her yerde ya da sağda kalır
            edge = (xx < -.35) if i < 3 else (xx < -.1) if i == 3 else (xx > .1) if i == 9 else (xx > .35) if i > 9 else True
            high = np.maximum(np.clip((yy - .46) / .06, 0, 1), np.clip((yy + .50) / .06, 0, 1) * edge)
            dip = np.clip((105 - c[..., :3].mean(-1)) / 45, 0, 1) * high
            c[..., :3] *= 1 + dip[..., None] * (np.array([1.12, 0.80, 0.66]) - 1)
            im = Image.fromarray(c.round().astype("uint8"), "RGBA")
        # Saydam kenarın rengi kararmasın: dışarıya en yakın renk taşınır
        under = im.copy()
        for r in (2, 4, 8, 16):
            soft = im.convert("RGBa").filter(ImageFilter.GaussianBlur(r)).convert("RGBA")
            soft.putalpha(soft.getchannel("A").point(lambda v: 255 if v > 8 else 0))
            soft.alpha_composite(under)
            under = soft
        under.putalpha(im.getchannel("A"))
        sheet.paste(under, (i % 4 * size, i // 4 * size))
    sheet.save(tour[1], optimize=True)
