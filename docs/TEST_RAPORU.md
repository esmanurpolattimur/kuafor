# Test raporu

**Tarih:** 30 Aralık 2026 · **Sürüm:** 0.1.0 · **Bilgisayar:** Core Ultra 7 155H, tümleşik Intel Arc, 16 GB RAM, 2880×1920 ekran (120 Hz), pille çalışırken ve "Dengeli" güç planında

## Sonuç

- 19 otomatik testteki 628 denetimin hepsi geçti (son çalıştırma 2 Ocak 2027).
- `Atelier.exe` menüden sonuç ekranına ve çıkışa kadar, görünür ekranda iki kez hatasız oynandı.
- 1920×1080 pencerede her aşamada karelerin %99'u 7,1 ms ya da daha kısa sürdü (60 FPS için sınır 16,7 ms).
- 2880×1920 tam ekranda karelerin %99'u iki aşama dışında 16,7 ms'nin altında kaldı: geniş maske sürme (20,5 ms) ve jöle soyma (18,8 ms).
- Denetimde eksik çıkan yuvarlak ayna sonradan eklendi (aşağıda "Ayna").

## Kabul ölçütleri

| Ölçüt | Durum | Dayanak |
|---|---|---|
| Sürme → kurutma → soyma → tepsi → serum → rulo kesintisiz | Geçti | `.exe` turu |
| Hızlı fare hareketinde darbede boşluk yok | Geçti | test_treatment |
| Islak maske kopmuyor, tepsideki şekil aynı | Geçti | test_treatment, test_inspection |
| Geri al / yinele | Geçti | aletlerin kendi testleri |
| 1080p'de en yoğun sahnede 60 FPS | Geçti | aşağıdaki tablo |
| `.exe` düzenleyicisiz baştan sona oynanıyor | Geçti | görünür ekranda iki tur |
| Referans kareyle yan yana karşılaştırma | Bu denetimde yapılmadı | – |
| Yuvarlak ayna (kapsam) | Geçti | test_mirror, `.exe` turu |

## Kare hızı

Dikey eşitleme ve kare sınırı kapalıyken, gerçek fare olaylarıyla oynanan turda ölçüldü. İlk dört sütun görünür ekrandan, son ikisi düzeltilmiş ölçüm aracıyla ekranda görünmeyen bir masaüstünden. Görünmeyen masaüstü daha hızlı sonuç verir; oyuncunun göreceği hız ilk dört sütundur.

| Aşama | 1080p ort. FPS | 1080p en yavaş %1 (ms) | Tam ekran ort. FPS | Tam ekran en yavaş %1 (ms) | Görünmeyen, tam ekran ort. FPS | Görünmeyen, en uzun kare (ms) |
|---|---|---|---|---|---|---|
| bekleme | 266 | 5,2 | 129 | 10,3 | 302 | 4,2 |
| burun sürme | 241 | 5,2 | 124 | 9,9 | 272 | 5,5 |
| burun kurutma | 250 | 5,4 | 122 | 10,1 | 271 | 11,0 |
| burun soyma | – | 7,1 | – | 13,6 | 163 | 8,6 |
| burun tepsi | 243 | 5,1 | 92 | 13,2 | 167 | 7,2 |
| geniş sürme | 331 | 4,4 | 47 | 20,5 | 266 | 5,7 |
| geniş kurutma | 330 | 4,5 | 52 | 15,3 | 266 | 15,9 |
| geniş soyma | – | 5,9 | – | 14,6 | 159 | 11,8 |
| geniş tepsi | 241 | 5,2 | 93 | 12,8 | 169 | 6,7 |
| jöle sürme | 323 | 5,2 | 119 | 11,4 | 259 | 7,5 |
| jöle kurutma | 332 | 4,5 | 124 | 10,0 | 257 | 15,4 |
| jöle soyma | – | 5,9 | – | 18,8 | 152 | 9,6 |
| jöle tepsi | 231 | 5,3 | 88 | 13,6 | 159 | 7,0 |
| kil sürme | 303 | 4,8 | 119 | 10,6 | 245 | 7,3 |
| kil kurutma | 306 | 4,9 | 119 | 10,8 | 236 | 17,7 |
| kil silme | – | 5,0 | – | 11,1 | 243 | 7,4 |
| serum (yakın) | – | 5,4 | – | 12,2 | 203 | 11,9 |
| rulo (yakın) | – | 6,7 | – | 13,7 | 177 | 9,0 |
| 32 damla | 176 | 6,9 | 102 | 12,4 | 188 | 6,7 |
| kaş tarama | 204 | 7,0 | 96 | 12,3 | 156 | 9,6 |
| kaş alma | – | 5,6 | – | 15,2 | 137 | 11,1 |
| kirpik takma | 243 | 5,5 | 91 | 13,1 | 145 | 9,7 |
| kirpik kurutma | 241 | 5,9 | 91 | 13,2 | 147 | 10,4 |
| sonuç ekranı | 299 | 4,5 | 120 | 9,5 | 219 | 7,5 |

