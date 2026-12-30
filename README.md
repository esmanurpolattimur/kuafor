# Atelier (çalışma adı)

Godot 4.8 ve Blender ile geliştirilen, rahatlatıcı bir cilt bakımı simülasyonu.

**Durum:** Erken geliştirme. Stüdyo sahnesi, kamera ve göz kırpan karakter çalışıyor. Bakım aletleri ve arayüz henüz yok.

## Çalıştırma

1. [Godot 4.8](https://godotengine.org/download) standart sürümünü indir.
2. `game/project.godot` dosyasını aç ve F5'e bas.

| Girdi | İşlev |
|---|---|
| Tekerlek / iki parmak | Yakınlaş |
| Orta veya sağ tuşla sürükle | Kaydır |

## Testler

```
godot --headless --path game --script res://tests/test_camera.gd
godot --headless --path game --script res://tests/test_character.gd
```

## Karakteri yeniden üretme

Blender 5.3 ve CC0 lisanslı [Human Base Meshes](https://www.blender.org/download/demo-files/) paketi gerekir:

```
blender -b --factory-startup -P blender/build_head.py -- --bundle human_base_meshes_bundle.blend --out portre.png
```

## Belgeler

- [Oyun tasarım dokümanı](docs/GDD.md)
- [Üçüncü taraf lisansları](docs/LISANSLAR.md)
