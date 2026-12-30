"""Karakterin başını kurar ve karşıdan render alır.

Başlangıç ağı: Blender Studio "Human Base Meshes" v1.4.1 (CC0).
Kullanım:
  blender -b --factory-startup -P build_head.py -- --bundle <human_base_meshes_bundle.blend>
      --eyes open|half|closed --out <png> [--res 1024] [--samples 48] [--save <blend>]

Birim metre. Yüz -Y yönüne bakar; x=0 yüzün ortası, z=0 kadrajın ortasıdır.
"""
import argparse
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ap = argparse.ArgumentParser()
ap.add_argument("--bundle", required=True)
ap.add_argument("--eyes", choices=("open", "half", "closed"), default="open")
ap.add_argument("--out", required=True)
ap.add_argument("--res", type=int, default=1024)
ap.add_argument("--samples", type=int, default=48)
ap.add_argument("--threads", type=int, default=0)
ap.add_argument("--map", type=int, default=3072)
ap.add_argument("--hair-density", type=float, default=1.0)
ap.add_argument("--crop", type=float, nargs=4, help="önizleme alanı: x0 x1 z0 z1 (metre)")
ap.add_argument("--cache", help="hazırlanmış ağın önbelleği (.npz)")
ap.add_argument("--maps", help="oyun için geometri haritaları ve GLB klasörü")
ap.add_argument("--save")
ap.add_argument("--no-hair", action="store_true")
ap.add_argument("--no-render", action="store_true", help="görüntü almadan yalnızca --save / --maps")
A = ap.parse_args(sys.argv[sys.argv.index("--") + 1:])

