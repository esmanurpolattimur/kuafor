"""Saçsız başı her açıdan işler. Cilt boyası yere göre hesaplandığı için baş değil,
kamerayla ışıklar birlikte döner; görüntü, başın ışığın önünde dönmesiyle aynıdır.
Oyun bu kareleri kafanın 3B ağına giydirir (head.gdshader). Ağı da GLB olarak çıkarır.

Kullanım: blender -b karakter.blend --factory-startup -P sacsiz_turu.py -- <kare klasörü> <bas.glb> [açı ...]
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

OUT, GLB, *ONLY = sys.argv[sys.argv.index("--") + 1:]
COUNT, SIZE = 12, int(os.environ.get("KARE", 1024))                 # 30 derecede bir kare
PIVOT = Vector((0, -0.020, 0))         # boynun ortası (m); oyunda z = 0.20

scene, r = bpy.context.scene, bpy.context.scene.render
keep = []
for o in list(bpy.data.objects):
    if o.name.startswith(("Sac", "Toka", "Kas")):
        o.hide_render = True
    elif o.type in ("MESH", "CURVES"):
        keep.append(o)
rig = [o for o in bpy.data.objects if o.type in ("LIGHT", "CAMERA")]
base = {o.name: o.matrix_world.copy() for o in rig}

# Yüz boyası önden arkaya düz izdüşümdür; başın arkasına sade cilt, saç dibi ve giysi boyanır
skin = bpy.data.objects["Bas"].data.materials[0]
nt = skin.node_tree
FRAME = 0.35
pos = nt.nodes.new("ShaderNodeNewGeometry")
split = nt.nodes.new("ShaderNodeSeparateXYZ")
nt.links.new(pos.outputs["Position"], split.inputs[0])
behind = nt.nodes.new("ShaderNodeMapRange")
behind.interpolation_type = "SMOOTHSTEP"
behind.inputs["From Min"].default_value, behind.inputs["From Max"].default_value = -0.040, -0.006
nt.links.new(split.outputs["Y"], behind.inputs["Value"])
for node in [x for x in nt.nodes if x.type == "TEX_IMAGE"]:
    im = node.image
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    x = np.abs((np.arange(w) + .5) / w - .5)[None] * FRAME
    z = (((np.arange(h) + .5) / h - .5) * FRAME)[:, None]
    line = np.interp(x, [0, .05, .066, .074, .2], [-.036, -.030, -.012, .036, .04])
    rnd = np.random.default_rng(3)
    rough_ = sum(np.interp(x * f, np.arange(40), rnd.random(40)) for f in (110, 260, 600)) / 3 - .5
    t = np.clip((z - line + .010 * rough_ + .009) / .018, 0, 1)[..., None]
    scalp = (t * t * (3 - 2 * t))
    colour = im.colorspace_settings.name == "sRGB"
    plain = (.875, .665, .545) if colour else (.25, .45, 1.0)
    dark = (.200, .118, .090) if colour else (.25, .85, .2)
    grain = .97 + .06 * rnd.random((h // 8 + 1, w // 8 + 1)).repeat(8, 0).repeat(8, 1)[:h, :w, None] if colour else 1
    new = (np.array(plain) * (1 - scalp) + np.array(dark) * scalp) * grain
    cloth = np.broadcast_to(z < -.119 + .011 * np.sqrt(np.clip(1 - (x / .066) ** 2, 0, 1)), (h, w))
    px[..., :3] = np.where(cloth[..., None], (.285, .27, .262) if colour else (.25, .85, .2), new)
    back = bpy.data.images.new(im.name + "_arka", w, h, float_buffer=not colour)
    back.colorspace_settings.name = im.colorspace_settings.name
    back.pixels.foreach_set(px.ravel())
    back.pack()
    other = nt.nodes.new("ShaderNodeTexImage")
    other.image, other.extension = back, "EXTEND"
    nt.links.new(node.inputs[0].links[0].from_socket, other.inputs[0])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    targets = [l.to_socket for l in node.outputs[0].links]
    nt.links.new(behind.outputs[0], mix.inputs["Factor"])
    nt.links.new(node.outputs[0], mix.inputs[6])
    nt.links.new(other.outputs[0], mix.inputs[7])
    for target in targets:
        nt.links.new(mix.outputs[2], target)

r.resolution_x = r.resolution_y = SIZE
r.resolution_percentage, r.use_border = 100, False
r.threads_mode, r.threads = "FIXED", int(os.environ.get("IPLIK", 14))
scene.cycles.samples, scene.cycles.use_denoising = int(os.environ.get("ORNEK", 64)), True
r.use_persistent_data = True
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
os.makedirs(OUT, exist_ok=True)
for k in ([int(a) for a in ONLY] if ONLY else range(COUNT)):
    # Artı açı: oyundaki dönüşle aynı yön (yukarıdan bakınca saat yönünün tersi)
    turn = Matrix.Translation(PIVOT) @ Matrix.Rotation(-2 * math.pi * k / COUNT, 4, "Z") @ Matrix.Translation(-PIVOT)
    for o in rig:
        o.matrix_world = turn @ base[o.name]
    r.filepath = os.path.join(OUT, f"bas_{k:02d}.png")
    bpy.ops.render.render(write_still=True)
    print("KARE", k, flush=True)

if GLB != "-":
    for o in scene.objects:
        o.select_set(False)
    head = bpy.data.objects["Bas"]
    low = head.copy()
    low.data = head.data.copy()
    low.name = "BasAg"
    low.data.materials.clear()
    while low.data.uv_layers:
        low.data.uv_layers.remove(low.data.uv_layers[0])
    while low.data.color_attributes:
        low.data.color_attributes.remove(low.data.color_attributes[0])
    low.shape_key_clear() if low.data.shape_keys else None
    scene.collection.objects.link(low)
    m = low.modifiers.new("Azalt", "DECIMATE")
    m.ratio = 42000 / max(len(head.data.polygons) * 2, 1)
    # Gözler ayrı küre: aynı ağa katılır
    eyes = []
    for name in ("Goz0", "Goz1"):
        e = bpy.data.objects[name].copy()
        e.data = e.data.copy()
        e.data.materials.clear()
        scene.collection.objects.link(e)
        eyes.append(e)
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(low.evaluated_get(dg))
    low.modifiers.clear()
    low.data = mesh
    for o in [low, *eyes]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.join()
    # Oyunun ölçüsü: 1 birim 10 cm
    low.data.transform(Matrix.Scale(10, 4) @ low.matrix_world)
    low.matrix_world = Matrix.Identity(4)
    bpy.ops.object.shade_smooth()
    bpy.ops.export_scene.gltf(filepath=GLB, use_selection=True, export_materials="NONE", export_texcoords=False)
    print("AG", len(low.data.polygons))
print("TAMAM")
