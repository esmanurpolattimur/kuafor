"""Saçın kılavuz tutamlarını kurar: her tutamın açık duruşu ve topuzdaki duruşu.
Telleri, dalgayı ve bukleyi oyun bu yolların çevresinde çizer (hair.gdshader).

Kullanım: blender -b karakter.blend --factory-startup -P sac_yollari.py -- <sac_yol.bin> [<sac.blend>]
Birim 10 cm, oyunun eksenleri: x sağ, y yukarı, z kameraya doğru.
Dosya 16 bitlik dörtlü sayılardır (Godot RGBAH): her satır bir tutam, her sütun yoldaki bir nokta; üst yarı açık saç, alt yarı topuz.
"""
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT, *REST = sys.argv[sys.argv.index("--") + 1:]
LOCKS, K = 560, 40
rng = np.random.default_rng(12)

head = bpy.data.objects["Bas"]
mesh = head.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
V = np.empty(len(mesh.vertices) * 3)
mesh.vertices.foreach_get("co", V)
V = V.reshape(-1, 3)[:, [0, 2, 1]] * (10, 10, -10)
F = [tuple(p.vertices) for p in mesh.polygons]
tree = BVHTree.FromPolygons([Vector(v) for v in V], F)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def hairline(x):
    """build_head.py'deki saç çizgisi, 10 cm biriminde"""
    return np.interp(np.abs(x), [0, .2, .40, .54, .62, .68, .72, 2], [.98, .97, .91, .78, .60, .46, .40, .40])


CENTER = np.array([0, 0.62, 0.35])


def surface(p):
    """En yakın yüzey noktası, dışa bakan yön ve yüzeyden uzaklık (içeride eksi)."""
    hit, far, true = np.empty_like(p), np.empty(len(p)), np.empty_like(p)
    for i, v in enumerate(p):
        h, n, _, d = tree.find_nearest(Vector(v))
        hit[i], true[i] = h, n
    out = unit((hit - CENTER) / (1.0, 1.1, 1.3))
    low = hit[:, 1] < 0.1                       # boyun ve omuz: yüzeyin kendi eğimi gibi
    neck = unit(np.stack([hit[:, 0], np.full(len(p), .25), hit[:, 2] - 0.35], 1))
    out = np.where(low[:, None], neck, out)
    # Ense içe kıvrılır: orada yüzeyin gerçek eğimi kullanılır
    nape = smooth(-.15, -.35, hit[:, 2]) * smooth(.75, .55, hit[:, 1])
    out = unit(out + (true - out) * nape[:, None])
    d = ((p - hit) * out).sum(1)
    # Arkada yüzeyden uzakta sarkan saç omuza yapışık sayılmasın
    back = smooth(-.15, -.35, p[:, 2])
    real = np.linalg.norm(p - hit, axis=1) * np.where(((p - hit) * true).sum(1) < 0, -1, 1)
    return hit, out, d + (real - d) * back


# --------------------------------------------------------------- kökler
x, y, z = V.T
ear = (np.abs(x) > .66) & (y < .50) & (z > -.30)
# Ensedeki saç çizgisi, sacsiz_turu.py'nin boyadığıyla aynı
nape_line = np.interp(np.abs(x), [0, .5, .66, .74, 2], [-.33, -.27, -.10, .36, .40])
ok = ((y > hairline(x)) | ((z < -.06) & (y > nape_line))) & ~ear
pool = V[ok]
near = pool[:, 1] - hairline(pool[:, 0])
weight = 1 + 1.6 * ((pool[:, 2] > 0) & (near < .22))
# Birbirinden uzak noktalar seç: kel yer kalmasın
cand = pool[rng.choice(len(pool), min(len(pool), 9000), replace=False, p=weight / weight.sum())]
front_bias = 1 - 0.30 * ((cand[:, 2] > 0) & (cand[:, 1] - hairline(cand[:, 0]) < .25))
# Ayrıkta kökler sık: saç derisi geniş bir yol gibi açılmasın
front_bias = front_bias * (1 - .45 * ((np.abs(cand[:, 0] - .10) < .13) & (cand[:, 2] > -.15) & (cand[:, 1] > .9)))
front_bias = front_bias * (1 - .40 * (np.linalg.norm(cand - [.05, 1.34, -.15], axis=1) < .38))      # tepe noktası da
far = np.full(len(cand), 9.0)
chosen = [0]
for _ in range(LOCKS - 1):
    far = np.minimum(far, np.linalg.norm(cand - cand[chosen[-1]], axis=1) / front_bias)
    chosen.append(int(far.argmax()))
root = cand[chosen]
PART = 0.10                                     # ayrık çizgisi ortanın biraz sağında
side = np.where(root[:, 0] + rng.normal(0, .016, LOCKS) > PART, 1.0, -1.0)

