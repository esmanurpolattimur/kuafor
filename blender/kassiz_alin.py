"""Yüzün kaş bölgesini kaşsız işler; kaş telleri oyunda çizilir.

Kullanım: blender -b karakter.blend --factory-startup -P kassiz_alin.py -- <alin.png>
Sonra:    python kassiz_birlestir.py <alin.png> <yuz_acik.png> <goz_kapali.png>
"""
import sys

import bpy

scene, r = bpy.context.scene, bpy.context.scene.render
for o in bpy.data.objects:
    if o.name.startswith("Kas"):
        o.hide_render = True
r.resolution_x = r.resolution_y = 2048
r.resolution_percentage = 100
r.use_border = r.use_crop_to_border = True
r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = [v / 3.5 + 0.5 for v in (-0.72, 0.72, 0.46, 0.80)]
scene.cycles.samples = 256
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
r.filepath = sys.argv[-1]
bpy.ops.render.render(write_still=True)