FRAME = 0.35            # kadrajın kenar uzunluğu
MAP = A.map              # önden izdüşümlü boya haritası
rng = np.random.default_rng(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
_t0 = time.time()


def lap(what):
    print("SÜRE %5.1f sn  %s" % (time.time() - _t0, what), flush=True)



def scrub_paths():
    """Dosya tarayıcısında kalan kişisel klasör yolunu (tampon artığı dahil) siler."""
    for screen in bpy.data.screens:
        for area_ in screen.areas:
            for space in area_.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"//" + b"x" * 400
                    space.params.directory = b"//"


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def gauss(d2, r):
    return np.exp(-d2 / (2 * r * r))


# ---------------------------------------------------------------- ağ
def load_base():
    BODY = "GEO-body_female_realistic"
    with bpy.data.libraries.load(A.bundle) as (src, dst):
        dst.objects = [BODY, BODY + ".eye.L", BODY + ".eye.R"]
    body, *eye_src = dst.objects
    for o in dst.objects:
        scene.collection.objects.link(o)
    mr = body.modifiers[0]
    mr.levels = mr.render_levels = mr.total_levels
    bpy.context.view_layer.update()


    def world_mesh(o):
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        v = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", v)
        m = np.array(o.matrix_world)
        v = v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        idx = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", idx)
        tot = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_total", tot)
        ev.to_mesh_clear()
        return v.astype(np.float64), idx, tot


    V, idx, tot = world_mesh(body)
    assert (tot == 4).all()
    F = idx.reshape(-1, 4)
    origin = np.array([body.matrix_world.translation.x, 0, V[:, 2].max() - 0.145])
    V -= origin
    keep = (V[:, 2] > -0.24)[F].all(1)
    F = F[keep]
    used, inv = np.unique(F, return_inverse=True)
    V, F = V[used], inv.reshape(-1, 4)

    eyes = []
    for o in eye_src:
        ev, ei, et = world_mesh(o)
        ev -= origin
        polys = np.split(ei, np.cumsum(et)[:-1])
        c = (ev.min(0) + ev.max(0)) / 2
        eyes.append({"v": ev, "f": [p.tolist() for p in polys], "c": c, "r": (ev[:, 0].max() - ev[:, 0].min()) / 2})
    for o in list(dst.objects):
        bpy.data.objects.remove(o)
    return V, F, eyes


if A.cache and os.path.exists(A.cache):
    z = np.load(A.cache, allow_pickle=True)
    V, F, eyes = z["V"], z["F"], list(z["eyes"])
else:
    V, F, eyes = load_base()
    if A.cache:
        np.savez(A.cache, V=V, F=F, eyes=np.array(eyes, dtype=object))
lap("ağ")

# ---------------------------------------------------------------- özgün oranlar
MOUTH_Z = -0.0306


def reshape_face(P):
    P = P.copy()
    front = smooth(0.0, -0.05, P[:, 1])
    x, z = P[:, 0], P[:, 2]
    # daha dolgun dudaklar
    w = gauss((x / 1.7) ** 2 + (z - MOUTH_Z) ** 2, 0.011) * front
    P[:, 2] += (z - MOUTH_Z) * 0.24 * w
    P[:, 1] -= 0.0016 * w
    P[:, 0] += x * 0.04 * w
    # daha belirgin çene hattı, biraz daha ince burun kemiği
    w = gauss((np.abs(x) - 0.052) ** 2 + (z + 0.045) ** 2, 0.02) * smooth(0.04, -0.02, P[:, 1])
    P[:, 0] += np.sign(x) * 0.0022 * w
    w = gauss(x ** 2 + (z - 0.008) ** 2, 0.013) * front
    P[:, 0] *= 1 - 0.14 * w
    P[:, 0] *= 1 - 0.045 * smooth(0.02, -0.06, z) * smooth(-0.11, -0.08, z)
    return P


V = reshape_face(V)
V[:, 0] *= 1 - 0.10 * smooth(-0.065, -0.095, V[:, 2]) * smooth(0.10, 0.07, np.abs(V[:, 0]))
EYE_SCALE = 1.13
for e in eyes:
    c = e["c"]
    d = V - c
    w = gauss((d[:, 0] / 1.25) ** 2 + d[:, 2] ** 2, 0.0125) * smooth(0.03, 0.0, d[:, 1])
    V += d * ((EYE_SCALE - 1) * w)[:, None]
    e["v"] = c + (e["v"] - c) * EYE_SCALE
    e["r"] *= EYE_SCALE


# ---------------------------------------------------------------- göz kapakları
def skin_tree(P):
    return BVHTree.FromPolygons(P.tolist(), F.tolist())


def lid_margins(P):
    """Her göz için, önden bakınca açıklığın alt/üst açısı (göz küresinin x ekseni çevresinde)."""
    tree = skin_tree(P)
    out = []
    for e in eyes:
        c, r = e["c"], e["r"]
        xs, lo, hi = [], [], []
        for dx in np.linspace(-1.25, 1.25, 101) * r:
            zs = np.linspace(-0.75, 0.75, 121) * r
            seen = []
            for dz in zs:
                q = r * r - dx * dx - dz * dz
                ball = c[1] - np.sqrt(q) if q > 0 else 1.0
                hit = tree.ray_cast(Vector((c[0] + dx, -0.5, c[2] + dz)), Vector((0, 1, 0)))[0]
                seen.append(hit is None or hit.y > min(ball, c[1] + 0.004))
            seen = np.array(seen)
            if seen.sum() >= 2:
                zz = zs[seen]
                xs.append(dx); lo.append(zz.min()); hi.append(zz.max())
        out.append((np.array(xs), np.array(lo), np.array(hi)))
    return out


margins = lid_margins(V)
for (xs, lo, hi), e in zip(margins, eyes):
    print("GÖZ merkez", e["c"].round(4), "r %.4f" % e["r"], "açıklık x %.4f..%.4f" % (xs[0], xs[-1]),
          "yükseklik %.4f" % (hi - lo).max())


def relax_lid(P, i, weight, steps=140):
    """Kapanan kapakta gerilen eski kıvrımı yumuşatır."""
    local = np.full(len(P), -1)
    local[i] = np.arange(len(i))
    q = local[F]
    q = q[(q >= 0).all(1)]
    a, b = q.ravel(), np.roll(q, -1, 1).ravel()
    count = np.maximum(np.bincount(a, minlength=len(i)) + np.bincount(b, minlength=len(i)), 1)
    X = P[i]
    for _ in range(steps):
        mean = np.stack([np.bincount(a, X[b, k], len(i)) + np.bincount(b, X[a, k], len(i)) for k in range(3)], 1)
        X += (mean / count[:, None] - X) * (weight * (count > 1))[:, None]
    P[i] = X


def close_lids(P, amount):
    """amount 0: ağdaki açıklık, 1: tamamen kapalı."""
    P = P.copy()
    for (xs, lo, hi), e in zip(margins, eyes):
        c, r = e["c"], e["r"]
        d = P - c
        near = (np.abs(d[:, 0]) < 2.0 * r) & (np.abs(d[:, 2]) < 1.9 * r) & (d[:, 1] < 0.35 * r)
        i = np.where(near)[0]
        dx, dy, dz = d[i].T
        rad = np.hypot(dy, dz)
        ang = np.arctan2(dz, -dy)
        xc = np.clip(dx, xs[0], xs[-1])
        rx = np.sqrt(np.maximum(r * r - xc * xc, (0.45 * r) ** 2))
        k = np.ones(7) / 7
        soft = lambda q: np.convolve(np.pad(q, 3, "edge"), k, "valid")
        up = np.arcsin(np.clip(np.interp(xc, xs, soft(hi)) / rx, -0.95, 0.95))
        dn = np.arcsin(np.clip(np.interp(xc, xs, soft(lo)) / rx, -0.95, 0.95))
        seam = dn + (up - dn) * 0.10
        up1, dn1 = up + (seam - up) * amount, dn + (seam - 0.02 - dn) * amount
        top, bot = 1.12, -1.0
        side = smooth(1.95 * r, 1.08 * r, np.abs(dx))
        s_up = np.clip((ang - up) / (top - up), 0, 1)
        s_dn = np.clip((dn - ang) / (dn - bot), 0, 1)
        new = np.where(ang >= (up + dn) / 2, np.where(ang < up, up1, ang + (up1 - up) * (1 - s_up) ** 2),
                       np.where(ang > dn, dn1, ang + (dn1 - dn) * (1 - s_dn) ** 2))
        new = ang + (new - ang) * side
        need = np.sqrt(np.maximum((r + 0.0012) ** 2 - dx ** 2, 0))
        lift = smooth(1.02 * r, 0.6 * r, np.abs(dx)) * amount * smooth(0.95, 0.35, np.abs(new - seam))
        rad = np.where(dy < 0, rad + np.maximum(need - rad, 0) * lift, rad)
        # göz köşelerinde küre açısı tanımsızlaşır; orada kapağı doğrudan dikeyde kapat
        h, l = np.interp(xc, xs, soft(hi)), np.interp(xc, xs, soft(lo))
        zs = l + 0.10 * (h - l)
        pad = 0.0022 * smooth(0.62 * r, 0.80 * r, np.abs(dx)) * (amount > 0.5)
        h, l = h + pad, l - pad
        h1, l1 = h + (zs - h) * amount, l + (zs - 0.0002 - l) * amount
        fade = lambda q: np.clip(1 - q / 0.012, 0, 1) ** 2
        z_lin = np.where(dz >= (h + l) / 2, np.where(dz < h, h1, dz + (h1 - h) * fade(dz - h)),
                         np.where(dz > l, l1, dz + (l1 - l) * fade(l - dz)))
        z_lin = dz + (z_lin - dz) * smooth(1.6 * r, 1.12 * r, np.abs(dx))
        corner = smooth(0.52 * r, 0.72 * r, np.abs(dx))
        P[i, 1] = c[1] - rad * np.cos(new) * (1 - corner) + dy * corner
        P[i, 2] = c[2] + rad * np.sin(new) * (1 - corner) + z_lin * corner
        e["seam"] = (xs, lo + 0.10 * (hi - lo))
        if amount > 0.5:
            relax_lid(P, i, smooth(0.02, 0.16, new - seam) * smooth(1.15, 0.75, new) * side)
    return P


V_raw = V
LID = {"open": 0.24, "half": 0.62, "closed": 1.0}[A.eyes]
V = V_open = close_lids(V_raw, 0.24)      # dinlenik bakış: üst kapak irisin üstünü örter
open_margins = [(xs, lo + 0.024 * (hi - lo), hi - 0.216 * (hi - lo)) for xs, lo, hi in margins]
if A.eyes != "open":
    V = close_lids(V_raw, LID)
if A.eyes == "closed":
    for e in eyes:                        # küre, kapanan kapağın arkasında kalsın
        e["v"] = e["c"] + (e["v"] - e["c"]) * 0.90
tree = skin_tree(V)
tree_open = skin_tree(V_open) if A.eyes != "open" else tree
lid_line = [hi + (lo + 0.10 * (hi - lo) - hi) * LID for xs, lo, hi in margins]


def front_y(x, z, t=None):
    hit = (t or tree).ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)))[0]
    return hit.y if hit else None


