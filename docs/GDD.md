# Oyun Tasarım Dokümanı (GDD)

- **Çalışma adı:** Atelier (geçici; referanstaki "studio royale" adı ve logosu kullanılmayacak)
- **Tür:** Rahatlatıcı cilt bakımı / güzellik stüdyosu simülasyonu
- **Platform:** Windows, fare veya kalem/dokunmatik
- **Referans:** instagram.com/reel/DhjRO3uI0FX (studioroyale.co, 21,8 sn)
- **Durum:** Sürüm 1 oynanabiliyor; kaş, kirpik ve İngilizce de eklendi. Ayrıntı: [test raporu](TEST_RAPORU.md)

Etiketler:

- **[V]** videoda doğrudan görülüyor
- **[Ç]** videodan çıkarım
- **[T]** videoda yok, benim tasarım önerim

## 1. Analizin sınırları

- Video, bir tabletin elde çekilmiş görüntüsü. Perspektif eğikliği, siyah tablet kenarı, moiré ve koyu renkli kalem oyuna ait değil. "if i'm not replying…" yazısı da sonradan eklenmiş.
- Kesmeler var ve bazı bölümler hızlandırılmış görünüyor. Süreler bu yüzden yaklaşık.
- Renkler kamera pozlamasından etkilenmiş. Hex değerleri başlangıç noktasıdır.
- **Ses incelenmedi.** Instagram, videonun müziğini "Beyoncé – Diva" olarak gösteriyor. Oyunun kendi sesi duyuluyor mu bilmiyorum. Bölüm 8 tamamen öneridir.
- Üst soldaki simgeler ve #roblox etiketi, oyunun Roblox'ta çalıştığını gösteriyor. Bu simgeler kopyalanmayacak.
- Videoda puan, süre, seviye, kazanma/kaybetme, ana menü, duraklatma veya sonuç ekranı görünmüyor.

## 2. Sahne sahne inceleme

| Zaman | Görülen |
|---|---|
| 0,0–1,9 | Karşıdan yüz, gözler açık ve kırpıyor. Çekim sağa kayınca araç paneli görünüyor: "skin" sekmesi, "jelly" aracı, "rose petal" rengi, "2" seçili. |
| 2,0–2,8 | Burna yakın plan. Sol altta siyah maske kabı; kalem kaba dokunuyor, saydam bir spatula beliriyor. |
| 2,9–3,9 | Spatulayla ıslak, parlak siyah maske sürülüyor. Alan üst üste binen darbelerle doluyor. |
| 4,0–4,5 | Genel plan. Maske burnu kaplıyor, burun delikleri açıkta, gözler kapalı. Geri al simgesi etkinleşmiş. |
| 4,6–6,0 | Panel sağa kaydırılmış: clay, fan, peel, sponge. "Hand fan" açıklaması okunuyor. |
| 6,1–9,2 | Yuvarlak yelpaze maskenin üzerinde hızla sallanıyor. Parlama kayboluyor, maske mat ve çizgili hale geliyor. |
| 9,4–10,9 | Cımbız maskeyi sağ üst kenardan tutuyor. Maske yırtık kenarla katlanarak soyuluyor. |
| 11,0–12,9 | Katlanan arka yüzde beyaz noktalar (gözenek tıkaçları) görünüyor. Yanakta birkaç küçük kalıntı kalıyor. |
| 13,0–13,8 | Maske bütün halde kopuyor, cımbızla aşağı taşınıp ekranın altına iniyor. Kalıntılar yok oluyor. |
| 13,9–17,0 | İnceleme ekranı: arka plan kararıyor, maske metal tepside. Yuvarlak büyüteç kalemi izliyor. "106 pores clear". |
| 17,1–19,1 | Damlalıkla yanağa ve ağız kenarına dört saydam damla bırakılıyor. Boyutları farklı. |
| 19,2–21,8 | Açık yeşil taşlı yüz rulosu yanakta geziyor. Etrafında ciltte gölgeli bir çöküntü oluşuyor, temas ettiği damlalar kayboluyor. |

## 3. Çekirdek döngü

