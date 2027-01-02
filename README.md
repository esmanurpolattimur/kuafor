# Atelier (çalışma adı)

Godot 4.8 ve Blender ile geliştirilen, rahatlatıcı bir cilt bakımı simülasyonu.

**Durum:** Oynanabilir ([test raporu](docs/TEST_RAPORU.md)). Panelin altındaki yuvarlak ayna yüzü canlı gösteriyor; tıklayınca büyüyor. Kömür maskesi baştan sona oynanıyor: sürme, yelpazeyle kurutma, cımbızla soyma ve tepside büyüteçle inceleme. Ardından cilde serum damlatılıp yüz rulosuyla yediriliyor. İkinci ürün olarak yedi renkli, esneyerek soyulan jöle maske var. Üçüncü ürün kil: kuruyunca çatlıyor ve nemli süngerle siliniyor. Müşteriler sivilceyle geliyor: çelik halkayla basılı tutunca içi çıkıyor, burundaki 46 küçük gözenek halkayı gezdirince boşalıyor, pamuklu çubukla siliniyor. Panelde sekiz sekme var. Kaş: 1384 telin her biri ayrı ayrı taranıyor, makasla kısaltılıyor, cımbızla alınıyor; biçimi beyaz kalemle oyuncu çiziyor, çizginin dışı iple sıra sıra, ağda ve bantla topluca temizleniyor. Kirpik: göz pedi konuyor, 8–14 mm ipek kirpikler tutkala batırılıp tek tek takılıyor, kurutulup taranıyor. Ana menü, duraklatma, görüntü ayarları ve önce/sonra karşılaştırmalı sonuç ekranı çalışıyor. Aletlerin, düğmelerin ve ortamın sesleri var; hepsi kodla üretildi. Oyun Türkçe açılıyor; ayarlardan İngilizceye geçilebiliyor. Bakımın ardından makyaj geliyor: fondöten nokta nokta bırakılıp yayma fırçasıyla yediriliyor, allık damla süngerle dağıtılıyor, yirmi renklik paletten far sürülüp geçiş fırçasıyla eritiliyor; kontür, aydınlatıcı, simli eyeliner, maskara, ruj, parlatıcı ve taşanı alan pamuklu çubuk da var. Saç sekmesinde tokalar açılıyor ve model 360 derece dönüyor: saç kısaltılıp uzatılıyor, 14 renge boyanıyor, fırçalanıyor, sıcak hava üfleyen şekillendiriciyle düzleştiriliyor, dalgalandırılıyor ya da bukle yapılıyor, tepede topuz toplanıyor. Her bakımın bir müşterisi, bir isteği ve sonunda bir yorumu oluyor.

| Islak | Kuru | Soyma | Tepsi | Serum | Rulo |
|---|---|---|---|---|---|
| ![Islak maske](docs/gorseller/2_islak.png) | ![Kuru maske](docs/gorseller/4_kuru.png) | ![Soyma](docs/gorseller/6_soyma.png) | ![Tepsi ve büyüteç](docs/gorseller/8_tepsi.png) | ![Serum damlaları](docs/gorseller/9_serum.png) | ![Yüz rulosu](docs/gorseller/10_rulo.png) |

| Jöle | Jöle soyma | Renkler |
|---|---|---|
| ![Jöle maske](docs/gorseller/12_jole.png) | ![Jölenin esneyerek soyulması](docs/gorseller/13_jole_soyma.png) | ![Jöle renkleri](docs/gorseller/14_jole_renkler.png) |

| Kil | Kuruyan kil | Sünger |
|---|---|---|
| ![Islak kil](docs/gorseller/15_kil.png) | ![Kuruyup çatlayan kil](docs/gorseller/16_kil_kuru.png) | ![Süngerle silme](docs/gorseller/17_sunger.png) |

| Doğal kaş | İpek kirpik takma | Gözler açık |
|---|---|---|
| ![Doğal kaş](docs/gorseller/21_kas.png) | ![İpek kirpik takma](docs/gorseller/22_kirpik.png) | ![Takılmış ipek kirpikler](docs/gorseller/23_kirpik_acik.png) |

| Ana menü | Ayarlar | Sonuç |
|---|---|---|
| ![Ana menü](docs/gorseller/18_menu.png) | ![Ayarlar](docs/gorseller/19_ayarlar.png) | ![Sonuç ekranı](docs/gorseller/20_sonuc.png) |

| Beyaz kalem | Kaş makası | Cımbız |
|---|---|---|
| ![Beyaz kalemle biçim çizme](docs/gorseller/29_kalem.png) | ![Kaş makası](docs/gorseller/30_makas.png) | ![Cımbız](docs/gorseller/31_cimbiz.png) |