# oyundaki göz kırpma, kapağı bu iki çizgi arasında kaydırır (metre, gözün merkezine göre, dışa doğru +x)
s_ = np.linspace(-0.018, 0.018, 13)
for tag, pick in (("ACIK", lambda i: open_margins[i][2]), ("KAPALI", lambda i: eyes[i].get("seam", (0, margins[i][1]))[1])):
    both = [np.interp(s_ * np.sign(eyes[i]["c"][0]), margins[i][0], pick(i)) for i in (0, 1)]
    print("CIZGI", tag, [round(float(v) * 1000, 2) for v in np.mean(both, 0)])
lap("kapaklar")
# ---------------------------------------------------------------- boya haritaları
gx, gz = np.meshgrid((np.arange(MAP) + 0.5) / MAP * FRAME - FRAME / 2,
                     (np.arange(MAP) + 0.5) / MAP * FRAME - FRAME / 2)
gx, gz = gx.astype(np.float32), gz.astype(np.float32)
ax = np.abs(gx)


def noise(scale, octaves=3, seed=0):
    """0..1 aralığında yumuşak değer gürültüsü; scale metre cinsinden."""
    r = np.random.default_rng(seed)
    out, amp, total = np.zeros_like(gx), 1.0, 0.0
    for _ in range(octaves):
        n = int(np.ceil(FRAME / scale)) + 3
        g = r.random((n, n), np.float32)
        u, w = (gx + FRAME / 2) / scale, (gz + FRAME / 2) / scale
        iu, iw = u.astype(int), w.astype(int)
        fu, fw = u - iu, w - iw
        fu, fw = fu * fu * (3 - 2 * fu), fw * fw * (3 - 2 * fw)
        out += amp * ((g[iw, iu] * (1 - fu) + g[iw, iu + 1] * fu) * (1 - fw)
                      + (g[iw + 1, iu] * (1 - fu) + g[iw + 1, iu + 1] * fu) * fw)
        total += amp
        amp *= 0.5
        scale *= 0.5
    return out / total


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def blend(img, color, w):
    img += (color - img) * w[..., None]


col = np.empty((MAP, MAP, 3), np.float32)
col[:] = rgb("e3ae8e")
n_big, n_mid, n_fine = noise(0.03, 3, 1), noise(0.006, 3, 2), noise(0.0012, 2, 3)
col *= (1 + (n_big - 0.5) * 0.07 + (n_mid - 0.5) * 0.05 + (n_fine - 0.5) * 0.04)[..., None]
# alın ve çene daha sarı, yanak ve burun daha pembe
blend(col, rgb("e6b48d"), 0.5 * smooth(0.05, 0.09, gz))
blend(col, rgb("e08f7c"), 0.40 * gauss((ax - 0.046) ** 2 + ((gz - 0.004) / 0.8) ** 2, 0.017))
blend(col, rgb("d98a74"), 0.42 * gauss((gx / 0.8) ** 2 + ((gz - 0.008) / 1.2) ** 2, 0.011))
blend(col, rgb("dd9a84"), 0.35 * gauss(gx ** 2 + (gz + 0.068) ** 2, 0.012))
for e in eyes:
    cx, cz = e["c"][0], e["c"][2]
    blend(col, rgb("cf8f77"), 0.5 * gauss(((gx - cx) / 1.45) ** 2 + (gz - cz - 0.006) ** 2, 0.0105))
    blend(col, rgb("bd7a6b"), 0.35 * gauss(((gx - cx) / 1.6) ** 2 + (gz - cz + 0.013) ** 2, 0.0045))