1. Araç seç, gerekirse kaba batır. **[V]**
2. Maskeyi sür. **[V]**
3. Yelpazeyle kurut. **[V]**
4. Cımbızla soy. **[V]**
5. Tepside büyüteçle incele. **[V]**
6. Serum damlat, ruloyla yedir. **[V]**
7. Başka bölge veya maskeyle tekrarla, ya da bakımı bitir. **[T]**

Oyunun hissi, her hareketin anında ve dokunsal bir karşılık vermesine dayanıyor. Zorluk veya ceza yok.

## 4. Mekanikler

### 4.1 Kömür maskesi (charcoal)
- Kaptan ürün alınır; spatula ucu saydamdır, altındaki maske görünür. **[V]**
- Kalemin yolu boyunca kesintisiz darbe basılır. Islak yüzey neredeyse siyah, keskin beyaz yansımalı, kenarı hafif kabarıktır. **[V]**
- Burun delikleri hiçbir zaman kaplanmaz. **[V]** Gözler ve dudak da korunur. **[T]**
- Referansta maske kenarı piksel piksel görünüyor. Bunu teknik bir sınır sayıyorum; kenarlar yumuşak yapılacak. **[Ç]**

### 4.2 Yelpaze (fan)
- Referans açıklama: hava kenarlardan girer, parlama kaybolunca maske hazırdır. **[V]**
- Kuruma kenardan merkeze ilerler. Hızı yelpazenin hareketine ve yakınlığına bağlıdır. **[Ç]**
- Videodaki salınım yaklaşık 0,4 sn periyotlu ve hareket bulanıklığı var. **[V]**
- Hedef: burun maskesi için 3–5 sn sallama. **[T]**
- Islak → kuru: yansıma söner, yüzey matlaşır, ince fırça izleri belirir. **[V]**

### 4.3 Soyma (peel)
- Kuru maskenin kenarından cımbızla tutulup çekilir. **[V]**
- Çekme yönüne dik bir katlanma çizgisi ilerler. Kalkan parça bu çizgide ters döner, kıvrımda ince parlak bir hat oluşur. **[V]**
- Ön kenar düzensiz yırtılır. Arka yüz koyu gri, beyaz noktalıdır. **[V]**
- Yaklaşık %85 ayrılınca maske bütünüyle kopar ve cımbıza asılı kalır. **[T]**
- Bırakılınca aşağı iner ve inceleme ekranı açılır. **[Ç]**
- Islakken soymaya çalışmak maskeyi biraz sündürür ama koparmaz; "henüz kurumadı" geri bildirimi verilir. **[T]**

### 4.4 Tepsi ve büyüteç
- Arka plan kararır, fırçalanmış metal tepsi gelir. Maskenin şekli oyuncunun sürdüğü şekildir. **[V]**
- Beyaz çerçeveli mercek kalemi izler; içindeki tıkaçlar krem renkli, hacimli tanecikler olarak büyür. **[V]**
- Alt metin: temizlenen gözenek sayısı ve çıkış yönergesi. Merceğin dışına dokununca ekran kapanır. **[V]**
- Sayı sabit değildir: kaplanan alandaki gözeneklerden hesaplanır. Temizlenen gözenek yeniden sayılmaz. **[Ç]**

### 4.5 Serum damlalığı
- Her dokunuş, altındaki cildi hafif büyüten, parlak noktalı ve gölgeli saydam bir damla bırakır. **[V]**
- Damla boyutu basma süresine bağlıdır: 2,6–7,2 mm yarıçap. **[T]**
- Değen damlalar hacmi koruyarak birleşir; maskenin, gözün, dudağın ve burun deliğinin üstüne damlatılamaz. **[T]**

### 4.6 Yüz rulosu
- Rulo yolu izler; taş kendi ekseninde döner. **[Ç]**
- Cilt temas noktasında yumuşakça çöker, sonra geri gelir. **[V]**
- Değdiği damlalar emilir **[V]** ve geride kısa süreli (en çok 14 sn) nemli parlaklık kalır **[T]**.

### 4.7 Panelde görünen ama kullanılmayan araçlar
Videoda yalnızca adları ve simgeleri var; davranışları öneridir. **[T]**

