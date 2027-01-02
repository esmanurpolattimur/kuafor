# Üçüncü taraf bileşenler

| Bileşen | Kullanım | Lisans | Kaynak |
|---|---|---|---|
| Human Base Meshes v1.4.1 (Blender Studio) | Baş modelinin başlangıç ağı | CC0 | https://www.blender.org/download/demo-files/ |
| Godot Engine 4.8 | Oyun motoru; .exe içinde dağıtılır | MIT | https://godotengine.org/license |

Yüz oranları, cilt boyası, saç, kaş, kirpik, göz dokusu, toka ve ışık bu proje için `blender/build_head.py` ile üretilmiştir. Kaş telleri, beyaz kalem izi, ciltteki ağda, çekilen bant, ipek kirpikler, göz pedi, kaş ipi, sivilceler, makyaj ve açık saç oyunda kodla çizilir. Saçın yolları `blender/sac_yollari.py`, saçsız baş `blender/sacsiz_bas.py`, dönen baş `blender/sacsiz_turu.py` ile üretilmiştir. Saç şekillendirici özgün bir tasarımdır. Alet modelleri ve simgeleri `blender/build_tools.py` ile üretilmiştir.

Bütün sesler `audio/build_sounds.py` ile sıfırdan sentezlenmiştir; kayıt ya da örnek kullanılmamıştır.

## Godot Engine lisansı

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