for e, (xs, lo, hi), lid in zip(eyes, open_margins, lid_line):
    dx, dz = gx - e["c"][0], gz - e["c"][2]
    inside = smooth(xs[0] - 0.001, xs[0] + 0.002, dx) * smooth(xs[-1] + 0.001, xs[-1] - 0.002, dx)
    line = lid
    blend(col, rgb("38211b"), 0.8 * inside * smooth(0.0011, 0.0002, np.abs(dz - np.interp(dx, xs, line))))
    if A.eyes != "closed":
        blend(col, rgb("bf7a62"), 0.45 * inside * smooth(-0.0002, 0.001, dz - np.interp(dx, xs, lid))
              * smooth(0.0065, 0.003, dz - np.interp(dx, xs, lid)))
        blend(col, rgb("8a5247"), 0.5 * inside * smooth(0.0010, 0.0002, np.abs(dz - np.interp(dx, xs, lo))))

    # göz pınarı
    ix = xs[0] if e["c"][0] > 0 else xs[-1]
    blend(col, rgb("dc9a8a"), 0.95 * gauss((dx - ix) ** 2 + (dz - np.interp(ix, xs, (lo + hi) / 2)) ** 2, 0.0022))
    if A.eyes == "closed":
        blend(col, rgb("c4806a"), 0.55 * smooth(1.2, 0.5, np.hypot(dx / 0.017, (dz - 0.001) / 0.011)))
# burun delikleri
nd = np.hypot((ax - 0.0076) / 0.0041 + (gz + 0.0005) * 60, (gz + 0.0006) / 0.0021)
blend(col, rgb("2a1210"), 0.95 * smooth(1.15, 0.55, nd))

# küçük lekeler: burun ve yanakta yoğun
spots = np.zeros_like(gx)
zones = [(9, 0.0, 0.016, 0.005, 0.012), (7, 0.045, 0.004, 0.012, 0.011), (8, -0.045, 0.004, 0.012, 0.011),
         (5, 0.0, 0.085, 0.03, 0.010), (3, 0.0, -0.066, 0.025, 0.006)]
for count, cx, cz, sx, sz in zones:
    for _ in range(count):
        px, pz = rng.normal(cx, sx), rng.normal(cz, sz)
        r, a = rng.uniform(0.0003, 0.0006), rng.uniform(0.25, 0.65)
        spots = np.maximum(spots, a * smooth(r * 1.7, r * 0.5, np.hypot(gx - px, gz - pz)))
blend(col, rgb("a35a48"), spots)

# dudaklar
MZ = MOUTH_Z + 0.0002
half = 0.0262
u = np.clip(ax / half, 0, 1)
bow = 0.0094 * (1 - u ** 2.1) ** 0.85 - 0.0017 * gauss(gx ** 2, 0.0032) + 0.0006 * gauss((ax - 0.006) ** 2, 0.003)
low = 0.0122 * (1 - u ** 2.3) ** 0.9
wob = (n_mid - 0.5) * 0.0012
lips = (smooth(0.0008, -0.0008, gz - MZ - bow + wob) * smooth(0.0010, -0.0010, MZ - gz - low + wob)
        * smooth(half + 0.0006, half - 0.0014, ax))
ridges = noise(0.0011, 1, 9) * 0.6 + 0.4 * (0.5 + 0.5 * np.sin(gx * 4100 + 26 * n_mid + 14 * n_big))
blend(col, rgb("cf6f70"), 0.86 * lips)
blend(col, rgb("ad4f55"), 0.55 * lips * gauss((gz - MZ) ** 2, 0.0022))
blend(col, rgb("e59a96"), 0.4 * lips * gauss((gx / 2.2) ** 2 + (gz - MZ + 0.0066) ** 2, 0.003))
col *= (1 - 0.05 * lips * (ridges - 0.5))[..., None]
# ağız çizgisi
blend(col, rgb("7a3338"), 0.75 * smooth(0.0011, 0.0002, np.abs(gz - MZ)) * smooth(half, half - 0.004, ax))


def hairline(x):
    """Verilen |x| için saç çizgisinin yüksekliği."""
    return np.interp(x, [0, 0.02, 0.040, 0.054, 0.062, 0.068, 0.072, 0.2],
                     [0.098, 0.097, 0.091, 0.078, 0.060, 0.046, 0.040, 0.040])


scalp = smooth(-0.004, 0.006, gz - hairline(ax) + (n_mid - 0.5) * 0.010 + (n_fine - 0.5) * 0.004)
blend(col, rgb("2a1610"), 0.95 * scalp)

# koyu gri üst
neck = -0.119 - 0.026 * np.sqrt(np.clip(1 - (ax / 0.066) ** 2, 0, 1))
cloth = smooth(0.0006, -0.0006, gz - neck)
weave = 0.5 + 0.25 * (np.sin(gx * 9000) + np.sin(gz * 9000))
col = col * (1 - cloth[..., None]) + (rgb("4b4745") * (0.88 + 0.2 * weave)[..., None]) * cloth[..., None]

pores = noise(0.0009, 2, 21)
height = (pores * 0.35 + n_mid * 0.15) * (1 - lips) + lips * ridges * 0.8
rough = 0.45 + 0.08 * (n_mid - 0.5) - 0.15 * lips + 0.4 * np.maximum(cloth, scalp)
data = np.dstack([height, rough, 1 - np.maximum(cloth, scalp * 0.8)]).astype(np.float32)


def image(name, arr, srgb, precise=True):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, float_buffer=precise and not srgb)
    im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    buf = np.ones((h, w, 4), np.float32)
    buf[..., :3] = np.clip(arr, 0, 1)
    im.pixels.foreach_set(buf.ravel())
    im.pack()
    return im


lap("boya")
# ---------------------------------------------------------------- malzemeler
def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    return m, nt, nt.nodes["Principled BSDF"]


def planar(nt, img, size, center=(0, 0)):
    g = nt.nodes.new("ShaderNodeNewGeometry")
    s = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(g.outputs["Position"], s.inputs[0])
    c = nt.nodes.new("ShaderNodeCombineXYZ")
    for k, (axis, mid) in enumerate((("X", center[0]), ("Z", center[1]))):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation = "MULTIPLY_ADD"
        n.inputs[1].default_value = 1 / size
        n.inputs[2].default_value = 0.5 - mid / size
        nt.links.new(s.outputs[axis], n.inputs[0])
        nt.links.new(n.outputs[0], c.inputs[k])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    t.extension = "EXTEND"
    nt.links.new(c.outputs[0], t.inputs[0])
    return t


