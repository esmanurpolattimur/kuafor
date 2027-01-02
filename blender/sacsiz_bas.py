"""Başı saçsız işler ve saçın tutunacağı yüzeyi çıkarır; saç telleri oyunda çizilir.

Kullanım: blender -b karakter.blend --factory-startup -P sacsiz_bas.py -- <bas.png>
Sonra:    python sacsiz_birlestir.py <bas.png> <yuz_acik.png> <yuz_sacsiz.png>
"""
import sys

import bpy

scene, r = bpy.context.scene, bpy.context.scene.render
for o in bpy.data.objects:
    if o.name.startswith(("Sac", "Toka", "Kas")):
        o.hide_render = True
r.resolution_x = r.resolution_y = 2048
r.resolution_percentage = 100
r.use_border = False
r.threads_mode, r.threads = "FIXED", 12
scene.cycles.samples = 160
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
r.filepath = sys.argv[-1]
bpy.ops.render.render(write_still=True)
print("TAMAM")