# --------------------------------------------------------------- açık saç
deep = rng.uniform(0, 1, LOCKS)                 # 0 alt kat, 1 üst kat
lift = .030 + .150 * deep                       # üst kat kafadan kalkık durur: hacim buradan gelir
uneven = rng.normal(0, .060, LOCKS) + .22 * deep ** 2      # katlı kesim: üst kat daha kısa
ahead_ = root[:, 2] > .15
TIPS = [np.where(ahead_, a, b) + uneven * c for a, b, c in ((-1.26, -1.34, 1.3), (-.78, -.88, 1), (-.24, -.33, .7))]      # uzun, orta, kısa
LONG = 84
step = 4.4 / (LONG - 1)
p = root.copy()
_, n, _ = surface(p)
CROWN = np.array([PART * .5, 0, -.12])            # ayrık burada biter; arkada saç tepeden çevreye dökülür


def parting(p):
    """Tepede saçın yattığı yön: önde ayrığın iki yanına, arkada tepeden dışarı"""
    around = (p - CROWN) * (1, 0, 1)
    around = unit(around + np.array([0, 0, -.05]))
    behind = smooth(.05, -.25, p[:, 2])[:, None]
    return unit(np.stack([side, 0 * side, 0 * side], 1) * (1 - behind) + around * behind)


way = unit(n * .35 + parting(p) * .8)
down = [p.copy()]
FREE = [(-2, .46), (-.9, .46), (-.55, .56), (-.2, .69), (.2, .735), (.45, .70), (.70, .58), (.85, .44), (.95, .24), (1.02, .0)]
for i in range(1, LONG):
    _, n, d = surface(p)
    top = (smooth(.10, .75, n[:, 1]) * smooth(.2, .5, p[:, 1]))[:, None]      # omuz tepe sayılmaz
    ahead = smooth(.3, 1.1, p[:, 2])[:, None]   # alnın önündekiler geriye de yatar
    spread = parting(p) + np.array([0, -.15, 0]) + np.array([0, .05, -.55]) * ahead
    want = spread * top + np.array([0, -1.0, 0]) * (1 - .75 * top)
    hug = smooth(2.2, .8, d / lift)[:, None]
    inward = np.minimum((want * n).sum(1), 0)[:, None]
    want = unit(want - n * inward * hug)
    # Arkada saç kafayı izler, perde gibi açıkta sarkmaz
    pull = smooth(1.1, 2.4, d / lift) * smooth(.05, -.25, p[:, 2]) * smooth(.0, .5, p[:, 1])
    way = unit(way * .45 + (want - n * .8 * pull[:, None]) * .55)
    p = p + way * step
    for _ in range(2):
        hit, n, d = surface(p)
        rise = (.020 + .03 * deep + (lift - .020 - .03 * deep) * smooth(1, 15, i)) * np.where(p[:, 1] < -.3, .5, 1)
        p = p + n * np.maximum(rise - d, 0)[:, None]
    # Yüz açık kalsın
    edge = np.interp(p[:, 1], *zip(*FREE)) + .06 * (1 - deep)
    infront = (p[:, 2] > .2) & (p[:, 1] < 1.0)
    p[:, 0] = np.where(infront, side * np.maximum(side * p[:, 0], edge), p[:, 0])
    down.append(p.copy())
down = np.stack(down, 1)
for _ in range(3):                               # kırıkları yumuşat
    down[:, 1:-1] = down[:, 1:-1] * .5 + (down[:, :-2] + down[:, 2:]) * .25
# Uçtan keser, kalan boyu eşit aralıklı noktalara böler
cut, part_of = [], np.ones((3, LOCKS))
for n_, (path, tip) in enumerate(zip(down, TIPS[0])):
    low = np.nonzero(path[:, 1] < tip)[0]
    path = path[:max(low[0] + 1, 6)] if len(low) else path
    for m_ in (1, 2):                           # orta ve kısa kesimin yoldaki yeri, 0..1
        far_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
        low = np.nonzero(path[:, 1] < TIPS[m_][n_])[0]
        part_of[m_, n_] = far_[max(low[0], 4)] / far_[-1] if len(low) else 1
    s_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    cut.append(np.stack([np.interp(np.linspace(0, s_[-1], K), s_, path[:, c]) for c in range(3)], 1))
down = np.stack(cut)
# Saç başı sarsın: kulağın dışında kalan genişlik toplanır
wide = np.abs(down[..., 0])
most = np.interp(down[..., 1], [-1.3, -.3, .45, .7, .9, 1.05, 1.2, 1.3, 1.4, 1.5], [.86, 1.02, 1.08, 1.05, .97, .88, .76, .65, .52, .38])
inner = most * .78
down[..., 0] = np.sign(down[..., 0]) * np.where(wide > inner, inner + (most - inner) * (1 - np.exp(-(wide - inner) / (most - inner) * .8)), wide)