skin, nt, bsdf = material("Cilt")
nt.links.new(planar(nt, image("cilt_renk", col, True), FRAME).outputs[0], bsdf.inputs["Base Color"])
d = planar(nt, image("cilt_veri", data, False, False), FRAME)
sep = nt.nodes.new("ShaderNodeSeparateColor")
nt.links.new(d.outputs[0], sep.inputs[0])
nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
bump = nt.nodes.new("ShaderNodeBump")
bump.inputs["Distance"].default_value = 0.0002
bump.inputs["Strength"].default_value = 0.55
nt.links.new(sep.outputs[0], bump.inputs["Height"])
nt.links.new(bump.outputs[0], bsdf.inputs["Normal"])
w = nt.nodes.new("ShaderNodeMath")
w.operation = "MULTIPLY"
w.inputs[1].default_value = 0.55
nt.links.new(sep.outputs[2], w.inputs[0])
nt.links.new(w.outputs[0], bsdf.inputs["Subsurface Weight"])
bsdf.inputs["Subsurface Radius"].default_value = (1.0, 0.36, 0.2)
bsdf.inputs["Subsurface Scale"].default_value = 0.0035
bsdf.inputs["Specular IOR Level"].default_value = 0.5

S = 1024
R = eyes[0]["r"]
qx, qz = np.meshgrid(np.linspace(-R, R, S), np.linspace(-R, R, S))
rr, th = np.hypot(qx, qz), np.arctan2(qz, qx)
ir = 0.0061 * EYE_SCALE
fib = sum(np.sin(th * k + p) * a for k, p, a in ((37, 0.4, 0.5), (71, 1.3, 0.35), (113, 2.0, 0.25), (23, 3.1, 0.4)))
eye_img = np.empty((S, S, 3), np.float32)
eye_img[:] = rgb("e6dcd6")
blend(eye_img, rgb("cf9c90"), 0.35 * smooth(ir * 1.2, R, rr))
iris = rgb("6a7048") * (1 + 0.16 * fib)[..., None]
blend(iris, rgb("94703a"), 0.75 * smooth(ir * 0.62, ir * 0.36, rr + 0.0003 * fib))
blend(iris, rgb("2c3322"), 0.9 * smooth(ir * 0.80, ir * 1.0, rr))
iris = iris * (1 - 0.35 * smooth(0, ir, qz))[..., None]
blend(eye_img, iris, smooth(ir * 1.04, ir * 0.97, rr))
blend(eye_img, rgb("0b0908"), smooth(ir * 0.40, ir * 0.35, rr))
eye_tex = image("goz_renk", eye_img, True)

# ---------------------------------------------------------------- nesneler
me = bpy.data.meshes.new("Bas")
me.from_pydata(V.tolist(), [], F.tolist())
me.polygons.foreach_set("use_smooth", np.ones(len(F), bool))
me.materials.append(skin)
head = bpy.data.objects.new("Bas", me)
scene.collection.objects.link(head)
for k, e in enumerate(eyes):
    m = bpy.data.meshes.new("Goz")
    m.from_pydata(e["v"].tolist(), [], e["f"])
    m.polygons.foreach_set("use_smooth", np.ones(len(e["f"]), bool))
    em, ent, eb = material(f"Goz{k}")
    ent.links.new(planar(ent, eye_tex, 2 * R, (e["c"][0], e["c"][2])).outputs[0], eb.inputs["Base Color"])
    eb.inputs["Roughness"].default_value = 0.35
    eb.inputs["Coat Weight"].default_value = 0.8
    eb.inputs["Coat Roughness"].default_value = 0.03
    m.materials.append(em)
    scene.collection.objects.link(bpy.data.objects.new(f"Goz{k}", m))


def curves(name, strands, radii, mat):
    """strands: (n, k, 3); radii: (n, k)"""
    n, k = strands.shape[:2]
    hc = bpy.data.hair_curves.new(name)
    hc.add_curves([k] * n)
    hc.attributes["position"].data.foreach_set("vector", strands.astype(np.float32).ravel())
    a = hc.attributes.get("radius") or hc.attributes.new("radius", "FLOAT", "POINT")
    a.data.foreach_set("value", radii.astype(np.float32).ravel())
    hc.materials.append(mat)
    o = bpy.data.objects.new(name, hc)
    scene.collection.objects.link(o)
    return o


def hair_material(name, color, rough=0.34, rand=0.25):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree
    n.nodes.remove(n.nodes["Principled BSDF"])
    h = n.nodes.new("ShaderNodeBsdfHairPrincipled")
    h.parametrization = "COLOR"
    h.inputs["Color"].default_value = (*[c ** 2.2 for c in rgb(color)], 1)
    h.inputs["Roughness"].default_value = rough
    h.inputs["Radial Roughness"].default_value = 0.4
    h.inputs["Random Roughness"].default_value = rand
    info = n.nodes.new("ShaderNodeHairInfo")
    hsv = n.nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Color"].default_value = h.inputs["Color"].default_value
    mr_ = n.nodes.new("ShaderNodeMapRange")
    mr_.inputs["To Min"].default_value = 1 - rand
    mr_.inputs["To Max"].default_value = 1 + rand * 1.6
    n.links.new(info.outputs["Random"], mr_.inputs[0])
    n.links.new(mr_.outputs[0], hsv.inputs["Value"])
    n.links.new(hsv.outputs[0], h.inputs["Color"])
    n.links.new(h.outputs[0], n.nodes["Material Output"].inputs[0])
    return m