**"–" neden var:** Ölçüm aracı bu aşamalarda ekran görüntüsünü kaydetme süresini de ortalamaya katıyordu. Bu ortalamalar geçersiz sayıldı. Araç düzeltildi ama görünür ekrandaki ölçüm yinelenmedi. "En yavaş %1" değerleri birkaç uzun kareden etkilenmez.

**Tam ekranda geniş maske:** Sürme 47, kurutma 52 FPS ortalamada kaldı. Aynı iş görünmeyen masaüstünde 266 FPS verdi ve hemen sonraki aşamalar yeniden hızlandı. Nedeni belirlenmedi; pil gücü sınırı ya da o sırada çalışan başka bir program olabilir. Fişe takılıyken yeniden ölçülmeli. Yavaşlık hissedilirse ayarlardan görüntü kalitesi "orta" seçilebilir.

**Bellek:** En yüksek RAM kullanımı 1,6 GB (2880×1920 tam ekran, test aracı dahil), ekran belleği 1080p'de 326 MB, tam ekranda 499 MB. Art arda 11 bakım açılıp kapatıldığında nesne sayısı ve bellek artmadı.

## Ayna

Yukarıdaki tablo ayna eklenmeden önce ölçüldü. Aynalı sürüm yalnızca görünmeyen masaüstünde, 2880×1920'de ölçüldü: 24 aşamanın hiçbirinde 33 ms'yi aşan kare yok. Görünür ekranda yeniden ölçülmedi.

İlk denemede ayna, ana görüntüden farklı kenar yumuşatma kullandığı için boş önbellekle açılan oyun ilk maskede 3,6 saniye donuyordu. Ayar ortak yapıldıktan sonra aynı denemede donma olmadı.

## Ağda

Son eklenen aşama. test_wax 32 denetimle sürmeyi, bandı, hızlı ve yavaş çekişi, geri almayı ve kaşın korunmasını sınıyor; bütün taşan tüyler beş bantla alınabiliyor. `.exe` görünmeyen masaüstünde 2880×1920'de baştan sona oynandı: ölçülen 26 aşamanın hiçbirinde 33 ms'yi aşan kare yok; ağda sürme ortalama 118, bant 109 FPS. Görünür ekranda ölçülmedi.

## Tel tel kaş, beyaz kalem, makas (1 Ocak 2027)

Kaş yüz resminden çıkarıldı, 1384 ayrı telle yeniden kuruldu. test_brow_lash 68, test_wax 37 denetimle bunları sınıyor: kaşın her yerinden seçilen 154 telin 154'ü de tek tek alınabiliyor, 104 dağınık tüyün hepsi temizlenebiliyor.

`.exe` görünmeyen masaüstünde 2880×1920'de baştan sona oynandı, sonuç başarılı. Ortalama FPS: tarama 106, kalem 102, makas 96, ağda 98, bant 89, cımbız 82. Ölçülen 28 aşamadaki karelerden biri 33 ms'yi aştı (yüz rulosunda tek kare, 44,7 ms). Görünür ekranda ölçülmedi.

## Web ve dokunmatik (1 Ocak 2027)

- `test_touch.gd`: beş ekran biçiminde (telefon, kısa telefon, dik ve yatay tablet, bilgisayar) panelin, düğmelerin ve sonuç kartının sığması; tek parmakla sürme, iki parmakla yakınlaştırma, cımbız ve makasla nişan alma. 65 denetim, hepsi geçti. Bütün testler: 16 betik, 443 denetim.
- Bilgisayarın ve tarayıcının çizicisi 15 sahnede yan yana karşılaştırıldı. Kaş, kil, göz pedi, ağda ve bant tarayıcıda koyu çıkıyordu; düzeltmeden sonra gözle görülür fark kalmadı.
- Web çıktısı Chromium'da 390×844, 820×1180 ve 1180×820 boyutlarında açıldı. Oyun 390×844'te yapay dokunma olaylarıyla oynandı: başlatma, kaba batırma, maske sürme, bölüm değiştirme, duraklatma. Konsolda hata yok.
- Denenmeyenler: gerçek telefon ve tablet, Safari, tarayıcıdaki kare hızı ve ses.
- Görüntü çekimlerinden birinde Godot bir kez 3221225477 (erişim ihlali) koduyla kapandı; o sırada iki çizici aynı anda çalışıyordu. Aynı sahnenin sekiz tekrarında yinelenmedi, nedeni bulunamadı.

## Makyaj ve müşteriler (1 Ocak 2027)