# --------------------------------------------------------------- topuz
TOP, BALL, R = np.array([0, 1.45, .18]), np.array([0, 1.63, .22]), .260
climb = 19
p = root.copy()
ring = unit(rng.normal(size=(LOCKS, 3)) * (1, .2, 1))
bun = [p.copy()]
for i in range(1, climb):
    left = (TOP + ring * .05) - p
    p = p + left / (climb - i)
    for _ in range(2):
        hit, n, d = surface(p)
        p = p + n * np.maximum(.006 - d, 0)[:, None]
    hit, n, d = surface(p)
    hold = (.018 + .035 * deep) * np.sin(np.pi * min(i / climb + .12, 1)) + .006
    p = p + n * np.maximum(hold - d, -.2)[:, None] * min(1, (climb - i) / 3)
    bun.append(p.copy())
a0 = np.arctan2(ring[:, 2], ring[:, 0])
turns = rng.uniform(.9, 1.5, LOCKS) * 2 * np.pi
reach = rng.uniform(.25, 1.25, LOCKS)            # topuzda vardığı enlem
tilt, tilt_a = rng.normal(0, .22, LOCKS), rng.uniform(0, 6.28, LOCKS)
rad = R * (.86 + .16 * deep)
for i in range(climb, K):
    t = (i - climb + 1) / (K - climb)
    lat = -1.25 + (1.25 + reach) * smooth(0, 1, t) ** .8
    a = a0 + turns * t
    q = np.stack([np.cos(lat) * np.cos(a), np.sin(lat) * .86, np.cos(lat) * np.sin(a)], 1)
    q[:, 1] += np.cos(lat) * tilt * np.cos(a - tilt_a)
    bun.append(BALL + q * rad[:, None])
bun = np.stack(bun, 1)
for _ in range(2):
    bun[:, 1:-1] = bun[:, 1:-1] * .5 + (bun[:, :-2] + bun[:, 2:]) * .25

# Başın önünde mi, arkasında mı çizilecek: kulak hizasının gerisine dökülenler arkada
mid = np.stack([d[int(K * .35):max(int(K * f), int(K * .35) + 1)].mean(0) for d, f in zip(down, part_of[1])])
front = (root[:, 2] > .15) | ((mid[:, 2] > .05) & (root[:, 2] > -.1))
print("TUTAM", LOCKS, "önde", int(front.sum()), "uç y", down[:, -1, 1].min().round(2), down[:, -1, 1].max().round(2), "x", np.abs(down[..., 0]).max().round(2))
# Bukle ve dalgada bir araya gelen tutamlar: her tutam en yakın öncüsünü izler
groups = front * 2 + (side > 0)
lead = np.arange(LOCKS)
for g in np.unique(groups):
    own = np.nonzero(groups == g)[0]
    far, picks = np.full(len(own), 9.0), [0]
    at = np.concatenate([down[own, 8], down[own, 19] * 1.4], 1)
    for _ in range(max(len(own) // 5 - 1, 0)):
        far = np.minimum(far, np.linalg.norm(at - at[picks[-1]], axis=1))
        picks.append(int(far.argmax()))
    lead[own] = own[picks][np.linalg.norm(at[:, None] - at[picks], axis=2).argmin(1)]
order = np.argsort(~front, kind="stable")        # önce öndekiler
down, bun, front, deep = down[order], bun[order], front[order], deep[order]
part_of = part_of[:, order]
lead = np.argsort(order)[lead[order]]

inside_ = [float((surface(q[:, k])[2] < 0).mean()) for q in (down, bun) for k in (3, 6, 10)]
print("kafanın içinde kalan", np.round(inside_, 3))
data = np.ones((LOCKS * 2, K, 4), np.float32)
data[:LOCKS, :, :3], data[LOCKS:, :, :3] = down, bun
data[:LOCKS, :, 3] = front[:, None]
data[:LOCKS, 1, 3] = lead                        # ikinci sütun: öncü tutamın sırası
data[:LOCKS, 2, 3], data[:LOCKS, 3, 3] = part_of[1], part_of[2]      # orta ve kısa kesim
data[LOCKS:, :, 3] = deep[:, None]
data.astype("<f2").tofile(OUT)

if REST:
    for o in list(bpy.data.objects):
        if o is not head:
            bpy.data.objects.remove(o)
    for name, path in (("AcikSac", down), ("Topuz", bun)):
        hc = bpy.data.hair_curves.new(name)
        hc.add_curves([K] * LOCKS)
        pos = path[..., [0, 2, 1]] * (.1, -.1, .1)
        hc.attributes["position"].data.foreach_set("vector", pos.astype(np.float32).ravel())
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, hc))
    head.data.materials.clear()
    for block in (bpy.data.images, bpy.data.materials, bpy.data.curves):
        for b in list(block):
            block.remove(b)
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"//" + b"x" * 400
                    space.params.directory = b"//"
    bpy.context.scene.render.filepath = "//" + "x" * 600     # eski yolun kalıntısı dosyada kalmasın
    bpy.context.scene.render.filepath = "//sac.png"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=REST[0], compress=True)
print("TAMAM")