| Araç | Davranış |
|---|---|
| jelly | Yarı saydam renkli maske. Aynı kuruma/soyma sistemi, daha esnek soyma. Renkler: rose petal, blue iris, honey…, matcha cream, pearl milk, strawberry…, taçlı bir renk |
| clay | Fırçayla sürülen mat kil. Kuruyunca açılır ve çatlar, süngerle silinir |
| sponge | Kili birkaç geçişte siler (kuru kil daha zor çıkar). Islak kömür ve jöleyi, serum damlalarını da alır; kurumuş kömür ve jöle silinmez, soyulur |

"1 2 3 4" seçicisinin işlevi videodan anlaşılmıyor. Fırça boyutu olarak uygulanacak. **[T]**

### 4.8 Alt araç çubuğu
Soldan sağa: geri al, yinele, güneş, çift ok, yüz; ayrı düğmede göz. **[V]** Videoda hiçbiri kullanılmıyor, yalnızca simgelerin durumu değişiyor.

| Simge | Uygulanacak işlev |
|---|---|
| Geri al / yinele | Son 20 işlem **[Ç]** |
| Güneş | Işık seçimi: gündüz, sıcak, stüdyo **[T]** |
| Çift ok | Simetri; darbeyi yüzün diğer yarısına yansıtır **[T]** |
| Yüz | Genel plana dön **[T]** |
| Göz | Gözleri aç/kapat. Simge, basınca olacak durumu gösterir **[Ç]** |

### 4.9 Karakterin canlılığı
- Gözler açıkken düzensiz aralıklarla kırpar. **[V]**
- Bakım sırasında gözler kapalı kalır. **[V]**
- Çok hafif nefes hareketi. **[T]**

## 5. Kamera ve kontroller

- Kamera hep karşıdan bakar, dönmez; yüz bakımı sırasında yakınlaşır. **[V]**
- Kalem, imlecin yaptığı işi yapıyor; oyunda el veya kalem gösterilmez, yalnızca alet görünür. **[Ç]**

| Girdi | İşlev |
|---|---|
| Sol tuş / kalem / dokunma | Aleti kullan |
| Tekerlek / iki parmak | Yakınlaş (1x–4x), imlece doğru |
| Orta veya sağ tuş sürükleme | Kaydır |
| Ctrl+Z / Ctrl+Y | Geri al / yinele |
| Esc | Duraklat |

## 6. Görsel tasarım

**Yön:** Sessiz, temiz, pahalı duran bir stüdyo. Yarı gerçekçi, hafif boyama hissi veren bir yüz; kırık beyaz, yumuşak gölgeli arayüz.

| Öğe | Örneklenen renk |
|---|---|
| Arka plan | `#CBC7C3` – `#D7D7D7` |
| Panel yüzeyi | `#B7AFA7` (gerçekte daha açık; hedef `#E6E0DA`) |
| Alın / yanak | `#DDB295` / `#F2B79D` |
| Dudak | `#CE7775` |
| Maske | `#1E1716` |
| Tepsi | `#B3B6B4` |

**Karakter [V]:** Yeşil gözler, kalın koyu kaşlar, kısa dalgalı kestane saç, iki gümüş saç tokası, burun ve yanakta küçük lekeler, koyu gri üst. Özgün bir yüz modellenecek: aynı sanat yönü ve ışık, farklı kişi.

**Işık [V]:** Önden geniş yumuşak ışık; alın, burun sırtı ve burun ucunda parlama, yüz kenarlarında koyulaşma.

## 7. Arayüz

Yatay 16:9, 1920×1080 temel çözünürlük. Yüz ortada, panel sağda. **[Ç]**