# ---------------------------------------------------------------- kaşlar
def brow_hairs(sign):
    kx = np.array([0.0135, 0.022, 0.033, 0.043, 0.0535])
    kz = np.array([0.0575, 0.0612, 0.0655, 0.0660, 0.0605])
    kt = np.array([0.0036, 0.0044, 0.0040, 0.0029, 0.0008])
    out, rad = [], []
    for _ in range(800):
        x0 = rng.uniform(kx[0], kx[-1])
        off = np.clip(rng.normal(0, 0.45), -1, 1)
        if x0 < 0.018 and rng.random() < 0.55 * (0.018 - x0) / 0.0045 + 0.1:
            continue
        z0 = np.interp(x0, kx, kz) + off * np.interp(x0, kx, kt)
        slope = np.interp(x0 + 0.004, kx, kz) - np.interp(x0 - 0.001, kx, kz)
        base = np.arctan2(slope, 0.005)
        t = (x0 - kx[0]) / (kx[-1] - kx[0])
        ang = base + (0.95 - 1.0 * min(t * 1.8, 1)) - off * 0.40 + rng.normal(0, 0.10)
        length = rng.uniform(0.0050, 0.0088) * (1 - 0.35 * t)
        pts, x, z = [], x0, z0
        for i in range(6):
            y = front_y(sign * x, z, tree_open)
            if y is None:
                break
            pts.append((sign * x, y - 0.0002 - 0.0007 * np.sin(np.pi * i / 6), z))
            x += np.cos(ang) * length / 5
            z += np.sin(ang) * length / 5
            ang -= 0.11
        if len(pts) == 6:
            out.append(pts)
            rad.append(np.linspace(1, 0.15, 6) * rng.uniform(0.00006, 0.0001))
    return np.array(out), np.array(rad)


dark = hair_material("KasKirpik", "1e1613", 0.4, 0.2)
for sign in (-1, 1):
    s, r = brow_hairs(sign)
    curves("Kas", s, r, dark)


# ---------------------------------------------------------------- kirpikler
def lashes(e, margin, upper, lid):
    xs, lo, hi = margin
    c, r = e["c"], e["r"]
    outward = np.sign(c[0])
    closed = A.eyes == "closed"
    line = lid if upper else lo
    if closed and not upper:
        return None
    out, rad = [], []
    for _ in range(150 if upper else 70):
        x = rng.uniform(xs[0], xs[-1]) * (0.84 if closed else 0.97)
        t = (x - xs[0]) / (xs[-1] - xs[0])
        t = t if outward > 0 else 1 - t                     # 0 iç köşe, 1 dış köşe
        z = np.interp(x, xs, line)
        y = front_y(c[0] + x, c[2] + z + (0.0004 if upper else -0.0004))
        if y is None:
            continue
        fan = (t - 0.40) * 1.5 + rng.normal(0, 0.10)
        length = (0.0088 if upper else 0.0042) * (0.55 + 0.6 * t) * rng.uniform(0.75, 1.1)
        p = np.array([c[0] + x, y - 0.0001, c[2] + z])
        down = closed or not upper
        pitch = -0.55 if down else -0.15
        pts = []
        for i in range(7):
            pts.append(p.copy())
            dirv = np.array([outward * np.sin(fan) * 0.8, -np.cos(pitch) * 0.75, np.sin(pitch)])
            p = p + dirv / np.linalg.norm(dirv) * length / 6
            pitch += 0.10 if closed else (0.27 if upper else -0.03)
        out.append(pts)
        rad.append(np.linspace(1, 0.12, 7) * (0.00011 if upper else 0.00006))
    return np.array(out), np.array(rad)


for e, m, lid in zip(eyes, open_margins, lid_line):
    for upper in (True, False):
        r = lashes(e, m, upper, lid)
        if r:
            curves("Kirpik", *r, dark)

