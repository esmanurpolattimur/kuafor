"""Bakım aletlerini modeller; GLB ve panel simgelerini üretir.

Kullanım: blender -b --factory-startup -P build_tools.py -- <game/assets klasörü> [kaydedilecek .blend] [yalnızca çizilecek aletler...]
Birim 10 cm. Aletler dik durur: iş gören uç orijinde, sap -Z yönünde, ön yüz -Y'de.
"""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def scrub_paths():
    """Dosya tarayıcısında kalan kişisel klasör yolunu (tampon artığı dahil) siler."""
    for screen in bpy.data.screens:
        for area_ in screen.areas:
            for space in area_.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"//" + b"x" * 400
                    space.params.directory = b"//"


def mat(name, color, metal=0.0, rough=0.4, alpha=1.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    b.inputs["Coat Weight"].default_value = coat
    if alpha < 1:
        m.surface_render_method = "BLENDED"
    return m


WHITE = mat("Porselen", (0.86, 0.85, 0.83), rough=0.28, coat=0.4)
STEEL = mat("Celik", (0.72, 0.72, 0.74), metal=1.0, rough=0.24)
GLASS = mat("Cam", (0.80, 0.86, 0.88), rough=0.08, alpha=0.42, coat=1.0)
PAPER = mat("Kagit", (0.90, 0.885, 0.86), rough=0.75)
GOO = mat("Komur", (0.012, 0.010, 0.011), rough=0.07, coat=1.0)
SERUM = mat("Serum", (0.93, 0.74, 0.40), rough=0.05, alpha=0.42, coat=1.0)
THIN = mat("InceCam", (0.86, 0.92, 0.94), rough=0.05, alpha=0.20, coat=1.0)
SILICONE = mat("Silikon", (0.90, 0.60, 0.60), rough=0.30, alpha=0.80, coat=0.5)
GEL = mat("Jel", (0.80, 0.80, 0.80), rough=0.06, coat=1.0)
RUBBER = mat("Lastik", (0.80, 0.78, 0.76), rough=0.55)
RIM = mat("KapKenari", (0.80, 0.86, 0.90), rough=0.12, coat=1.0)


def add(name, bm, material, parent, smooth=True):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    o = bpy.data.objects.new(name, me)
    o.parent = parent
    scene.collection.objects.link(o)
    return o


def lathe(name, profile, material, parent, squash=(1, 1), seg=28, offset=(0, 0, 0)):
    """profile: (yarıçap, z) listesi; squash: x ve y yönünde ezme."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ring.append(bm.verts.new((offset[0] + r * squash[0] * math.cos(a), offset[1] + r * squash[1] * math.sin(a), offset[2] + z)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return add(name, bm, material, parent)


def tool(name):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    return e


def handle(parent, top, length, r=0.030):
    lathe("Bilezik", [(r * 0.62, top), (r * 0.80, top - 0.01), (r * 0.80, top - 0.045), (r * 0.92, top - 0.055),
                      (r * 0.92, top - 0.10), (r * 0.85, top - 0.11)], STEEL, parent)
    p = [(r * 0.80, top - 0.105), (r * 1.05, top - 0.16)]
    p += [(r * (1.05 - 0.40 * t), top - 0.16 - (length - 0.2) * t) for t in (0.25, 0.5, 0.75, 1.0)]
    p += [(r * 0.40, top - length + 0.02), (r * 0.08, top - length)]
    lathe("Sap", p, WHITE, parent)


# ---------------------------------------------------------------- spatula
spatula = tool("spatula")
bm = bmesh.new()
RINGS, SEG = 7, 40
grid = []
for face in (-1, 1):
    layer = [bm.verts.new((0, face * 0.012 + 0.010, 0.01))]
    rows = []
    for k in range(1, RINGS + 1):
        t = k / RINGS
        row = []
        for i in range(SEG):
            a = 2 * math.pi * i / SEG
            x, z = 0.098 * math.cos(a) * t, 0.128 * math.sin(a) * t
            if z < 0:
                x *= 1 - 0.45 * (z / 0.128) ** 2
            y = face * 0.012 * math.sqrt(max(1 - t ** 4, 0)) + 0.010 - 0.022 * t ** 2
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for i in range(SEG):
        bm.faces.new((layer[0], rows[0][i], rows[0][(i + 1) % SEG]))
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[i], b[i], b[(i + 1) % SEG], a[(i + 1) % SEG]))
    grid.append(rows)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
add("Uc", bm, GLASS, spatula)
lathe("Boyun", [(0.034, -0.118), (0.022, -0.16), (0.019, -0.22), (0.019, -0.26)], GLASS, spatula, (1, 0.7))
handle(spatula, -0.24, 1.25)

# ---------------------------------------------------------------- jöle spatulası: geniş, esnek silikon uç
jelly = tool("jole")
bm = bmesh.new()
rings = []
#            z      yarı en  yarı kalınlık
for z, hw, d in [(0.125, 0.070, 0.002), (0.118, 0.088, 0.004), (0.085, 0.100, 0.006), (0.0, 0.098, 0.009),
                 (-0.075, 0.086, 0.011), (-0.120, 0.052, 0.014), (-0.150, 0.030, 0.017), (-0.235, 0.026, 0.018)]:
    ring_ = []
    for i in range(40):
        a = 2 * math.pi * i / 40
        c, s_ = math.cos(a), math.sin(a)
        ring_.append(bm.verts.new((hw * math.copysign(abs(c) ** 0.55, c), d * math.copysign(abs(s_) ** 0.8, s_), z)))
    rings.append(ring_)
for a, b in zip(rings, rings[1:]):
    for i in range(40):
        bm.faces.new((a[i], a[(i + 1) % 40], b[(i + 1) % 40], b[i]))
bm.faces.new(rings[0])
bm.faces.new(rings[-1])
add("Uc", bm, SILICONE, jelly)
handle(jelly, -0.215, 1.25, 0.034)

# ---------------------------------------------------------------- kil fırçası: yassı, yumuşak kıllar
clay = tool("kil")
rng = np.random.default_rng(11)
bm = bmesh.new()
tone = bm.loops.layers.uv.new("UVMap")
for _ in range(620):
    x0, y0 = rng.uniform(-1, 1), rng.uniform(-1, 1)
    x0, y0 = x0 * 0.050, y0 * 0.017 * math.sqrt(1 - 0.8 * x0 * x0)
    spread, length = rng.uniform(1.55, 1.75), 0.105 - 7.0 * x0 * x0 + rng.uniform(-0.010, 0.006)
    shade, prev = rng.uniform(0, 1), None
    for k, t in enumerate((0.0, 0.35, 0.7, 1.0)):
        w_ = 0.0026 * (1 - 0.75 * t ** 3)
        cx = x0 * (1 + (spread - 1) * math.sin(t * math.pi / 2))
        cy, cz = y0 * (1 - 0.55 * t * t), -0.115 + (length + 0.115) * t
        ring_ = [bm.verts.new((cx + w_ * math.cos(a), cy + w_ * math.sin(a), cz)) for a in (0.5, 2.6, 4.7)]
        if prev:
            for i in range(3):
                f = bm.faces.new((prev[i], prev[(i + 1) % 3], ring_[(i + 1) % 3], ring_[i]))
                for loop, tt in zip(f.loops, (k - 1, k - 1, k, k)):
                    loop[tone].uv = (shade, tt / 3)
        prev = ring_
    bm.faces.new(prev)


def painted(name, rgb, rough):
    """numpy görüntüsünü malzemeye bağlar; görüntü GLB içine gömülür."""
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h)
    img.pixels.foreach_set(np.dstack([rgb, np.ones((h, w))]).astype(np.float32).ravel())
    img.pack()
    m = mat(name, (1, 1, 1), rough=rough)
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    m.node_tree.links.new(tex.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return m


hair = np.linspace(0, 1, 64)[:, None, None] ** 1.5        # dipten uca açılır
hair = np.array([0.36, 0.22, 0.14]) * (1 - hair) + np.array([0.86, 0.74, 0.60]) * hair
hair = hair * (0.78 + 0.30 * rng.uniform(0, 1, 64))[None, :, None]
add("Killar", bm, painted("Kil_Tuyu", np.clip(hair, 0, 1), 0.6), clay)
lathe("Yuksuk", [(0.050, -0.100), (0.052, -0.104), (0.050, -0.15), (0.034, -0.225), (0.030, -0.24)], STEEL, clay, (1.08, 0.50))
handle(clay, -0.215, 1.25, 0.034)

# ---------------------------------------------------------------- sünger
sponge = tool("sunger")
w = 512
yy, xx = np.meshgrid(np.arange(w) / w, np.arange(w) / w, indexing="ij")
holes = np.zeros((w, w))
for _ in range(900):
    cx, cy, rad = rng.uniform(0, 1), rng.uniform(0, 1), 0.003 + 0.013 * rng.uniform(0, 1) ** 3
    x0, x1, y0, y1 = [int(np.clip(v * w, 0, w)) for v in (cx - 2 * rad, cx + 2 * rad, cy - 2 * rad, cy + 2 * rad)]
    d = np.hypot((xx[y0:y1, x0:x1] - cx) * rng.uniform(0.7, 1.2), yy[y0:y1, x0:x1] - cy) / rad
    holes[y0:y1, x0:x1] = np.maximum(holes[y0:y1, x0:x1], np.clip(1.6 - 1.6 * d, 0, 1))
foam = np.array([0.93, 0.78, 0.56]) * (0.95 + 0.05 * rng.uniform(-1, 1, (w, w)))[..., None]
foam = foam * (1 - 0.62 * holes[..., None]) + np.array([0.45, 0.28, 0.14]) * 0.30 * holes[..., None]
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
uv = bm.loops.layers.uv.new("UVMap")
for v in bm.verts:
    d = v.co.copy()
    # Hafif damla biçimli, yastık gibi yuvarlak
    px, pz = math.copysign(abs(d.x) ** 0.85, d.x), math.copysign(abs(d.z) ** 0.85, d.z)
    u_, v_ = int(np.clip((px * 0.46 + 0.5) * w, 0, w - 1)), int(np.clip((pz * 0.46 + 0.5) * w, 0, w - 1))
    dip = 1 - 0.05 * holes[v_, u_]
    v.co = (px * 0.150 * (1 - 0.10 * pz) * dip, d.y * 0.062 * dip, pz * 0.165 * dip)
for f in bm.faces:
    for loop in f.loops:
        c = loop.vert.co
        loop[uv].uv = (c.x / 0.165 * 0.46 + 0.5, c.z / 0.175 * 0.46 + 0.5)
add("Kopuk", bm, painted("Sunger", np.clip(foam, 0, 1), 0.9), sponge)

# ---------------------------------------------------------------- yelpaze
fan = tool("yelpaze")
R, PLEATS = 0.33, 96
bm = bmesh.new()
for face in (-1, 1):
    c = bm.verts.new((0, face * 0.004, 0))
    rows = []
    for t in (0.12, 0.5, 0.985):
        rows.append([bm.verts.new((R * t * math.cos(2 * math.pi * i / (PLEATS * 2)),
                                   face * 0.004 + (0.0055 if i % 2 else -0.0055) * min(t * 1.6, 1),
                                   R * t * math.sin(2 * math.pi * i / (PLEATS * 2)))) for i in range(PLEATS * 2)])
    for i in range(PLEATS * 2):
        j = (i + 1) % (PLEATS * 2)
        bm.faces.new((c, rows[0][i], rows[0][j]))
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[i], b[i], b[j], a[j]))
add("Yaprak", bm, PAPER, fan, smooth=False)
bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=0.0075, major_segments=96, minor_segments=10,
                                 rotation=(math.pi / 2, 0, 0))
ring = bpy.context.object
ring.name, ring.parent = "Cember", fan
ring.data.materials.append(STEEL)
ring.data.polygons.foreach_set("use_smooth", [True] * len(ring.data.polygons))
lathe("Cubuk", [(0.003, 0.02), (0.009, 0.0), (0.009, -0.42), (0.011, -0.46)], STEEL, fan, offset=(0, -0.016, 0))
handle(fan, -0.42, 0.72, 0.026)

# ---------------------------------------------------------------- cımbız
tweezers = tool("cimbiz")
for side in (-1, 1):
    bm = bmesh.new()
    prev = None
    #            z      uzaklık  en     kalınlık
    for z, off, w, d in [(0.0, 0.002, 0.004, 0.004), (-0.10, 0.007, 0.008, 0.005), (-0.30, 0.020, 0.014, 0.006),
                         (-0.62, 0.034, 0.021, 0.007), (-0.95, 0.030, 0.022, 0.007), (-1.20, 0.012, 0.019, 0.007),
                         (-1.32, 0.006, 0.014, 0.006)]:
        x = side * off
        ring_ = [bm.verts.new(v) for v in ((x - d, -w, z), (x + d, -w, z), (x + d, w, z), (x - d, w, z))]
        if prev:
            for i in range(4):
                bm.faces.new((prev[i], prev[(i + 1) % 4], ring_[(i + 1) % 4], ring_[i]))
        else:
            bm.faces.new(ring_)
        prev = ring_
    bm.faces.new(prev)
    o = add("Kol", bm, STEEL, tweezers)
    bv = o.modifiers.new("Pah", "BEVEL")
    bv.width, bv.segments = 0.0022, 2
    # Önden bakınca iki kol da görünsün
    o.rotation_euler = (0, 0, 0.35)

# ---------------------------------------------------------------- damlalık
dropper = tool("damlalik")
lathe("Sivi", [(0.0035, -0.012), (0.0060, -0.10), (0.0085, -0.20), (0.024, -0.31), (0.024, -0.52)], SERUM, dropper)
lathe("Cam", [(0.0065, 0.0), (0.0095, -0.010), (0.0110, -0.10), (0.0140, -0.20), (0.031, -0.30), (0.033, -0.34),
              (0.033, -0.74)], THIN, dropper)
lathe("Bilezik", [(0.036, -0.72), (0.043, -0.73), (0.043, -0.80), (0.039, -0.81), (0.039, -0.83), (0.046, -0.84),
                  (0.046, -0.88), (0.040, -0.89)], STEEL, dropper)
lathe("Balon", [(0.036, -0.88), (0.047, -0.92), (0.056, -1.00), (0.057, -1.10), (0.050, -1.19), (0.034, -1.25),
                (0.014, -1.28), (0.002, -1.285)], RUBBER, dropper)

# ---------------------------------------------------------------- yüz rulosu
def jade():
    """Açık yeşil, damarlı taş. Doku çevrede dikişsizdir; GLB içine gömülür."""
    w, h = 512, 256
    u, v = np.meshgrid(np.arange(w) / w * 2 * np.pi, np.arange(h) / h * 2 * np.pi)
    rng = np.random.default_rng(7)

    def cloud(n, low, high):
        out = np.zeros_like(u)
        for _ in range(n):
            fu, fv = rng.integers(-high, high + 1), rng.uniform(low, high)
            out += np.sin(fu * u + fv * v + rng.uniform(0, 6.283)) / (1 + abs(fu) + fv)
        return out / np.abs(out).max()

    warp = cloud(24, 0.5, 5)
    vein = np.exp(-(np.sin(2 * u + 3 * v + 4.5 * warp) / 0.16) ** 2) * (0.5 + 0.5 * cloud(20, 0.5, 4))
    tone = 0.5 + 0.5 * cloud(40, 0.5, 9)
    rgb = np.array([0.56, 0.72, 0.60]) + tone[..., None] * np.array([0.17, 0.12, 0.14])
    rgb = rgb * (1 - 0.30 * vein[..., None]) + np.array([0.20, 0.36, 0.27]) * 0.30 * vein[..., None]
    img = bpy.data.images.new("yesim", w, h)
    img.pixels.foreach_set(np.dstack([rgb, np.ones((h, w))]).astype(np.float32).ravel())
    img.pack()
    m = mat("Yesim", (1, 1, 1), rough=0.20)
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    m.node_tree.links.new(tex.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return m


roller = tool("rulo")
STONE_R, STONE_L, SEG = 0.085, 0.130, 48
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
rows = []
FILLET = 0.026
body = STONE_L - FILLET
curve = [(body * k / 8, 0.0) for k in range(9)]
curve += [(body + FILLET * math.sin(a), FILLET * (1 - math.cos(a))) for a in (math.pi / 2 * k / 8 for k in range(1, 9))]
curve = [(-x, cut) for x, cut in curve[:0:-1]] + curve
for x, cut in curve:
    t = x / STONE_L
    radius = STONE_R * (1 - 0.09 * t * t) - cut
    rows.append([bm.verts.new((t * STONE_L, radius * math.sin(2 * math.pi * i / SEG), radius * math.cos(2 * math.pi * i / SEG)))
                 for i in range(SEG)])
for k, (a, b) in enumerate(zip(rows, rows[1:])):
    for i in range(SEG):
        j = (i + 1) % SEG
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        for loop, (x, y) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
            loop[uv].uv = (x / SEG, 0.5 + curve[y][0] / STONE_L / 2)
# Uç kapakları ayrı köşelerle: yan yüzeyin yumuşak gölgesi bozulmasın
for row in (rows[0], rows[-1]):
    bm.faces.new([bm.verts.new(v.co) for v in row])
add("Tas", bm, jade(), roller)
cu = bpy.data.curves.new("Catal", "CURVE")
cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = "3D", 0.0085, 4, 10
sp = cu.splines.new("NURBS")
half = [(0.118, 0), (0.150, 0), (0.166, -0.004), (0.166, -0.04), (0.160, -0.12), (0.110, -0.180), (0.035, -0.200)]
path = [(-x, z) for x, z in half] + [(0, -0.203)] + half[::-1]
sp.points.add(len(path) - 1)
for pt, (x, z) in zip(sp.points, path):
    pt.co = (x, 0, z, 1)
sp.order_u, sp.use_endpoint_u = 3, True
o = bpy.data.objects.new("Catal", cu)
scene.collection.objects.link(o)
for other in scene.objects:
    other.select_set(other is o)
bpy.context.view_layer.objects.active = o
bpy.ops.object.convert(target="MESH")
o = bpy.context.object
o.parent = roller
o.data.materials.append(STEEL)
o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
handle(roller, -0.190, 1.05, 0.036)

# ---------------------------------------------------------------- kaş/kirpik fırçası: burgulu telde sarmal kıllar
comb = tool("tarak")
rng = np.random.default_rng(23)
bm = bmesh.new()
TURNS, PER = 15, 30
for i in range(TURNS * PER):
    t = i / (TURNS * PER)
    z, a = 0.115 - 0.225 * t, 2 * math.pi * TURNS * t
    reach = 0.041 * min(1.0, 0.45 + 5 * t, 0.70 + 3.5 * (1 - t)) * rng.uniform(0.92, 1.04)
    for turn in (0.0, math.pi):
        c, s_ = math.cos(a + turn), math.sin(a + turn)
        w_ = 0.0013
        root_ = [bm.verts.new((0.004 * c + w_ * u * s_, 0.004 * s_ - w_ * u * c, z + w_ * v)) for u, v in ((-1, -1), (1, -1), (0, 1.4))]
        tip = bm.verts.new((reach * c, reach * s_, z + rng.uniform(-0.002, 0.002)))
        for k in range(3):
            bm.faces.new((root_[k], root_[(k + 1) % 3], tip))
add("Killar", bm, mat("FircaKili", (0.10, 0.085, 0.08), rough=0.5), comb, smooth=False)
lathe("Tel", [(0.002, 0.120), (0.005, 0.114), (0.005, -0.20)], STEEL, comb, seg=12)
handle(comb, -0.150, 1.05, 0.024)

# ---------------------------------------------------------------- kirpik cımbızı: ince, ucu kıvrık
picker = tool("kirpik")
for side in (-1, 1):
    bm = bmesh.new()
    prev = None
    #               z     eksen   uzaklık  en     kalınlık
    for z, mid, off, w, d in [(0.0, 0.0, 0.0015, 0.0025, 0.0025), (-0.035, -0.020, 0.003, 0.004, 0.003),
                              (-0.085, -0.036, 0.005, 0.006, 0.004), (-0.16, -0.043, 0.010, 0.009, 0.005),
                              (-0.40, -0.040, 0.022, 0.015, 0.006), (-0.75, -0.030, 0.030, 0.019, 0.007),
                              (-1.05, -0.022, 0.018, 0.018, 0.007), (-1.24, -0.020, 0.006, 0.013, 0.006)]:
        x = mid + side * off
        ring_ = [bm.verts.new(v) for v in ((x - d, -w, z), (x + d, -w, z), (x + d, w, z), (x - d, w, z))]
        if prev:
            for i in range(4):
                bm.faces.new((prev[i], prev[(i + 1) % 4], ring_[(i + 1) % 4], ring_[i]))
        else:
            bm.faces.new(ring_)
        prev = ring_
    bm.faces.new(prev)
    o = add("Kol", bm, mat("RoseCelik", (0.80, 0.58, 0.50), metal=1.0, rough=0.26), picker)
    bv = o.modifiers.new("Pah", "BEVEL")
    bv.width, bv.segments = 0.0014, 2

# ---------------------------------------------------------------- göz pedi: hilal biçimli jel
pad = tool("ped")
bm = bmesh.new()
rows = []
for k in range(0, 13):
    edge = k / 12                                         # 0 orta, 1 kenar
    row = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        x, v = math.cos(a) * edge, math.sin(a) * edge
        top, low = 0.030 + 0.030 * x * x, -0.085 * math.sqrt(max(1 - 0.9 * x * x, 0))
        z = (top * v if v > 0 else -low * v) + 0.010
        row.append(bm.verts.new((0.195 * x, -0.012 * math.sqrt(max(1 - edge ** 6, 0)), z)))
    rows.append(row)
for a, b in zip(rows, rows[1:]):
    for i in range(72):
        bm.faces.new((a[i], b[i], b[(i + 1) % 72], a[(i + 1) % 72]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
add("Jel", bm, mat("PedJeli", (0.86, 0.80, 0.79), rough=0.42, coat=0.4), pad)

# ---------------------------------------------------------------- tutkal: yeşim taş üstünde siyah damla (üstten)
glue = tool("tutkal")
lathe("Tas", [(0.02, -0.02), (0.24, -0.02), (0.275, 0.0), (0.262, 0.030), (0.235, 0.038), (0.02, 0.038)], jade(), glue, seg=72)
glue.children[0].rotation_euler = (math.pi / 2, 0, 0)
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
for v in bm.verts:
    v.co = (v.co.x * 0.105 * (1 + 0.05 * math.sin(3 * math.atan2(v.co.z, v.co.x))), -0.035 + v.co.y * 0.045, v.co.z * 0.098)
add("Damla", bm, GOO, glue)

# ---------------------------------------------------------------- maske kabı (üstten)
pot = tool("kap")
bpy.ops.mesh.primitive_torus_add(major_radius=0.27, minor_radius=0.030, major_segments=64, minor_segments=16,
                                 rotation=(math.pi / 2, 0, 0))
o = bpy.context.object
o.name, o.parent = "Kenar", pot
o.data.materials.append(RIM)
o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
bm = bmesh.new()
rows, SEG = [], 72
for k in range(0, 25):
    t = k / 24
    row = []
    for i in range(SEG):
        a = 2 * math.pi * i / SEG
        swirl = 0.020 * math.sin(a - 5.0 * t) * math.sin(math.pi * t) + 0.012 * math.cos(math.pi * t)
        row.append(bm.verts.new((0.262 * t * math.cos(a), 0.010 - swirl, 0.262 * t * math.sin(a))))
    rows.append(row)
for a, b in zip(rows, rows[1:]):
    for i in range(SEG):
        bm.faces.new((a[i], b[i], b[(i + 1) % SEG], a[(i + 1) % SEG]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
goo = add("Maske", bm, GOO, pot)
# Jölenin renksiz yüzeyi: oyunda seçilen renkle çarpılıp kabın üstüne konur
gel_pot = tool("kap_jole")
gel = bpy.data.objects.new("Jole", goo.data.copy())
gel.data.materials[0] = GEL
gel.parent = gel_pot
scene.collection.objects.link(gel)

# ---------------------------------------------------------------- tepsi (üstten)
def brushed():
    """Yatay fırçalanmış çelik: uzun ince çizgiler hem rengi hem yüzeyi bozar."""
    m = mat("FircaliCelik", (0.45, 0.46, 0.455), metal=1.0, rough=0.34)
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    co, mp, no = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeMapping"), n.new("ShaderNodeTexNoise")
    mp.inputs["Scale"].default_value = (2.2, 1, 170)
    no.inputs["Scale"].default_value, no.inputs["Detail"].default_value = 1.0, 6
    ra, bu = n.new("ShaderNodeMapRange"), n.new("ShaderNodeBump")
    ra.inputs["To Min"].default_value, ra.inputs["To Max"].default_value = 0.24, 0.50
    bu.inputs["Strength"].default_value, bu.inputs["Distance"].default_value = 0.22, 0.002
    l.new(co.outputs["Object"], mp.inputs["Vector"])
    l.new(mp.outputs["Vector"], no.inputs["Vector"])
    l.new(no.outputs["Fac"], ra.inputs["Value"])
    l.new(ra.outputs["Result"], b.inputs["Roughness"])
    l.new(no.outputs["Fac"], bu.inputs["Height"])
    l.new(bu.outputs["Normal"], b.inputs["Normal"])
    return m


TRAY_W, TRAY_H = 1.50, 1.00
tray = tool("tepsi")
bm = bmesh.new()
rings = []
#                 içeri    yükseklik (kameraya doğru)
for inset, h in [(0.0, 0.0), (0.0, 0.030), (0.004, 0.038), (0.012, 0.041), (0.022, 0.038), (0.030, 0.030),
                 (0.044, 0.008), (0.052, 0.002), (0.064, 0.0)]:
    hw, hh, rad = TRAY_W / 2 - inset, TRAY_H / 2 - inset, 0.13 - inset * 0.8
    ring_ = []
    for cx, cz, start in ((hw - rad, hh - rad, 0), (-hw + rad, hh - rad, 90), (-hw + rad, -hh + rad, 180), (hw - rad, -hh + rad, 270)):
        for i in range(17):
            a = math.radians(start + 90 * i / 16)
            ring_.append(bm.verts.new((cx + rad * math.cos(a), -h, cz + rad * math.sin(a))))
    rings.append(ring_)
for a, b in zip(rings, rings[1:]):
    for i in range(len(a)):
        j = (i + 1) % len(a)
        bm.faces.new((a[i], a[j], b[j], b[i]))
bm.faces.new(rings[-1])
o = add("Tabla", bm, brushed(), tray)

# ---------------------------------------------------------------- büyüteç çerçevesi
lens = tool("buyutec")
for name, major, minor, material in (("Cerceve", 0.300, 0.021, WHITE), ("IcHalka", 0.279, 0.005, STEEL)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=96, minor_segments=20,
                                     rotation=(math.pi / 2, 0, 0))
    o = bpy.context.object
    o.name, o.parent = name, lens
    o.data.materials.append(material)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))

# ---------------------------------------------------------------- ayna çerçevesi (camı oyun çizer)
mirror = tool("ayna")
for name, major, minor, material in (("Cerceve", 0.322, 0.020, STEEL), ("IcHalka", 0.300, 0.007, WHITE)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=128, minor_segments=24,
                                     rotation=(math.pi / 2, 0, 0))
    o = bpy.context.object
    o.name, o.parent = name, mirror
    o.data.materials.append(material)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))

# ---------------------------------------------------------------- ağda: tahta çubuk, bez bant ve sıcak ağda kabı
AMBER = mat("Agda", (0.72, 0.30, 0.045), rough=0.12, coat=1.0)
WOOD = mat("Tahta", (0.74, 0.56, 0.36), rough=0.62)
stick = tool("agda")


def slab(name, wide, top, low, thick, material, parent, bevel):
    """Uçları yuvarlak, ince uzun parça."""
    bm = bmesh.new()
    rim = [(wide * math.cos(a), top - wide + wide * math.sin(a)) for a in np.linspace(0, math.pi, 17)]
    rim += [(-wide * math.cos(a), low + wide - wide * math.sin(a)) for a in np.linspace(0, math.pi, 17)]
    front = [bm.verts.new((x, -thick, z)) for x, z in rim]
    back = [bm.verts.new((x, thick, z)) for x, z in rim]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(rim)):
        k = (i + 1) % len(rim)
        bm.faces.new((front[k], front[i], back[i], back[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = add(name, bm, material, parent, smooth=False)
    b = o.modifiers.new("Pah", "BEVEL")
    b.width, b.segments, b.limit_method = bevel, 3, "ANGLE"
    return o


slab("Cubuk", 0.036, 0.020, -1.30, 0.009, WOOD, stick, 0.004)
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
for v in bm.verts:
    z = v.co.z
    v.co = (v.co.x * (0.043 + 0.004 * math.sin(5 * z)), v.co.y * 0.020, -0.075 + 0.105 * z)
add("Ucu", bm, AMBER, stick)

strip = tool("bant")
bm = bmesh.new()
grid = [[bm.verts.new((0.15 * u, -0.012 * math.sin(3.2 * w + 0.6) - 0.004 * math.cos(9 * u), 0.52 * w))
         for u in np.linspace(-1, 1, 25)] for w in np.linspace(-1, 1, 61)]
for a, b in zip(grid, grid[1:]):
    for i in range(24):
        bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
weave = np.full((512, 256, 3), (0.93, 0.90, 0.84), float)
yy, xx = np.mgrid[0:512, 0:256]
weave *= (0.93 + 0.07 * np.sin(xx * math.pi / 3) * np.sin(yy * math.pi / 3))[..., None]
cloth = add("Bez", bm, painted("Bez", weave, 0.85), strip)
uv = cloth.data.uv_layers.new(name="UV")
for loop in cloth.data.loops:
    c = cloth.data.vertices[loop.vertex_index].co
    uv.data[loop.index].uv = (c.x / 0.30 + 0.5, c.z / 1.04 + 0.5)

wax_pot = tool("agda_kabi")
lathe("Kap", [(0.02, -0.02), (0.262, -0.02), (0.292, 0.0), (0.292, 0.050), (0.276, 0.060), (0.258, 0.050), (0.252, 0.0), (0.02, 0.0)], STEEL, wax_pot, seg=96)
bm = bmesh.new()
rings = []
for k in range(41):
    q = k / 40 * 0.256
    rings.append([bm.verts.new((q * math.cos(a), q * math.sin(a), 0.026 + 0.010 * math.cos(24 * q + a) * (q / 0.256) * (1 - (q / 0.256) ** 4)
                                + 0.012 * max(0, (q / 0.256 - 0.9) / 0.1) ** 2)) for a in np.linspace(0, 2 * math.pi, 96, endpoint=False)])
for a, b in zip(rings, rings[1:]):
    for i in range(96):
        bm.faces.new((a[i], b[i], b[(i + 1) % 96], a[(i + 1) % 96]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
add("Agda", bm, AMBER, wax_pot)
for o in wax_pot.children:
    o.rotation_euler = (math.pi / 2, 0, 0)

# ---------------------------------------------------------------- beyaz kalem ve kaş makası
CHALK = mat("Tebesir", (0.96, 0.94, 0.90), rough=0.70)
pencil = tool("kalem")
lathe("Uc", [(0.0015, 0.0), (0.0060, -0.006), (0.0150, -0.050), (0.0155, -0.056)], CHALK, pencil)
lathe("Ahsap", [(0.0155, -0.054), (0.0340, -0.150), (0.0345, -0.153)], WOOD, pencil, seg=48)
lathe("Govde", [(0.0330, -0.148), (0.0365, -0.155), (0.0365, -1.02), (0.0350, -1.03)], WHITE, pencil, seg=48)
lathe("Halka", [(0.0350, -1.005), (0.0385, -1.01), (0.0385, -1.06), (0.0350, -1.065)], STEEL, pencil, seg=48)
lathe("Kapak", [(0.0365, -1.06), (0.0365, -1.13), (0.0300, -1.155), (0.0020, -1.165)], WHITE, pencil, seg=48)

shears = tool("makas")
PIVOT = 0.235


def sweep(bm, path, radii, closed=False, flat=0.75, seg=14):
    """x-z düzlemindeki yol boyunca oval kesitli çubuk."""
    n, rings = len(path), []
    for i, ((x, z), q) in enumerate(zip(path, radii)):
        a = path[(i - 1) % n] if closed or i else path[0]
        b = path[(i + 1) % n] if closed or i < n - 1 else path[-1]
        t = math.atan2(b[1] - a[1], b[0] - a[0])
        rings.append([bm.verts.new((x - math.sin(t) * q * math.cos(c), q * flat * math.sin(c), z + math.cos(t) * q * math.cos(c)))
                      for c in np.linspace(0, 2 * math.pi, seg, endpoint=False)])
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1][::-1])


for name, side in (("BicakA", 1), ("BicakB", -1)):
    # Ağız: kesen kenar ortada, sırt dışarıda; uca doğru incelir
    bm = bmesh.new()
    outline = [(-0.003, PIVOT), (0.0035, PIVOT - 0.004), (0.014, 0.13), (0.021, 0.04), (0.024, -0.02), (0.016, -0.07), (-0.014, -0.07), (-0.016, -0.01), (-0.004, 0.03)]
    front = [bm.verts.new((side * x, -0.0045, z)) for x, z in outline]
    back = [bm.verts.new((side * x, 0.0045, z)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(outline)):
        k = (i + 1) % len(outline)
        bm.faces.new((front[k], front[i], back[i], back[k]))
    blade = add(name, bm, STEEL, shears, smooth=False)
    bv = blade.modifiers.new("Pah", "BEVEL")
    bv.width, bv.segments, bv.limit_method = 0.0022, 2, "ANGLE"
    blade.location = (0, side * 0.0050, -PIVOT)
    # Sap öbür yana geçer, parmak halkasıyla biter
    bm = bmesh.new()
    path = [(-side * (0.002 + 0.070 * (3 * t * t - 2 * t ** 3)), -0.05 - 0.33 * t) for t in np.linspace(0, 1, 18)]
    sweep(bm, path, [0.0165 - 0.0045 * math.sin(math.pi * t) for t in np.linspace(0, 1, 18)])
    ring = [(-side * 0.098 + 0.066 * math.cos(a), -0.465 + 0.090 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 56, endpoint=False)]
    sweep(bm, ring, [0.0135] * 56, closed=True, flat=0.9)
    grip = add("Sap" + name[-1], bm, STEEL, blade)
    grip.location = (0, 0, 0)
lathe("Vida", [(0.0005, 0.0135), (0.0120, 0.0130), (0.0150, 0.0100), (0.0150, -0.010)], RIM, shears, seg=40)
shears.children[-1].rotation_euler = (math.pi / 2, 0, 0)
shears.children[-1].location = (0, 0, -PIVOT)
notch = bmesh.new()
bmesh.ops.create_cube(notch, size=1.0)
for v in notch.verts:
    v.co = (v.co.x * 0.021, v.co.y * 0.002, v.co.z * 0.0032)
slot = add("VidaYarigi", notch, mat("Yarik", (0.05, 0.05, 0.05), rough=0.7), shears, smooth=False)
slot.location, slot.rotation_euler = (0, -0.0135, -PIVOT), (0, 0.5, 0)

# ---------------------------------------------------------------- makyaj aletleri; "Renk" parçasını oyun boyar
CREAM = mat("Renk", (0.80, 0.80, 0.80), rough=0.34, coat=0.5)
POWDER = mat("RenkPudra", (0.86, 0.80, 0.75), rough=0.85)


def tuft(name, parent, count, root, tip, low, high, flat, seed, thick=0.0022):
    """Kubbe uçlu, dolgun kıl demeti: kökte root, üçte ikisinde tip yarıçapında."""
    def width(t):
        return root + (tip - root) * math.sin(min(t / 0.66, 1.0) * math.pi / 2) - tip * 0.10 * max(t - 0.66, 0) / 0.34

    def crown(q):
        return high - (high - low) * 0.34 * q ** 2.6
    rnd = np.random.default_rng(seed)
    bm = bmesh.new()
    # İçteki dolu gövde: kıl aralarından boşluk görünmez
    rings = []
    for q, t in [(0.0, 1.0), (0.35, 1.0), (0.62, 1.0), (0.84, 1.0), (0.93, 0.9), (0.94, 0.66), (0.92, 0.4), (0.9, 0.0)]:
        z = low + (crown(q) - low) * t - 0.004
        rings.append([bm.verts.new((max(q, 0.004) * width(t) * math.cos(c), max(q, 0.004) * width(t) * flat * math.sin(c), z))
                      for c in np.linspace(0, 2 * math.pi, 28, endpoint=False)])
    for a_, b_ in zip(rings, rings[1:]):
        for i in range(28):
            bm.faces.new((a_[i], a_[(i + 1) % 28], b_[(i + 1) % 28], b_[i]))
    for _ in range(count):
        q, a = math.sqrt(rnd.uniform(0.15, 1)), rnd.uniform(0, 2 * math.pi)
        end = crown(q) + rnd.uniform(-0.004, 0.003)
        prev = None
        for t in (0.0, 0.3, 0.66, 0.88, 1.0):
            cx, cy, cz = q * width(t) * math.cos(a), q * width(t) * flat * math.sin(a), low + (end - low) * t
            w_ = thick * (1 - 0.7 * t ** 3)
            ring_ = [bm.verts.new((cx + w_ * math.cos(b), cy + w_ * math.sin(b), cz)) for b in (0.5, 2.6, 4.7)]
            if prev:
                for i in range(3):
                    bm.faces.new((prev[i], prev[(i + 1) % 3], ring_[(i + 1) % 3], ring_[i]))
            prev = ring_
        bm.faces.new(prev)
    return add(name, bm, POWDER, parent)


# aplikatör: fondöten, allık ve parlatıcı bununla noktalanır
wand = tool("aplikator")
lathe("Renk", [(0.0004, 0.007), (0.008, 0.003), (0.0145, -0.010), (0.0172, -0.030), (0.0162, -0.054), (0.0105, -0.074), (0.0070, -0.084)], CREAM, wand, (1, 0.72), seg=32)
lathe("Cubuk", [(0.0072, -0.080), (0.0072, -0.30)], GLASS, wand, seg=20)
handle(wand, -0.27, 1.02, 0.034)

# fondöten fırçası: dolgun ve yuvarlak
buffer = tool("yayma")
tuft("Renk", buffer, 700, 0.036, 0.086, -0.130, 0.040, 0.62, 5)
handle(buffer, -0.105, 1.22, 0.050)

# far fırçası: küçük, yassı
shade_brush = tool("far")
tuft("Renk", shade_brush, 420, 0.016, 0.031, -0.078, 0.012, 0.50, 6, 0.0016)
handle(shade_brush, -0.062, 1.12, 0.028)

# geçiş ve dudak fırçası: daha uzun, yumuşak
blend_brush = tool("gecis")
tuft("Renk", blend_brush, 520, 0.016, 0.040, -0.100, 0.018, 0.80, 8, 0.0016)
handle(blend_brush, -0.082, 1.14, 0.028)

# damla sünger: ucu yukarıda, yuvarlak tabanı aşağıda
puff = tool("damla")
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
for v in bm.verts:
    t = (v.co.z + 1) / 2
    pinch = 1.0 if t > 0.55 else 1.0 - 0.72 * ((0.55 - t) / 0.55) ** 1.35
    v.co = (v.co.x * 0.088 * pinch, v.co.y * 0.060 * pinch, v.co.z * 0.110 - 0.055)
add("Renk", bm, mat("DamlaSunger", (0.90, 0.84, 0.90), rough=0.80), puff)

# maskara: burgu kıllı uç, porselen sap
lash_wand = tool("maskara")
bm = bmesh.new()
sweep(bm, [(0, 0.008), (0, -0.20)], [0.0032, 0.0032], flat=1.0)
add("Tel", bm, STEEL, lash_wand)
rnd_ = np.random.default_rng(4)
bm = bmesh.new()
for k in range(620):
    t = k / 620
    a, z_ = t * 46 * math.pi + (math.pi if k % 2 else 0), -0.004 - 0.135 * t
    q = 0.0175 * (0.62 + 0.38 * math.sin(math.pi * min(t * 1.1 + 0.05, 1.0))) * rnd_.uniform(0.9, 1.05)
    d_ = Vector((math.cos(a), math.sin(a), 0))
    n_ = Vector((-d_.y, d_.x, 0)) * 0.0011
    up_ = Vector((0, 0, 0.0011))
    base_ = [bm.verts.new(v) for v in (Vector((0, 0, z_)) + n_, Vector((0, 0, z_)) - n_, Vector((0, 0, z_)) + up_)]
    top_ = bm.verts.new(d_ * q + Vector((0, 0, z_ + 0.002)))
    for i in range(3):
        bm.faces.new((base_[i], base_[(i + 1) % 3], top_))
add("Kil", bm, mat("Siyah", (0.018, 0.015, 0.015), rough=0.45), lash_wand)
handle(lash_wand, -0.185, 0.98, 0.046)

# ruj: eğik kesik uç, çelik bilezik, porselen gövde
lipstick = tool("ruj")
bm = bmesh.new()
rows = []
for z_, q in [(-0.16, 0.0270), (-0.05, 0.0270), (-0.030, 0.0268), (-0.012, 0.0250), (0.0, 0.0205), (0.006, 0.0130)]:
    rows.append([bm.verts.new((q * math.cos(a), q * math.sin(a), z_ - 0.9 * max(0.0, 1 - abs(min(z_, 0)) / 0.10) * (0.027 - q * math.cos(a)) * (1 if z_ > -0.10 else 0))) for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)])
for a, b in zip(rows, rows[1:]):
    for i in range(40):
        bm.faces.new((a[i], a[(i + 1) % 40], b[(i + 1) % 40], b[i]))
bm.faces.new(rows[-1])
add("Renk", bm, CREAM, lipstick)
lathe("Bilezik", [(0.0285, -0.125), (0.0315, -0.13), (0.0315, -0.215), (0.0330, -0.22)], STEEL, lipstick, seg=48)
lathe("Govde", [(0.0330, -0.218), (0.0420, -0.222), (0.0430, -0.230), (0.0430, -0.50), (0.0415, -0.512), (0.0010, -0.512)], WHITE, lipstick, seg=48)

# pamuklu çubuk
swab = tool("cubuk")
lathe("Renk", [(0.0006, 0.008), (0.0085, 0.004), (0.0135, -0.008), (0.0145, -0.028), (0.0120, -0.052), (0.0070, -0.074), (0.0046, -0.084)], mat("Pamuk", (0.93, 0.92, 0.90), rough=0.95), swab, seg=32)
lathe("Cubuk", [(0.0046, -0.075), (0.0046, -0.80)], PAPER, swab, seg=16)

# kontür kalemi: eğik kesik krem çubuk
contour = tool("kontur")
lathe("Renk", [(0.0006, 0.010), (0.018, 0.006), (0.0235, -0.006), (0.0245, -0.020), (0.0245, -0.090)], CREAM, contour, seg=36)
lathe("Bilezik", [(0.0250, -0.080), (0.0285, -0.085), (0.0285, -0.130), (0.0300, -0.135)], STEEL, contour, seg=44)
lathe("Govde", [(0.0300, -0.134), (0.0320, -0.140), (0.0320, -0.98), (0.0300, -1.000), (0.0010, -1.002)], WHITE, contour, seg=44)

# sivilce aleti: ince çelik halka orijindedir, sivilce içinde kalır
extractor = tool("sivilce")
bm = bmesh.new()
sweep(bm, [(0.046 * math.sin(a_), 0.056 * math.cos(a_)) for a_ in np.linspace(0, 2 * math.pi, 49)[:-1]], [0.0068] * 48, closed=True, flat=0.9)
add("Halka", bm, STEEL, extractor)
lathe("Boyun", [(0.0060, -0.054), (0.0085, -0.085), (0.0105, -0.150), (0.0130, -0.230), (0.0150, -0.270)], STEEL, extractor, seg=32)
lathe("Govde", [(0.0155, -0.265), (0.0215, -0.290), (0.0235, -0.340)] + [(0.0235 - 0.0022 * (k % 2), -0.345 - 0.013 * k) for k in range(13)]
      + [(0.0235, -0.520), (0.0200, -0.800), (0.0170, -0.960), (0.0100, -0.985), (0.0010, -0.988)], STEEL, extractor, seg=40)

# aydınlatıcı fırçası: alev biçimli, seyrek kıl
glow_brush = tool("aydinlatici")
tuft("Renk", glow_brush, 520, 0.018, 0.052, -0.120, 0.060, 0.55, 15, 0.0016)
handle(glow_brush, -0.100, 1.18, 0.032)

# göz kalemi: fırça uçlu sıvı eyeliner
liner = tool("eyeliner")
lathe("Renk", [(0.0003, 0.004), (0.0022, -0.012), (0.0050, -0.036), (0.0062, -0.056)], CREAM, liner, seg=24)
lathe("Uc", [(0.0066, -0.052), (0.0110, -0.060), (0.0140, -0.100), (0.0150, -0.130)], STEEL, liner, seg=32)
lathe("Govde", [(0.0155, -0.128), (0.0230, -0.170), (0.0250, -0.240), (0.0250, -0.900), (0.0180, -0.930), (0.0010, -0.934)], WHITE, liner, seg=40)

# ip makarası: kaş alma ipinin simgesi
spool = tool("ip")
lathe("Ust", [(0.001, 0.215), (0.118, 0.213), (0.125, 0.203), (0.125, 0.185), (0.060, 0.170)], WHITE, spool, seg=56)
lathe("Alt", [(0.060, -0.170), (0.125, -0.185), (0.125, -0.203), (0.118, -0.213), (0.001, -0.215)], WHITE, spool, seg=56)
COTTON = mat("Iplik", (0.90, 0.88, 0.84), rough=0.9)
lathe("Sarim", [(0.098 + 0.0042 * (k % 2), 0.172 - 0.344 * k / 76) for k in range(77)], COTTON, spool, seg=56)
bm = bmesh.new()
sweep(bm, [(0.098 * math.cos(a_) if a_ > 1.2 else 0.0355 + 0.06 * (1.2 - a_), 0.10 - 0.10 * (1.2 - a_) ** 2 * 3 - 0.02 * math.sin(a_)) for a_ in np.linspace(1.2, 0.0, 20)], [0.0042] * 20, flat=1.0)
add("Uc", bm, COTTON, spool).location.y = -0.104

# ---------------------------------------------------------------- saç aletleri: iş gören yer gövdenin ortasıdır
SHELL = mat("SacGovde", (0.80, 0.74, 0.68), rough=0.34, coat=0.5)
ROSE = mat("RoseGold", (0.72, 0.42, 0.32), metal=1.0, rough=0.28)
BARREL = mat("Silindir", (0.34, 0.36, 0.33), rough=0.38, coat=0.3)
DARK = mat("HavaYarigi", (0.035, 0.032, 0.030), rough=0.7)


def styler(name, low):
    """Sıcak hava üfleyen şekillendiricinin ortak sapı; başlığın altı low yüksekliğinde."""
    e = tool(name)
    lathe("Halka", [(0.040, low + 0.012), (0.058, low + 0.006), (0.062, low - 0.010), (0.062, low - 0.034), (0.057, low - 0.040)], ROSE, e, seg=48)
    lathe("Sap", [(0.056, low - 0.036), (0.066, low - 0.060), (0.068, low - 0.20), (0.060, low - 0.42), (0.058, low - 0.60), (0.064, low - 0.70)], SHELL, e, seg=48)
    lathe("Petek", [(0.064, low - 0.699), (0.060, low - 0.702), (0.062, low - 0.716), (0.060, low - 0.730), (0.062, low - 0.744), (0.060, low - 0.758), (0.054, low - 0.772), (0.001, low - 0.776)], DARK, e, seg=48)
    for k, z_ in enumerate((low - 0.16, low - 0.24)):
        knob = lathe("Dugme", [(0.016, -0.004), (0.0165, 0.004), (0.014, 0.0075), (0.001, 0.0085)], ROSE if k else WHITE, e, seg=28)
        knob.location, knob.rotation_euler = (0, -0.066, z_), (math.pi / 2, 0, 0)
    return e


def barrel(e, radius, high, low, slots):
    """Saçın sarıldığı silindir; havanın çıktığı sarmal yarıklar."""
    lathe("Silindir", [(0.001, high), (radius * 0.55, high - 0.004), (radius * 0.9, high - 0.016), (radius, high - 0.040), (radius, low), (0.042, low - 0.012)], BARREL, e, seg=56)
    lathe("Kapak", [(0.001, high + 0.012), (radius * 0.45, high + 0.009), (radius * 0.62, high - 0.004)], ROSE, e, seg=40)
    bm_ = bmesh.new()
    for s_ in range(slots):
        prev = None
        for t in np.linspace(0, 1, 26):
            a_ = 2 * math.pi * s_ / slots + 1.5 * t
            z_ = high - 0.06 - (high - low - 0.09) * t
            w_ = 0.0042 * math.sin(math.pi * min(max(t, 0.02), 0.98)) ** 0.3 / radius
            pair = [bm_.verts.new(((radius + 0.0007) * math.cos(a_ + d), (radius + 0.0007) * math.sin(a_ + d), z_)) for d in (-w_, w_)]
            if prev:
                bm_.faces.new((prev[0], prev[1], pair[1], pair[0]))
            prev = pair
    add("Yarik", bm_, DARK, e)


wave_tool = styler("sekil_dalga", -0.26)
barrel(wave_tool, 0.070, 0.24, -0.26, 7)
curl_tool = styler("sekil_bukle", -0.26)
barrel(curl_tool, 0.044, 0.26, -0.26, 5)

# düzleştirme başlığı: havayı tele paralel üfleyen uzun fırça
flat_tool = styler("sekil_duz", -0.24)
lathe("Govde", [(0.001, 0.236), (0.030, 0.232), (0.052, 0.214), (0.060, 0.180), (0.060, -0.200), (0.050, -0.234), (0.042, -0.250)], BARREL, flat_tool, (1, 0.55), seg=56)
bm = bmesh.new()
pins = bmesh.new()
for row in range(25):
    for k in range(7):
        a_ = (k - 3) * 0.27
        x_, z_ = 0.060 * math.sin(a_), 0.185 - 0.370 * row / 24
        y_ = -0.033 * math.cos(a_)
        out_ = Vector((math.sin(a_), -1.4, 0)).normalized()
        tip_ = Vector((x_, y_, z_)) + out_ * 0.030
        side_ = Vector((0, 0, 1)).cross(out_) * 0.0016
        quad = [bm.verts.new(v) for v in (Vector((x_, y_, z_)) - side_, Vector((x_, y_, z_)) + side_, tip_ + side_, tip_ - side_)]
        bm.faces.new(quad)
        bmesh.ops.create_icosphere(pins, subdivisions=1, radius=0.0036, matrix=Matrix.Translation(tip_))
add("Dis", bm, DARK, flat_tool)
add("DisUcu", pins, ROSE, flat_tool)

# geniş saç fırçası
paddle = tool("sac_firca")
lathe("Tabla", [(0.001, 0.205), (0.060, 0.196), (0.105, 0.150), (0.122, 0.060), (0.118, -0.060), (0.090, -0.160), (0.045, -0.215), (0.026, -0.240)], SHELL, paddle, (1, 0.20), seg=64)
lathe("Yastik", [(0.001, 0.180), (0.052, 0.172), (0.090, 0.134), (0.104, 0.056), (0.100, -0.056), (0.076, -0.142), (0.001, -0.180)], mat("Yastik", (0.62, 0.36, 0.34), rough=0.6), paddle, (1, 0.16), seg=64, offset=(0, -0.012, 0))
bm = bmesh.new()
for row in range(13):
    z_ = 0.150 - 0.290 * row / 12
    half = 0.098 * math.sqrt(max(1 - (z_ / 0.182) ** 2, 0))
    for k in range(9):
        x_ = -half + 2 * half * k / 8
        bmesh.ops.create_cone(bm, segments=8, radius1=0.0018, radius2=0.0032, depth=0.036, matrix=Matrix.Translation((x_, -0.038, z_)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
add("Dis", bm, WHITE, paddle)
lathe("Sap", [(0.024, -0.232), (0.030, -0.27), (0.032, -0.50), (0.036, -0.74), (0.030, -0.80), (0.001, -0.812)], SHELL, paddle, (1, 0.8), seg=40)

# boya fırçası: yassı, geniş uç; arkasında tarak dişi yok
dye_brush = tool("boya")
tuft("Renk", dye_brush, 620, 0.060, 0.072, -0.100, 0.055, 0.24, 21, 0.0020)
lathe("Yaka", [(0.001, -0.075), (0.066, -0.080), (0.070, -0.100), (0.066, -0.170), (0.030, -0.215), (0.022, -0.230)], BARREL, dye_brush, (1, 0.34), seg=48)
lathe("Sap", [(0.022, -0.225), (0.027, -0.26), (0.030, -0.46), (0.024, -0.72), (0.012, -0.86), (0.001, -0.868)], SHELL, dye_brush, (1, 0.7), seg=40)

# topuz lastiği: büzgülü saten
band_ = tool("toka")
bm = bmesh.new()
rings = []
for i in range(96):
    a_ = 2 * math.pi * i / 96
    fold_ = 0.5 + 0.5 * math.sin(a_ * 17 + 1.3 * math.sin(a_ * 3))
    ring_ = []
    for c in np.linspace(0, 2 * math.pi, 20, endpoint=False):
        q = 0.034 * (0.78 + 0.30 * fold_ + 0.10 * math.sin(c * 3 + a_ * 11))
        d = 0.092 + q * math.cos(c)
        ring_.append(bm.verts.new((d * math.cos(a_), d * math.sin(a_), 1.25 * q * math.sin(c))))
    rings.append(ring_)
for i in range(96):
    a_, b_ = rings[i], rings[(i + 1) % 96]
    for k in range(20):
        bm.faces.new((a_[k], a_[(k + 1) % 20], b_[(k + 1) % 20], b_[k]))
add("Lastik", bm, mat("Saten", (0.62, 0.30, 0.30), rough=0.36, coat=0.2), band_)

# ---------------------------------------------------------------- çıktılar
tools = {"spatula": spatula, "yelpaze": fan, "cimbiz": tweezers, "kap": pot, "tepsi": tray, "buyutec": lens, "damlalik": dropper, "rulo": roller, "jole": jelly, "kap_jole": gel_pot, "kil": clay, "sunger": sponge, "tarak": comb, "kirpik": picker, "ped": pad, "tutkal": glue, "ayna": mirror, "agda": stick, "bant": strip, "agda_kabi": wax_pot, "kalem": pencil, "makas": shears,
         "aplikator": wand, "yayma": buffer, "far": shade_brush, "gecis": blend_brush, "damla": puff, "maskara": lash_wand, "ruj": lipstick, "cubuk": swab,
         "kontur": contour, "sivilce": extractor, "aydinlatici": glow_brush, "eyeliner": liner, "ip": spool,
         "sekil_duz": flat_tool, "sekil_dalga": wave_tool, "sekil_bukle": curl_tool, "sac_firca": paddle, "toka": band_, "boya": dye_brush}


def tree(o):
    yield o
    for c in o.children:
        yield from tree(c)


def light(loc, target, size, energy):
    l = bpy.data.lights.new("Isik", "AREA")
    l.energy, l.size = energy, size
    o = bpy.data.objects.new("Isik", l)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(o)


light((-1.5, -3.5, 2.6), (0, 0, -0.4), 1.6, 125)
light((2.6, -2.2, 0.2), (0, 0, -0.5), 1.2, 30)
w = bpy.data.worlds.new("Dunya")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.92, 0.90, 0.88, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.42
scene.world = w
cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera"))
cam.data.type = "ORTHO"
cam.rotation_euler = (math.pi / 2, 0, 0)
scene.collection.objects.link(cam)
scene.camera = cam
r = scene.render
r.engine = "CYCLES"
scene.cycles.samples, scene.cycles.use_denoising = 48, True
r.film_transparent = True
r.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"

# Elde tutulmayan parçalar yalnızca görüntü olarak kullanılır: çözünürlük ve kadraj genişliği
FLAT = {"kap": (360, 360, 0.64), "kap_jole": (360, 360, 0.64), "tutkal": (360, 360, 0.64), "tepsi": (1860, 1240, TRAY_W), "buyutec": (520, 520, 0.70), "ayna": (760, 760, 0.70), "agda_kabi": (360, 360, 0.64), "bant": (200, 480, 1.68), "ip": (200, 480, 0.78)}
TINTS = {"ruj": {"ruj": (0.42, 0.012, 0.030)},
         "kontur": {"kontur": (0.30, 0.15, 0.08)}, "eyeliner": {"eyeliner": (0.55, 0.36, 0.10)},
         "aplikator": {"aplikator": (0.66, 0.40, 0.20), "allik": (0.62, 0.060, 0.085), "parlatici": (0.62, 0.24, 0.035)}}
for sub in ("models", "icons"):
    os.makedirs(os.path.join(OUT, sub), exist_ok=True)
for name, root in tools.items():
    if args[2:] and name not in args[2:]:
        continue
    for o in scene.objects:
        o.select_set(False)
    for o in tree(root):
        o.select_set(True)
    if name not in FLAT:
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "models", name + ".glb"), use_selection=True, export_apply=True)
    for other in tools.values():
        for o in tree(other):
            o.hide_render = other is not root
    if name in FLAT:
        r.resolution_x, r.resolution_y, cam.data.ortho_scale = FLAT[name]
        cam.location = (0, -5, 0)
    else:
        r.resolution_x, r.resolution_y = 200, 480
        top = {"spatula": 0.16, "yelpaze": 0.36, "cimbiz": 0.03, "damlalik": 0.04, "rulo": 0.13, "jole": 0.16, "kil": 0.14, "sunger": 0.45, "tarak": 0.14, "kirpik": 0.03, "ped": 0.45, "agda": 0.10, "kalem": 0.06, "makas": 0.10,
               "aplikator": 0.06, "yayma": 0.10, "far": 0.06, "gecis": 0.06, "damla": 0.16, "maskara": 0.07, "ruj": 0.10, "cubuk": 0.06,
               "kontur": 0.05, "sivilce": 0.09, "aydinlatici": 0.11, "eyeliner": 0.04, "sekil_duz": 0.27, "sekil_dalga": 0.28, "sekil_bukle": 0.30, "sac_firca": 0.24, "toka": 0.25, "boya": 0.10}[name]
        bottom = {"spatula": -1.50, "yelpaze": -1.15, "cimbiz": -1.34, "damlalik": -1.32, "rulo": -1.27, "jole": -1.50, "kil": -1.50, "sunger": -0.45, "tarak": -1.25, "kirpik": -1.27, "ped": -0.45, "agda": -1.36, "kalem": -1.20, "makas": -0.92,
                  "aplikator": -1.36, "yayma": -1.38, "far": -1.22, "gecis": -1.26, "damla": -0.27, "maskara": -1.24, "ruj": -0.62, "cubuk": -0.86,
                  "kontur": -1.02, "sivilce": -1.01, "aydinlatici": -1.30, "eyeliner": -0.96, "sekil_duz": -1.04, "sekil_dalga": -1.06, "sekil_bukle": -1.06, "sac_firca": -0.84, "toka": -0.25, "boya": -0.90}[name]
        cam.location, cam.data.ortho_scale = (0, -5, (top + bottom) / 2), max((top - bottom) * 1.04, {"damla": 0.30, "ruj": 0.34, "cubuk": 0.40, "aplikator": 0.56, "yayma": 0.62, "far": 0.50, "gecis": 0.52, "maskara": 0.54, "kontur": 0.44, "sivilce": 0.44, "aydinlatici": 0.56, "eyeliner": 0.30, "toka": 0.40, "boya": 0.56}.get(name, 0.70) * 480 / 200)
    # Ürün taşıyan uçlar simgede kendi renginde durur; oyunda renk seçime göre değişir
    for icon, tone_ in TINTS.get(name, {name: None}).items():
        if tone_:
            CREAM.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*tone_, 1)
        r.filepath = os.path.join(OUT, "icons", icon + ".png")
        bpy.ops.render.render(write_still=True)
    print("ALET", name, sum(len(o.data.polygons) for o in tree(root) if o.type == "MESH"), "yüz")
for o in scene.objects:
    o.hide_render = False
if len(args) > 1:
    name_order = list(tools)
    for i, root in enumerate(tools.values()):
        root.location.x = i * 0.9 + (0.5 if name_order[i] == "tepsi" else 0.0) + (0.7 if name_order[i] in ("buyutec", "damlalik", "rulo", "jole", "kap_jole", "kil", "sunger", "tarak", "kirpik", "ped", "tutkal", "ayna", "agda", "bant", "agda_kabi", "kalem", "makas", "aplikator", "yayma", "far", "gecis", "damla", "maskara", "ruj", "cubuk", "kontur", "sivilce", "aydinlatici", "eyeliner", "ip", "sekil_duz", "sekil_dalga", "sekil_bukle", "sac_firca", "toka", "boya") else 0.0)
    bpy.context.preferences.filepaths.save_version = 0
    r.filepath = "//simge.png"
    scrub_paths()
    for sc in bpy.data.scenes:      # bu bilgisayarın klasör yolu dosyada kalmasın
        sc.render.filepath = "_" * 1000
        sc.render.filepath = ""
    bpy.ops.wm.save_as_mainfile(filepath=args[1], compress=True)