- **Sol üst:** karakter kartı: küçük portre, ad ve mod ("ella / freestyle"). **[V]** Bizde farklı bir ad kullanılacak.
- **Sağ panel [V]:** logo, üç nokta menüsü; sekmeler: lashes, brows, skin, complexion, cheeks, eyes, lips; oklarla kayan, oyuk yuvalara yerleşmiş aletler; altında renkler ve 1–4 seçicisi ya da alet açıklaması; en altta yuvarlak ayna.
- **Alt:** yarı saydam krem araç çubuğu ve göz düğmesi. **[V]**
- **Yazı:** ince, geniş, geometrik, küçük harfli. **[V]** Açık lisanslı bir karşılığı seçilecek.
- **Eklenecek ekranlar [T]:** ana menü, duraklatma, ayarlar, yeniden başlatma onayı, sonuç.
- **Dil [T]:** Türkçe varsayılan, İngilizce seçenek. Ayarlardan değişir, bakım sürerken de anında uygulanır ve kaydedilir.

**Sonuç ekranı [T]:** Referansta kazanma/kaybetme olmadığı için ceza eklenmeyecek. "Bakımı bitir" önce/sonra karşılaştırması, temizlenen gözenek sayısı ve tamamlanan adımları gösterir.

## 8. Ses (tamamı öneri)

Özgün sentezlenecek: kaba batırma, ıslak sürme, yelpaze esintisi, hıza bağlı soyma çıtırtısı, kopma, tepsiye metal temas, damla, rulo yuvarlanması, düğme sesleri, sakin ortam müziği. Referans müzik kullanılmayacak.

**Uygulanan:** 6 harekete bağlı döngü (sürme, kıl fırça, yelpaze, soyma, sünger, rulo), 10 tek seferlik ses ve 40 saniyelik ortam döngüsü. Döngülerin düzeyi ve perdesi hareket hızını izler. Hepsi `audio/build_sounds.py` ile üretilir. Efekt ve ortam düzeyi ayarlardan ayrı ayrı değişir.

## 9. Teknik tasarım

**Donanım:** Intel Core Ultra 7 155H, tümleşik Intel Arc, 16 GB RAM. **Hedef:** 1080p'de 60 FPS, 1 GB altında bellek.