| Ağda sürme | Bandı çekme | Bandın arkası |
|---|---|---|
| ![Ağda sürme](docs/gorseller/26_agda.png) | ![Bandı çekme](docs/gorseller/27_bant.png) | ![Bandın arkasındaki tüyler](docs/gorseller/28_bant_arkasi.png) |

| Müşteri | Fondöten | Allık |
|---|---|---|
| ![Müşteri kartı](docs/gorseller/35_musteri.png) | ![Nokta nokta fondöten](docs/gorseller/36_fondoten.png) | ![Allığı yedirme](docs/gorseller/37_allik.png) |

| Far ve maskara | Ruj ve parlatıcı | Sonuç |
|---|---|---|
| ![Far ve maskara](docs/gorseller/38_goz.png) | ![Ruj ve parlatıcı](docs/gorseller/39_dudak.png) | ![Makyajlı sonuç ekranı](docs/gorseller/40_makyaj_sonuc.png) |

| İple kaş alma | 20 renk far | Simli eyeliner |
|---|---|---|
| ![İple kaş alma](docs/gorseller/41_ip.png) | ![Yirmi renklik far paleti](docs/gorseller/42_palet.png) | ![Simli eyeliner](docs/gorseller/43_eyeliner.png) |

| Kontür | Şekillendirme | Topuzlu sonuç |
|---|---|---|
| ![Kontür çizgileri](docs/gorseller/44_kontur.png) | ![Bukle başlığıyla şekillendirme](docs/gorseller/45_sekil.png) | ![Topuzlu sonuç ekranı](docs/gorseller/47_topuz_sonuc.png) |

![Sivilce ve burun gözeneklerini sıkma](docs/gorseller/50_sivilce.png)

![Düz, dalgalı ve kıvırcık saç](docs/gorseller/46_saclar.png)

![Saç yapılırken model 360 derece döner](docs/gorseller/48_donus.png)

![Kısa ve uzun saç, saç renkleri](docs/gorseller/49_renkler.png)

| Telefon | Tablet, dik | Tablet, yatay |
|---|---|---|
| ![Telefonda](docs/gorseller/32_telefon.png) | ![Dik tablette](docs/gorseller/33_tablet_dik.png) | ![Yatay tablette](docs/gorseller/34_tablet_yatay.png) |

| İngilizce arayüz | Ayna, büyütülmüş |
|---|---|
| ![İngilizce arayüz](docs/gorseller/24_ingilizce.png) | ![Büyütülmüş ayna](docs/gorseller/25_ayna.png) |

## Oyna