lap("nesne, kaş, kirpik")
# ---------------------------------------------------------------- saç
if not A.no_hair:
    # üçgen normalleri yerine merkezden dışa yön yeterli ve daha düzgün
    center = np.array([0, 0.015, 0.055])
    lim = hairline(np.abs(V_open[:, 0]))
    ear = (np.abs(V_open[:, 0]) > 0.066) & (V_open[:, 2] < 0.050) & (V_open[:, 1] < 0.03)
    ok = (V_open[:, 2] > lim) & ~ear & (V_open[:, 2] > 0.0)
    ok |= (V_open[:, 1] > 0.035) & (V_open[:, 2] > -0.045) & ~ear
    roots = V_open[ok]
    K, LOCKS, PER = 22, 1700, max(4, int(70 * A.hair_density))

    def surface(points):
        """Kafa yüzeyindeki en yakın nokta ve oradan dışa bakan yumuşak yön."""
        hit = np.array([tree_open.find_nearest(Vector(v))[0] for v in points])
        mid = np.array([0, np.mean(roots[:, 1]), 0.055])
        out = (hit - mid) / np.array([1.0, 1.45, 1.15])
        return hit, out / np.linalg.norm(out, axis=1)[:, None]

    near = roots[:, 2] - hairline(np.abs(roots[:, 0]))
    weight = 1 + 2.5 * ((roots[:, 1] < 0.0) & (near < 0.02))       # saç çizgisi daha sık
    root = roots[rng.choice(len(roots), LOCKS, replace=False, p=weight / weight.sum())]
    side = np.sign(root[:, 0] + rng.normal(0, 0.010, LOCKS))
    topness = smooth(0.055, 0.105, root[:, 2])
    length = (0.036 + 0.054 * topness) * rng.uniform(0.75, 1.25, LOCKS)
    lift = (0.003 + 0.015 * topness) * rng.uniform(0.6, 1.3, LOCKS)
    turns, phase = rng.uniform(0.45, 0.95, LOCKS), rng.uniform(0, 6.28, LOCKS)
    amp = rng.uniform(0.0025, 0.0060, LOCKS)
    jitter = rng.normal(0, 0.15, (LOCKS, 3))
    # tel, kafatasının eğrisini izleyerek ilerler: önden geriye ve yanlara, şakakta aşağı-geri
    want = np.stack([side * (0.60 + 0.25 * topness), 0.50 + 0.40 * topness, 0.55 * topness - 0.50 * (1 - topness)], 1)
    want += jitter
    p = root.copy()
    line, norms, binorms = [], [], []
    for i in range(K):
        t = i / (K - 1)
        base, n = surface(p)
        if i:                              # yüksekliği hedef kabarıklığa çek
            goal = base + n * (0.001 + lift * np.sin(np.pi * min((t + 1 / K) * 0.72, 1)))[:, None]
            p = p + (goal - p) * min(1.0, 0.35 + t * 2)
        f = want - n * (want * n).sum(1)[:, None]
        f /= np.linalg.norm(f, axis=1)[:, None]
        bi = np.cross(n, f)
        line.append(p.copy()); norms.append(n); binorms.append(bi)
        swing = 0.80 * np.sin(2 * np.pi * turns * t + phase)
        p = p + (f * np.cos(swing)[:, None] + bi * np.sin(swing)[:, None]) * (length / (K - 1))[:, None]
    guide, n, bi = (np.stack(a_, 1) for a_ in (line, norms, binorms))
    t = np.linspace(0, 1, K)[None, :, None]
    wave = 2 * np.pi * turns[:, None, None] * 1.3 * t + phase[:, None, None]
    curl = amp[:, None, None] * smooth(0.1, 0.8, t)
    guide = guide + bi * curl * np.sin(wave) + n * curl * (0.7 + 0.7 * np.cos(wave))

    # her lülede, uca doğru toplanan teller
    r0 = 0.0060 * np.sqrt(rng.random((LOCKS, PER, 1, 1)))
    a0 = rng.uniform(0, 6.28, (LOCKS, PER, 1, 1))
    taper = 1 - 0.90 * t[None] ** 0.7
    along = np.cross(bi, n)
    off = (along[:, None] * np.cos(a0) + bi[:, None] * np.sin(a0)) * r0 * taper
    s = guide[:, None] + off + n[:, None] * rng.uniform(0, 0.0014, (LOCKS, PER, 1, 1)) * smooth(0, 0.3, t[None])
    fr = rng.uniform(0, 6.28, (LOCKS, PER, 1, 1))
    s = s + bi[:, None] * 0.0004 * np.sin(5 * t[None] + fr) * t[None]
    cut = rng.uniform(0.80, 1.0, (LOCKS, PER, 1, 1))
    s = s[:, :, :1] + (s - s[:, :, :1]) * cut
    s = s.reshape(-1, K, 3)

    # yüzün önüne düşen telleri ele
    face = (s[..., 1] < 0.0) & (s[..., 2] < hairline(np.abs(s[..., 0])) - 0.012) & (np.abs(s[..., 0]) < 0.064)
    over_ear = (np.abs(s[..., 0]) > 0.072) & (s[..., 2] < rng.uniform(0.006, 0.040, (len(s), 1)))
    s = s[~(face | over_ear).any(1)]
    radii = np.linspace(1, 0.25, K)[None] * rng.uniform(0.00005, 0.00008, (len(s), 1)) / np.sqrt(A.hair_density)
    curves("Sac", s, radii, hair_material("Sac", "3c2115", 0.26, 0.45))
    print("SAÇ tel", len(s))

    # bebek saçları: saç çizgisini yumuşatır
    bx = rng.uniform(-0.066, 0.066, 1500)
    bz = hairline(np.abs(bx)) + rng.normal(0.002, 0.0035, 1500)
    fine = []
    for x, z in zip(bx, bz):
        pts, ang = [], np.pi / 2 - np.sign(x) * (abs(x) / 0.066) * 0.9 + rng.normal(0, 0.25)
        L = rng.uniform(0.008, 0.017)
        for i in range(6):
            y = front_y(x, z, tree_open)
            if y is None:
                break
            pts.append((x, y - 0.0003 - 0.0022 * i / 5, z))
            x += np.cos(ang) * L / 5
            z += np.sin(ang) * L / 5
        if len(pts) == 6:
            fine.append(pts)
    fine = np.array(fine)
    curves("BebekSac", fine, np.linspace(1, 0.2, 6)[None] * np.full((len(fine), 1), 0.00004),
           hair_material("BebekSac", "4a2a1b", 0.35, 0.3))

    # iki gümüş saç tokası
    metal, _, mb = material("Metal")
    mb.inputs["Base Color"].default_value = (0.78, 0.78, 0.80, 1)
    mb.inputs["Metallic"].default_value = 1.0
    mb.inputs["Roughness"].default_value = 0.22
    for sx in (-1, 1):
        cx, cz = sx * 0.050, 0.119
        cy = s[np.hypot(s[..., 0] - cx, s[..., 2] - cz) < 0.006][:, 1].min() - 0.001
        frame = bpy.data.objects.new("Toka", None)
        scene.collection.objects.link(frame)
        frame.location, frame.rotation_euler = (cx, cy, cz), (-0.35, sx * 0.45, sx * 0.25)
        parts = [((0, 0, 0.0035), (0.0105, 0.0035, 0.0028)), ((0, 0, -0.0022), (0.0105, 0.0030, 0.0022)),
                 ((0, -0.0004, 0.0008), (0.0030, 0.0046, 0.0095))]
        parts += [((x, 0.0002, -0.0062), (0.0014, 0.0022, 0.0070)) for x in (-0.0042, 0, 0.0042)]
        for loc, dim in parts:
            bpy.ops.mesh.primitive_cube_add(size=1)
            b_ = bpy.context.object
            b_.name, b_.parent, b_.location, b_.scale = "TokaParca", frame, loc, dim
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            bv = b_.modifiers.new("Pah", "BEVEL")
            bv.width, bv.segments = 0.0006, 3
            b_.data.materials.append(metal)
            b_.data.polygons.foreach_set("use_smooth", [True] * len(b_.data.polygons))