- `test_makeup.gd`, 46 denetim: noktaların bırakılması ve yalnız fırçayla yedirilmesi, üç örtme düzeyi, allık, far, geçiş fırçası, maskara, rujun taşması ve çubukla temizlenmesi, parlatıcı, geri alma, süngerle silme, müşteri kartı ve sonuç yorumu.
- Dışa aktarılan `.exe` görünmeyen masaüstünde 1600×900'de menüden çıkışa kadar oynandı: 89 adım, hepsi tamam. Makyaj aşamalarında karelerin %99'u 9,2 ms ya da daha kısa; en uzun kare 21,3 ms. Görünür ekranda ölçülmedi.
- İlk tur üç hata verdi: turun ölçüm için bıraktığı 32 serum damlası fondöteni engelliyordu. Tur düzeltildi; ayrıca yanaktaki serum artık göz ve dudak makyajını engellemiyor.
- Bilgisayarın ve tarayıcının çizicisi makyajlı sahnelerde karşılaştırıldı, gözle görülür fark yok. Web çıktısında 390×844'te ruj sürüldü, konsolda hata yok.
- Denenmeyenler: fotoğraf kaydetme düğmesi yalnız bilgisayarda sınandı (dosya oluştu); tarayıcıda ve Android'de denenmedi.

## Android (1 Ocak 2027)

- `Atelier.apk` (arm64 ve armv7) imzalı; imza doğrulandı (v2, v3). Oyun izin istemiyor.
- Makyajdan önceki sürümün x86 ikizi sanal telefonda açıldı; ana menü ve bakım ekranı Vulkan ile çizildi. Yazıların küçük kaldığı görüldü, ölçü ekran sıklığına bağlandı.
- Son sürüm Android'de açılmadı: sanal telefonun kendisi iki denemede de yanıt vermez oldu. Geri tuşunun davranışı `test_menu.gd` ile sınandı. Gerçek telefonda denenmedi.

## Saç (2 Ocak 2027)

- `test_hair.gd`, 67 denetim: tokaların açılması, fırça, düzleştirme, dalga, bukle, topuz, üç boy, 14 renk, yalnız uçların boyanması, 360 derece dönüş, geri alma.
- `.exe` turu görünmeyen bir masaüstünde, 1600×900'de baştan sona hatasız oynandı (114 denetim). Saç bölümünde ortalama 122–156 FPS ölçüldü, 33 ms'yi aşan kare yok. Görünür ekranda ölçülmedi; orada daha düşük çıkar.
- Turun bulduğu kusur: saçın hemen üstünde başlayan hareket saçı şekillendirmek yerine modeli çeviriyordu. Saçın çevresindeki pay genişletildi.
- Tarayıcıda saç iki tutama çöküyordu: saç yolları dokudan geri okunurken eksi değerler sıfıra kırpılıyordu. Yollar artık düz dosyadan okunuyor; açık saç, dönüş ve boya paneli telefon boyutunda tarayıcıda görüldü.
- Tarayıcıda kare hızı ölçülemedi (gizli panelde kareler kısılıyor). Gerçek telefon, Safari ve Android aygıtında saç bölümü denenmedi.

## Sivilce (2 Ocak 2027)

- test_blemish: yerler, halkanın oturması, erken bırakma, kayma, tek ve çift sıkma, burunda gezdirme, silme, iyileşme, geri alma ve sonuç ekranı.
- `.exe` turu görünmeyen masaüstünde sivilce adımıyla birlikte oynandı. Sivilce bölümünde ortalama 480–554 FPS ölçüldü; görünür ekranda daha düşük çıkar.
- Turda ortaya çıkan eski bir hata düzeltildi: saç, hızlı bilgisayarda daha yavaş şekil alıyordu (aynı hareketle 30 FPS'de tutamların %57'si, 150 FPS'de %32'si dalgalandı). Artık ikisinde de %55–57.
- Gerçek telefonda denenmedi.

## Diğer denetimler

| Denetim | Sonuç |
|---|---|
| GitHub'dan temiz klasöre kurulum | Hatasız açıldı; 13 testin 12'si geçti, kalanı aşağıda düzeltildi |
| Yarım iş işareti, işlevsiz düğme, boş nesne | Yok |
| Lisanslar | Dış bileşen yalnızca CC0 baş ağı ve MIT lisanslı Godot; ücretli eklenti yok |

## Denetimde düzeltilenler

- Tek ipek kirpik takılınca 30 demetin hepsi yeniden kuruluyordu. Artık yalnız değişen demet kuruluyor: 6,9 ms → 0,4 ms. Temiz kopyada düşen denetim buydu.
- Ölçüm turu ekran görüntüsü süresini kare süresine katmıyor, gerçek fareyi yok sayıyor.
- Oyunun kullanmadığı 0,6 MB'lık derinlik dokusu `.exe` dışında bırakıldı.
- Godot'nun lisans metni [LISANSLAR.md](LISANSLAR.md) dosyasına eklendi.

## Otomatik testlerin göremedikleri

- Seslerin kulağa nasıl geldiği dinlenmedi; yalnızca çaldıkları ve patlamadıkları ölçüldü.
- Başka bir bilgisayarda, kalemle ya da gerçek dokunmatik ekranda denenmedi; dokunma yalnızca yapay olaylarla sınandı.

## Yineleme

```
Atelier.exe --audio-driver Dummy -- --tour=<klasör>
Atelier.exe --audio-driver Dummy -- --tour=<klasör> --tour-fullscreen
```