**[Tarayıcıda oyna](https://esmanurpolattimur.github.io/kuafor/)**: telefon, tablet ve bilgisayar için; indirme ya da kurulum yok.

**[Atelier.exe'yi indir](https://github.com/esmanurpolattimur/kuafor/releases/latest/download/Atelier.exe)** (Windows, yaklaşık 122 MB). Kurulum gerekmez. Dosya imzalı olmadığı için Windows ilk açılışta uyarı gösterebilir: "Ek bilgi" → "Yine de çalıştır".

Bütün sürümler: [Releases](https://github.com/esmanurpolattimur/kuafor/releases)

## Kaynaktan çalıştırma

1. [Godot 4.8](https://godotengine.org/download) standart sürümünü indir.
2. `game/project.godot` dosyasını aç ve F5'e bas.

| Girdi | İşlev |
|---|---|
| Sol tuşla sürükle | Seçili aleti kullan |
| Maske kabına / tutkala tıkla | Spatulayı doldur / kirpik demetini batır |
| cilt · kaş · kirpik · ten · yanak · göz · dudak · saç | Aşama değiştir |
| Aynaya tıkla | Büyüt / küçült |
| Merceğin dışına tıkla / Esc | Tepsi ekranını kapat |
| Esc / üç nokta | Duraklat, devam et |
| Saç sekmesinde boşluğu ya da yüzü sürükle, sol / sağ ok | Modeli çevir |
| bakımı bitir | Sonuç ekranı |
| Ctrl+Z / Ctrl+Y | Geri al / yinele |
| Tekerlek / iki parmak | Yakınlaş |
| Orta veya sağ tuşla sürükle | Kaydır |

Dokunmatik ekranda:

| Girdi | İşlev |
|---|---|
| Tek parmak | Seçili aleti kullan; ince aletlerin ucu parmağın biraz üstünde durur (ayarlardan değişir) |
| Cımbızla bir telin üstünde bekle, sonra çek | Teli al |
| Makasla kısa dokunuş / bekletme | Bir kez kes / kesmeye devam et |
| İki parmak | Yakınlaş ve kaydır |
| Alet seçili değilken tek parmak | Kaydır |

## Web sürümü

Oyun tarayıcıda da çalışır; telefon ve dik tablette panel alta iner. Godot'nun web dışa aktarma şablonu (`web_nothreads_release.zip`) kurulu olmalı:

```
godot --headless --path game --export-release Web ../build/web/index.html
python -m http.server 8765 --directory build/web
```

Ardından `http://localhost:8765` adresini aç. Sayfanın kalıbı `game/web/sayfa.html` dosyasıdır. Tarayıcının çizicisi renkleri çevirmediği için gölgelendiriciler `game/shaders/color.gdshaderinc` içindeki işlevleri kullanır.

## Android sürümü

Android SDK, JDK 17 ve Godot'nun Android şablonu kurulu olmalı. İmza anahtarı ortam değişkenleriyle verilir:

```
GODOT_ANDROID_KEYSTORE_RELEASE_PATH, GODOT_ANDROID_KEYSTORE_RELEASE_USER, GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
godot --headless --path game --export-release Android ../build/Atelier.apk
```

## Testler

```
godot --headless --path game --script res://tests/test_camera.gd
godot --headless --path game --script res://tests/test_character.gd
godot --headless --path game --script res://tests/test_treatment.gd
godot --headless --path game --script res://tests/test_input.gd
godot --headless --path game --script res://tests/test_inspection.gd
godot --headless --path game --script res://tests/test_serum.gd
godot --headless --path game --script res://tests/test_roller.gd
godot --headless --path game --script res://tests/test_jelly.gd
godot --headless --path game --script res://tests/test_clay.gd
godot --headless --path game --script res://tests/test_menu.gd
godot --headless --path game --script res://tests/test_sound.gd
godot --headless --path game --script res://tests/test_brow_lash.gd
godot --headless --path game --script res://tests/test_wax.gd
godot --headless --path game --script res://tests/test_language.gd
godot --headless --path game --script res://tests/test_mirror.gd
godot --headless --path game --script res://tests/test_touch.gd
godot --headless --path game --script res://tests/test_makeup.gd
godot --headless --path game --script res://tests/test_hair.gd
godot --headless --path game --script res://tests/test_blemish.gd
```

Dışa aktarılan oyunu gerçek fare olaylarıyla baştan sona oynatıp kare hızını ölçmek için (`<klasör>` ekran görüntülerinin yeridir):

```
Atelier.exe -- --tour=<klasör>
```

## Dil

Çeviriler `game/scripts/language.gd` içindedir. Koddaki Türkçe metin anahtardır; yeni metnin İngilizcesi oraya yazılır. `test_language.gd` eksik ya da kullanılmayan çeviriyi bildirir.

## Modelleri yeniden üretme

Aletler:

```
blender -b --factory-startup -P blender/build_tools.py -- game/assets blender/aletler.blend
```

Rujun oturduğu dudak haritası portreden çıkarılır:

```
python blender/dudak_haritasi.py
```

Karakter için Blender 5.3 ve CC0 lisanslı [Human Base Meshes](https://www.blender.org/download/demo-files/) paketi gerekir:

```
blender -b --factory-startup -P blender/build_head.py -- --bundle human_base_meshes_bundle.blend --out portre.png
```

Oyundaki yüz kareleri kaşsızdır; kaşın bölgesi şöyle hazırlanır:

```
blender -b blender/karakter.blend --factory-startup -P blender/kassiz_alin.py -- alin.png
python blender/kassiz_birlestir.py alin.png game/assets/textures/yuz_acik.png game/assets/textures/goz_kapali.png
```

Saç açılınca görünen saçsız baş, başın dönüş kareleri, boya maskesi ve saçın yolları (`acilar` boş bir klasördür):

```
blender -b blender/karakter.blend --factory-startup -P blender/sacsiz_bas.py -- bas.png
blender -b blender/karakter.blend --factory-startup -P blender/sacsiz_turu.py -- acilar game/assets/models/bas.glb
python blender/sacsiz_birlestir.py bas.png game/assets/textures/yuz_acik.png game/assets/textures/yuz_sacsiz.png game/assets/textures/sac_maske.png acilar game/assets/textures/bas_tur.png
blender -b blender/karakter.blend --factory-startup -P blender/sac_yollari.py -- game/assets/models/sac_yol.bin blender/sac.blend
```

## Belgeler

- [Oyun tasarım dokümanı](docs/GDD.md)
- [Test raporu](docs/TEST_RAPORU.md)
- [Üçüncü taraf lisansları](docs/LISANSLAR.md)