lap("saç")
# ---------------------------------------------------------------- ışık, kamera, render
def area(name, loc, target, size, energy, color=(1, 1, 1)):
    l = bpy.data.lights.new(name, "AREA")
    l.energy, l.size, l.color = energy, size, color
    o = bpy.data.objects.new(name, l)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(o)
    return o


area("Ana", (0.10, -1.3, 0.75), (0, 0, 0.02), 0.55, 15, (1, 0.965, 0.93))
area("Dolgu", (0, -1.6, -0.35), (0, 0, 0), 1.4, 6, (1, 0.96, 0.94)).visible_glossy = False
area("KenarSol", (-0.9, 0.35, 0.5), (0, 0, 0.05), 0.5, 5)
area("KenarSag", (0.9, 0.35, 0.5), (0, 0, 0.05), 0.5, 5)
world = bpy.data.worlds.new("Dunya")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.9, 0.88, 0.86, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.28

cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = FRAME
cam.location = (0, -2, 0)
cam.rotation_euler = (np.pi / 2, 0, 0)
scene.collection.objects.link(cam)
scene.camera = cam

r = scene.render
r.engine = "CYCLES"
r.resolution_x = r.resolution_y = A.res
r.film_transparent = True
if A.crop:
    r.use_border = r.use_crop_to_border = True
    r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = [v / FRAME + 0.5 for v in A.crop]
r.image_settings.file_format = "PNG"
r.image_settings.color_mode = "RGBA"
r.filepath = A.out
if A.threads:
    r.threads_mode, r.threads = "FIXED", A.threads
scene.cycles.samples = A.samples
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
if A.maps:
    # 0.35 m'lik kadrajda önden ışın atarak derinlik ve normal
    N = 768
    g = (np.arange(N) + 0.5) / N * FRAME - FRAME / 2
    depth, nrm = np.full((N, N), np.nan), np.zeros((N, N, 3))
    for j, z_ in enumerate(g):
        for i, x_ in enumerate(g):
            loc, no, *_ = tree.ray_cast(Vector((x_, -0.5, z_)), Vector((0, 1, 0)))
            if loc:
                depth[j, i] = -loc.y
                nrm[j, i] = (no.x, no.z, -no.y) if no.y < 0 else (-no.x, -no.z, no.y)
    hit = ~np.isnan(depth)
    print("DERİNLİK aralığı", np.nanmin(depth), np.nanmax(depth))
    dn = np.where(hit, (depth + 0.05) / 0.25, 0)
    nrm[~hit] = (0, 0, 1)

    def save_map(name, rgb_):
        im = image(name, rgb_, False)
        path = os.path.join(A.maps, name + ".png")
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGB"
        scene.render.image_settings.color_depth = "16" if "derinlik" in name else "8"
        im.save_render(path, scene=scene)
        scene.render.image_settings.color_depth = "8"
        scene.render.image_settings.color_mode = "RGBA"

    vt = scene.view_settings.view_transform
    scene.view_settings.view_transform = "Raw"
    save_map("yuz_normal", nrm * 0.5 + 0.5)
    save_map("yuz_derinlik", np.dstack([dn, hit.astype(float), dn]))
    scene.view_settings.view_transform = vt

    # hafif kabartma ağı (1 birim = 10 cm, oyun ölçeği)
    M = 97
    k = np.linspace(-FRAME / 2, FRAME / 2, M)
    pick = np.clip(((k + FRAME / 2) / FRAME * N).astype(int), 0, N - 1)
    dz_ = np.nan_to_num(depth[np.ix_(pick, pick)], nan=-0.05)
    vv = [(x_ * 10, -max(dz_[j, i], -0.05) * 10, z_ * 10) for j, z_ in enumerate(k) for i, x_ in enumerate(k)]
    ff = [(j * M + i, j * M + i + 1, (j + 1) * M + i + 1, (j + 1) * M + i) for j in range(M - 1) for i in range(M - 1)]
    rm = bpy.data.meshes.new("Yuz")
    rm.from_pydata(vv, [], ff)
    rm.polygons.foreach_set("use_smooth", np.ones(len(ff), bool))
    uv = rm.uv_layers.new(name="UV")
    li = np.array(ff).ravel()
    uv.data.foreach_set("uv", np.stack([(li % M) / (M - 1), (li // M) / (M - 1)], 1).ravel())
    relief = bpy.data.objects.new("Yuz", rm)
    scene.collection.objects.link(relief)
    for o in bpy.context.selected_objects:
        o.select_set(False)
    relief.select_set(True)
    bpy.context.view_layer.objects.active = relief
    bpy.ops.export_scene.gltf(filepath=os.path.join(A.maps, "yuz.glb"), use_selection=True, export_materials="NONE")
    bpy.data.objects.remove(relief)
    lap("haritalar")
if A.save:
    scrub_paths()
    r.filepath = "//portre.png"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=A.save, compress=True)
    r.filepath = A.out
if not A.no_render:
    bpy.ops.render.render(write_still=True)
lap("render")
print("TAMAM", A.out)