**Motor:** Godot 4.8 (standart, .NET'siz). Yerleşik Blender 5.3.1: `D:\tools\blender`.

### Yüzün yapımı
Referansta yüz hep karşıdan görünüyor ve ışığı değişmiyor. Bu yüzden:

1. Özgün baş Blender'da modellenir; saç, kirpik ve cilt ayrıntısı burada yüksek kalitede hazırlanır.
2. Işıklı görünüm, açık ve kapalı göz halleriyle Cycles'ta dokulara işlenir.
3. Oyuna bu dokuları taşıyan hafif bir GLB yüz kabartması gider. Normal ve bölge haritaları maske, damla ve rulonun ışığa doğru tepki vermesini sağlar.

Böylece tümleşik grafikte gerçek zamanlı saç ve cilt hesaplamadan referans kalitesine yaklaşılır. Bedeli: kamera yüzün çevresinde dönemez; referansta da dönmüyor. Yalnız saç bölümünde baş döner; orada on iki açıdan işlenmiş kareler 3B başa giydirilir ([Saç](#saç-t)).

### Sistemler
| Sistem | Yöntem |
|---|---|
| Maske | İşlemcide 192² ızgara: kalınlık, kuruluk ve jöle için hücre başına renk. Yüzde aynı anda tek ürün türü bulunur. Bikübik örnekleme kenarı pürüzsüz tutar. Geri alma için son 20 kopya saklanır |
| Islak/kuru görünüm | Yüz gölgelendiricisi; kalınlıktan normal, ıslaklıktan parlaklık |
| Soyma | Maske şeklinden üretilen ağ, ilerleyen katlanma çizgisi, ayrı arka yüz dokusu |
| Gözenekler | Yüz üzerinde sabit tohumlu noktalar; kaplama ve soymaya göre sayılır |
| Damla / rulo | Yüz gölgelendiricisinde altındaki cildi büyüten damlalar (en çok 32); rulo çevresinde yerel doku kaydırma |

### Blender modelleri
Baş ve saç, tokalar, maske kabı, spatula, jöle spatulası, kil fırçası, yelpaze, cımbız, sünger, damlalık, rulo, tepsi, büyüteç çerçevesi, ayna, ağda çubuğu, bez bant, ağda kabı, beyaz kalem, kaş makası.

### Klasörler
```
D:\kuafor
├─ docs/      GDD, test raporu, lisanslar
├─ blender/   .blend kaynakları ve dışa aktarma betikleri
├─ game/      Godot projesi (assets, scenes, scripts, shaders, audio)
├─ build/     Windows .exe
└─ README.md
```

## 10. Gerekli indirmeler

| Dosya | Kaynak | Boyut | Lisans |
|---|---|---|---|
| Godot 4.8 Windows | github.com/godotengine/godot | 70 MB | MIT |
| Godot 4.8 dışa aktarma şablonları (.exe için) | aynı | 1,35 GB | MIT |
| Human Base Meshes v1.4.1 (baş için başlangıç ağı) | mirror.blender.org | yaklaşık 50 MB | CC0 |

C: sürücüsünde yaklaşık 23 GB, D: sürücüsünde 527 GB boş yer var. Araçlar D:'ye kurulacak.

## 11. Kapsam

**Sürüm 1**
- "Skin" sekmesinin 8 aleti: charcoal, jelly, clay, fan, peel, sponge, damlalık, rulo
- Tepsi incelemesi, alt araç çubuğu, ayna
- Tüm menüler, sesler, tek karakter

- Kaş ve kirpik sekmeleri (aşağıda)

**Sürüm 2**
- Ten, yanak, göz ve dudak sekmeleri, müşteriler (aşağıda "Makyaj")

### Kaş ve kirpik aşamaları [T]

Videoda bu iki sekmenin yalnızca adı var; oynanışları bu projenin kendi tasarımıdır.

**Kaş:** İki kaş toplam 1280 kaş teli ve çevrelerinde 104 dağınık tüyden oluşur; hepsi ayrı ayrı işlenir, kaşın içi de serbesttir. Yüz resminde kaş yoktur, teller oyunda çizilir.

- **Fırça:** Teller sürülen yöne yatar; yukarı taranınca uzun olanlar belli olur.
- **Beyaz kalem:** Hazır çizgi yoktur, biçimi oyuncu çizer. Uçlar birleşince içi ağdadan korunur. Çizgi tek düğmeyle silinir, bakım bitince kaybolur.
- **Kaş makası:** Ağza gelen teller parlar ve oradan kesilir; basılı tutulunca kesmeyi sürdürür. Kesilen uç düşer, dipte en az %12 kalır.
- **İp:** Bükülü pamuk ip iki uçtan gerilidir; kaşın eğimine kendisi uyar. Üstünden geçtiği 1,5 cm genişlikteki sırayı kökünden alır. Beyaz kalemle çevrilen yere dokunmaz.
- **Cımbız:** Ucundaki tel parlar. Tutulan tel gerilir, çıkma yönünde daha kısa çekişte kopar, yerinde 9 saniyede sönen bir pembelik kalır.

**Kirpik:** Göz pedi → boy seçimi (8, 10, 12, 14 mm) → tutkal (bir batırma 8 demet) → her gözde 15 yer → yelpazeyle kurutma → tarama → pedleri çıkarma → gözleri açma. Tutkal yaşken ya da ped takılıyken gözler açılmaz. Kirpikler göz kapağını izler: kapalıyken aşağı, açıkken yukarı kıvrılır.

**Ağda:** Tüylerin çoğunu bir seferde alan ikinci yol; cımbızın yerine geçmez, ondan önce gelir.

1. **Sür:** Çubuk ılık ağda kabına batırılır, alınacak tüylerin üstüne sürülür. Bir daldırma 26 cm yola yeter. Beyaz kalemle çevrilen yere ağda bulaşmaz; çizgi yoksa kaşın kendi telleri de çıkar.
2. **Bastır:** 4 × 1,3 cm bez bant ağdanın üstüne konur, kaşın eğimine kendisi uyar. Gezdirerek bastırınca yapışır; yapıştıkça ağda bezden görünür.
3. **Çek:** Bant çekildiği yöne göre karşı ucundan kalkar, geriye katlanır; arkasında ağda ve çıkan tüyler görünür. Yavaş çekişte (4,5 cm/sn altı) her üç tüyden biri kalabilir. Yarıda bırakılan bant kalktığı yerde durur, ucundan yeniden tutulur.

Bant çıkınca ciltte 11 saniyede sönen hafif bir pembelik kalır. Tüylerin önce taranması gerekmez. Ağda ya da bant yüzdeyken o tüylere cımbız değmez, sekme de değişmez; bakım bitirilirse kalan ağda temizlenir. Her sürme, bant koyma ve çekiş tek adımda geri alınır.

### Makyaj

İkinci referans video (aynı oyunun makyaj bölümü, 36,7 sn) bu sekmeleri gösteriyor.

| Sekme | Videoda görülen **[V]** | Bizdeki karşılığı |
|---|---|---|
| ten | Ton seçimi, sheer / medium / full örtme, bitiş; yüze sarımsı noktalar, yumuşak fırçayla yedirme, çillerin kapanması | 6 ton, 3 örtme, 3 bitiş. Nokta yalnız fırça üstünden geçince yedirilir; bir nokta sınırlı bir alanı örter **[T]** |
| yanak | Kırmızı sıvı allık noktaları, beyaz damla sünger | 6 renk, aynı sistem. Bizim ekimiz **[T]**: 4 kontür (krem çizgi, damla süngerle gölgeye döner) ve 4 aydınlatıcı (ışığın vurduğu yerde parlar) |
| göz | Kapağa far, dış köşeye koyu ton, geçiş fırçası, maskara | 20 renk; 7'si sedefli. Üst üste koyulaşır; 8 renk simli eyeliner kirpik dibini izler, yukarı çıktıkça kalınlaşır, dış köşeden kuyruk uzar **[T]**; geçiş fırçası komşu renkleri karıştırır; maskara her gözde 26 kirpiği ayrı ayrı uzatır |
| dudak | Ruj, renkli parlatıcılar, dağıtma fırçası, kenarı temizleyen çubuk | 6 ruj, 6 parlatıcı. Ruj kenardan taşabilir; çubuk yalnız dudağın dışını siler |

- Makyaj cildin ışığını ve dokusunu değiştirmez, rengini değiştirir. Göz açılınca kapağın boyası kapakla birlikte toplanır.
- Maske ve serum makyajlı cilde sürülmez; nemli sünger makyajı siler. Islak serumun ya da maskenin üstüne makyaj yapılmaz. **[T]**
- **Müşteri:** Videonun başında adı ve isteği, sonunda yorumu, kullanılan renkler ve "photograph / next client" düğmeleri var **[V]**. Bizde on iki müşteri kendi metinleriyle gelir; istek zorunlu değildir, yalnız yorumu değiştirir. Fotoğraf Resimler/Atelier klasörüne kaydedilir (Android'de henüz denenmedi), tarayıcıda indirilir.
- Videodaki dudak kalemi, kirpik tarağı ve taçlı (ödüllü) renkler alınmadı. **[T]**

### Sivilce [T]

Videolarda yok; oyuncu isteğiyle eklendi. Sivilceler bakım başlayınca müşteriyle gelir; menüdeki onaylı yüz değişmez. Her müşteride 3-5, bunun için gelen Melis'te 9 sivilce, hepsinin burnunda 46 küçük tıkalı gözenek vardır.

- **Sivilce aleti:** Çelik halka sivilcenin üstüne oturur. Basılı tutunca içi yavaşça çıkar (0,75-1,35 sn); erken bırakılırsa geri çekilir, halka uzağa kayarsa iş durur. Büyükler iki kez sıkılır. Alet seçilince kamera yaklaşır, iş bitince sıradakine geçer.
- **Burun:** Halka bastırılarak gezdirilir; altındaki gözenekler birer birer boşalır.
- **Pamuklu çubuk** ya da nemli sünger çıkanı siler. Kızarıklık silindikten sonra yavaşça söner; yedirilen serum hemen alır.
- Maskenin ya da makyajın altındaki sivilce sıkılmaz. Fondöten sivilceyi örtme düzeyi kadar kapatır.

### Saç [T]

Videolarda yok; oyuncu isteğiyle eklendi. Cilt ve makyaj sırasında saç iki tokayla arkada durur. Saç sekmesi açılınca tokalar çıkar, saç dökülür; kamera uçlar ve topuz sığsın diye biraz uzaklaşır.

| Alet | Ne yapar |
|---|---|
| Saç makası | Kısa (çene), orta (omuz), uzun (göğüs) |
| Boya fırçası | 14 renk; tutam tutam, yalnız uçlara ya da tek düğmeyle bütün saça |
| Saç fırçası | Kabaran telleri yatırır, bukleyi yumuşak dalgaya açar |
| Düzleştirme başlığı | Sıcak havayla teli gerer; düz ve parlak |
| Dalga başlığı | Kalın silindir, geniş dalga |
| Bukle başlığı | İnce silindir, sıkı lüle |
| Topuz lastiği | Yukarı sürükleyince saç tepede toplanır, %90'ı toplanınca lastik takılır; aşağı sürükleyince çözülür |

- Üç başlık tek bir şekillendiricinindir. Aletin biçimi bu projeye özgüdür; gerçek bir markanın tasarımı ya da adı kullanılmaz.
- Saç 560 tutamdır, her tutamın sekiz parçası ayrı ayrı şekillenir: yalnız uçlar kıvrılabilir, bir yan düz bir yan dalgalı kalabilir. Bilgisayarda 15.120, telefonda ve tarayıcıda 6.720 tel çizilir.
- **Doğal görünüm:** Üst kat kökten kalkık durur ve daha kısa kesilmiştir; hacim ve katlar buradan gelir. Hiçbir tel komşusuna tam koşut uzanmaz, aralarda uçuşan ince teller vardır, her tutamın tonu biraz başkadır. Dağınık ışık parıltıya ağır basar: tek parça parlak şerit saçı yağlı gösteriyordu.
- **360 derece dönüş:** Boşluğu ya da yüzü sürükleyince, düğmelerle ya da sol / sağ okla model döner; bırakınca yavaşlar. Önden bakışta onaylı portre durur. Dönünce yerini, 30 derecede bir işlenmiş on iki karenin giydirildiği 3B baş alır; yüzdeki makyaj, kaş ve kirpik ona da taşınır. Arkadaki saça dönerek ulaşılır.
- Boyanan saç, cilt ve makyaj bölümlerindeki tokalı hâlinde de aynı renkte görünür.
- Topuz bağlıyken şekillendirici çalışmaz. Topuz öbür sekmelerde de durur; açık saç, bakım aletlerine yer açmak için yeniden tokalanır.
- Saç yapıldıysa sonuç karesi genişler, bütün saçı gösterir.

### Ayna

Videoda panelin altında yuvarlak bir ayna görünüyor **[V]**; ne yaptığı görünmüyor. Bizde yüzün tamamını sağı solu ters, canlı gösterir; yakın planda da genel görünümü verir. Tıklayınca büyür, yeniden tıklayınca ya da alet değişince küçülür. **[T]**

## 12. Kabul ölçütleri

- Bölüm 2'deki tüm akış (sürme → kurutma → soyma → tepsi → serum → rulo) kesintisiz oynanıyor.
- Aynı kadrajdaki oyun görüntüsü, her sahne için referans kareyle yan yana karşılaştırılmış.
- Hızlı fare hareketinde maske darbesinde boşluk oluşmuyor.
- Islak maske kopmuyor; soyulan şekil tepsidekiyle aynı.
- Geri al/yinele her alette doğru çalışıyor.
- 1080p'de en yoğun sahnede 60 FPS ölçülmüş.
- Dışa aktarılan .exe, Godot düzenleyicisi olmadan açılıp baştan sona oynanmış.

## 13. Riskler

| Risk | Önlem |
|---|---|
| **Yüzün kalitesi.** Referanstaki portre seviyesini modellemek projenin en zor kısmı | İlk iş olarak yüz yapılır ve oyuna geçmeden onaya sunulur |
| Soymanın inandırıcılığı | Yüzden bağımsız küçük bir deneme sahnesinde önce çözülür |
| Tümleşik grafikte performans | Dokuya işlenmiş ışık, tek ana gölgelendirici, her aşamada ölçüm |
| Benzerlik ve telif | Özgün yüz, ad, logo, metin, simge ve ses |
