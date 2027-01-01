class_name Language
extends RefCounted
## Oyunun dilleri. Kodda yazan Türkçe metin çevirinin anahtarıdır; düğme ve yazılar
## Godot'nun kendi çevirisiyle dil değişir değişmez yenilenir. Yeni metin eklenince
## İngilizcesi buraya yazılır; tests/test_language.gd eksik kalanı bulur.

const CODES: PackedStringArray = ["tr", "en"]
const NAMES := ["Türkçe", "English"]

const ENGLISH := {
	# Bölümler ve aletler
	"cilt": "skin",
	"kaş": "brows",
	"kirpik": "lashes",
	"kömür": "charcoal",
	"kömür maskesi": "charcoal mask",
	"Spatulayı kaba batır, sonra ince ve eşit sür. Göz ve dudak çevresi korunur.":
		"Dip the spatula in the bowl, then spread a thin, even layer. The eyes and lips stay protected.",
	"jöle": "jelly",
	"jöle maske": "jelly mask",
	"Rengini seç, kaba batır ve sür. Yarı saydamdır; kuruyunca esneyerek soyulur.":
		"Pick a colour, dip and spread. It is translucent and stretches as it peels once dry.",
	"kil": "clay",
	"kil maskesi": "clay mask",
	"Fırçayı kaba batır ve sür. Kuruyunca rengi açılıp çatlar; soyulmaz, süngerle silinir.":
		"Dip the brush in the bowl and spread. It pales and cracks as it dries. Wipe it off with the sponge; it does not peel.",
	"göz pedi": "eye pad",
	"İki gözün altına birer ped yerleştir. Alt kirpikleri ayırır; işin bitince üstüne dokunup çıkar.":
		"Place a pad under each eye to keep the lower lashes apart. Tap a pad to remove it when you are done.",
	"ipek": "silk",
	"ipek kirpik": "silk lashes",
	"Boyunu seç, demeti tutkala batır ve kirpik dibine yerleştir. Çizgi boyunca sürüklersen sıra sıra yapışır.":
		"Choose a length, dip the cluster in glue and set it at the lash line. Drag along the line to place one after another.",
	"yelpaze": "fan",
	"el yelpazesi": "hand fan",
	"Hava önce kenarlardan girer. Parlaklık kaybolunca maske hazırdır.":
		"The edges dry first. The mask is ready when its shine is gone.",
	"soy": "peel",
	"cımbız": "tweezers",
	"Kuruyan maskeyi kenarından tut ve karşı yöne doğru yavaşça çek.":
		"Grip the dry mask by its edge and pull slowly towards the opposite side.",
	"sünger": "sponge",
	"nemli sünger": "damp sponge",
	"Kili birkaç geçişte siler. Islak maskeyi ve fazla serumu da alır; kuruyan kömür ve jöle soyulur.":
		"Wipes clay away in a few passes. Also lifts wet mask and extra serum. Dry charcoal and jelly need peeling.",
	"serum": "serum",
	"serum damlalığı": "serum dropper",
	"Cilde dokunup saydam bir damla bırak. Basılı tutarsan damla büyür, değen damlalar birleşir.":
		"Touch the skin to leave a clear drop. Hold to make it grow; drops that touch will merge.",
	"fırça": "brush",
	"kaş fırçası": "brow brush",
	"Teller fırçayı sürdüğün yöne yatar. Yukarı tararsan uzun olanlar belli olur.":
		"Hairs lie the way you brush them. Brush upwards and the long ones will show.",
	"kalem": "pencil",
	"beyaz kalem": "white pencil",
	"Kaşın biçimini sen çiz. Uçlarını birleştirirsen çizginin içine ağda bulaşmaz.":
		"Draw the brow shape yourself. Join the ends and wax will not touch the inside.",
	"çizgiyi sil": "erase the line",
	"makas": "scissors",
	"kaş makası": "brow scissors",
	"Parlayan teller kesilir. Telleri yukarı tara, sonra istediğin boydan kısalt.":
		"The glowing hairs get cut. Brush the hairs up, then trim them to the length you like.",
	"kaş cımbızı": "brow tweezers",
	"Cımbızın ucundaki tel parlar. İstediğin teli tut ve çıktığı yöne doğru çek.":
		"The hair at the tip glows. Grip any hair you like and pull the way it grows.",
	"ağda": "wax",
	"ağda çubuğu": "wax stick",
	"Çubuğu ılık ağdaya batır, almak istediğin tüylerin üstüne sür. Beyaz kalemle çevirdiğin yere bulaşmaz.":
		"Dip the stick in warm wax and spread it over the hairs you want gone. It will not touch what you outlined in white.",
	"bant": "strip",
	"ağda bandı": "wax strip",
	"Bandı ağdanın üstüne koy ve gezdirerek bastır. Yapışınca tek hamlede hızla çek.":
		"Lay the strip on the wax and rub it down. Once it sticks, pull it off in one quick move.",
	"rulo": "roller",
	"yüz rulosu": "face roller",
	"Damlaların üstünde yavaşça gezdir. Taş serumu cilde yedirir, geride nemli bir parlaklık bırakır.":
		"Glide it slowly over the drops. The stone works the serum into the skin and leaves a dewy glow.",
	"kirpik fırçası": "lash brush",
	"Tutkal parlaklığını kaybedene kadar gözlerin üstünde salla.": "Wave it over the eyes until the glue loses its shine.",
	"Kuruyan ipek kirpikleri tara; çapraz duran demetler hizaya gelir.": "Brush the dry silk lashes to bring crooked clusters into line.",
	"bir alet seç": "choose a tool",
	"Maskeyi sür, kurut ve soy; ardından serum damlatıp ruloyla yedir.":
		"Spread the mask, dry it and peel it. Then add serum drops and roll them in.",
	"Biçimi beyaz kalemle çiz. Uzun telleri makasla kısalt, çizginin dışındakileri cımbızla ya da ağdayla al.":
		"Draw the shape with the white pencil. Trim long hairs with the scissors, then tweeze or wax what is outside.",
	"Pedleri yerleştir, ipek kirpikleri tak, yelpazeyle kurut ve tara. Sonra gözleri aç.":
		"Place the pads, apply the silk lashes, dry them with the fan and brush. Then open the eyes.",
	# Seçenekler ve düğmeler
	"fırça boyu": "brush size",
	"kirpik boyu (mm)": "lash length (mm)",
	"gül yaprağı": "rose petal",
	"mavi süsen": "blue iris",
	"bal": "honey",
	"matcha": "matcha",
	"inci sütü": "pearl milk",
	"çilek": "strawberry",
	"taç altını": "crown gold",
	"demeti tutkala batır": "dip the cluster in glue",
	"fırçayı batır": "dip the brush",
	"spatulayı batır": "dip the spatula",
	"duraklat (Esc)": "pause (Esc)",
	"önceki aletler": "previous tools",
	"sonraki aletler": "more tools",
	"geri al (Ctrl+Z)": "undo (Ctrl+Z)",
	"yinele (Ctrl+Y)": "redo (Ctrl+Y)",
	"genel plana dön": "reset view",
	"gözleri aç / kapat": "open / close eyes",
	"bakımı bitir": "finish",
	"aynayı büyüt / küçült": "enlarge / shrink the mirror",
	# İpuçları
	"önce tutkalı kurut": "dry the glue first",
	"önce göz pedlerini çıkar": "remove the eye pads first",
	"önce soymayı bitir": "finish peeling first",
	"fırçayı kaba batır": "dip the brush in the bowl",
	"spatulayı kaba batır": "dip the spatula in the bowl",
	"kurutulacak tutkal yok": "there is no glue to dry",
	"kurutulacak maske yok": "there is no mask to dry",
	"yedirmek için önce serum damlat": "add serum drops first, then roll",
	"kuruyan maskeyi cımbızla soy": "peel the dry mask with the tweezers",
	"silinecek bir şey yok": "there is nothing to wipe",
	"taranacak ipek kirpik yok": "there are no silk lashes to brush",
	"kaşların çevresi tertemiz": "the skin around the brows is perfectly clean",
	"kaşı beyaz kalemle çevirirsen içi korunur": "outline the brow in white to protect it",
	"çizgiyi kaşın çevresine çek": "draw the line around the brow",
	"çizgi kapandı, içi ağdadan korunur": "line closed, wax will stay off the inside",
	"pedi kirpiklerin altına yerleştir": "place the pad under the lashes",
	"demeti kirpik dibine yaklaştır": "bring the cluster closer to the lash line",
	"önce göz pedini yerleştir": "place the eye pad first",
	"önce kili süngerle sil": "wipe off the clay first",
	"önce maskeyi soy": "peel the mask first",
	"soyulacak maske yok": "there is no mask to peel",
	"kil soyulmaz, süngerle sil": "clay does not peel, wipe it with the sponge",
	"kalkan ucundan tut": "grip the lifted edge",
	"maskeyi kenarından tut": "grip the mask by its edge",
	"henüz kurumadı": "it is not dry yet",
	"serumu cilde damlat": "drop the serum on the skin",
	"ciltte yeterince serum var": "there is enough serum on the skin",
	"bir kaş telini ucundan tut": "grip a brow hair near its tip",
	"çubuğu ağdaya batır": "dip the stick in the wax",
	"önce ağdayı sür": "spread the wax first",
	"önce ağdayı bantla al": "lift the wax with a strip first",
	"önce bandı çek": "pull off the strip first",
	"bandın üstüne dokun": "touch the strip",
	"bant yapıştı, ucundan hızla çek": "the strip is stuck, grip an end and pull fast",
	"daha hızlı çekersen tüy kalmaz": "pull faster and no hairs will stay",
	# Tepsi
	"%d gözenek temizlendi": "%d pores cleared",
	"1 gözenek temizlendi": "1 pore cleared",
	"bu bölge zaten temiz": "this area was already clean",
	"kapatmak için merceğin dışına dokun": "tap outside the lens to close",
	# Menüler
	"sakin bir güzellik stüdyosu": "a calm little beauty studio",
	"bakıma başla": "start",
	"ayarlar": "settings",
	"çıkış": "quit",
	"parmakta alet mesafesi": "tool gap from finger",
	"yok": "none",
	"yakın": "near",
	"uzak": "far",
	"teli tutmak için parmağını üstünde beklet": "hold your finger still on a hair to grab it",
	"duraklatıldı": "paused",
	"devam et": "resume",
	"yeniden başla": "restart",
	"Bakım baştan başlasın mı?\nBu bakımda yaptıkların silinir.": "Start this session over?\nYour progress in it will be lost.",
	"baştan başla": "start over",
	"ana menü": "main menu",
	"Ana menüye dönülsün mü?\nBu bakımda yaptıkların silinir.": "Return to the main menu?\nYour progress in this session will be lost.",
	"ana menüye dön": "return to main menu",
	"efekt sesi": "effects volume",
	"ortam sesi": "ambience volume",
	"görünüm": "display",
	"pencere": "window",
	"tam ekran": "full screen",
	"görüntü kalitesi": "graphics quality",
	"düşük": "low",
	"orta": "medium",
	"yüksek": "high",
	"dikey eşitleme": "vertical sync",
	"kapalı": "off",
	"açık": "on",
	"kare hızı sınırı": "frame rate limit",
	"sınırsız": "no limit",
	"Bilgisayar ısınıyor ya da pil hızlı bitiyorsa kareyi 60'la sınırla, kaliteyi düşür.":
		"If the computer runs hot or the battery drains fast, limit the frame rate to 60 and lower the quality.",
	"tamam": "done",
	"emin misin?": "are you sure?",
	"vazgeç": "cancel",
	# Sonuç
	"gözenek temizlendi  ·  toplam %d": "pores cleared  ·  out of %d",
	"maske soyuldu": "mask peeled",
	"kil maskesi sürülüp silindi": "clay mask applied and wiped",
	"serum ciltte yedirildi": "serum worked into the skin",
	"taşan kaş tüyleri alındı": "stray brow hairs removed",
	"kaş telleri kısaltıldı": "brow hairs trimmed",
	"%d tel": "%d hairs",
	"ipek kirpik takıldı": "silk lashes applied",
	"%d kez": "%d times",
	"%d demet": "%d clusters",
	"süre  %d dk %02d sn": "time  %d min %02d s",
	"yüzde hâlâ maske var; bakıma dönüp temizleyebilirsin": "there is still mask on the face; you can go back and clean it",
	"Fotoğraftaki koyu noktalar temizlenmemiş gözenekler. Karşılaştırmak için çizgiyi sürükle.":
		"The dark dots in the photo are pores left uncleared. Drag the line to compare.",
	"yeni bakım": "new session",
	"bakıma dön": "back to session",
	"önce": "before",
	"sonra": "after",
	# Makyaj ve müşteriler
	"ten": "base",
	"yanak": "cheeks",
	"göz": "eyes",
	"dudak": "lips",
	"fondöten": "foundation",
	"Tonunu seç ve yüze nokta nokta bırak. Noktalar yedirilene kadar ciltte durur.":
		"Pick your shade and dot it over the face. The dots stay put until you blend them.",
	"yayma": "buff",
	"yayma fırçası": "buffing brush",
	"Noktaların üstünde daireler çiz. Ürünü alır, cilde yedirir; çilleri ve kızarıklığı örter.":
		"Circle over the dots. It picks up the product and works it in, covering freckles and redness.",
	"allık": "blush",
	"sıvı allık": "liquid blush",
	"Elmacık kemiğine üç dört nokta yeter. Sonra damla süngerle yedir.":
		"Three or four dots on the cheekbone are enough. Then blend them with the teardrop sponge.",
	"damla": "puff",
	"damla sünger": "teardrop sponge",
	"Allığı alıp yumuşak bir renge çevirir. Sert kalan kenarları da dağıtır.":
		"Turns the dots into a soft flush and diffuses any hard edges.",
	"far": "shadow",
	"far fırçası": "shadow brush",
	"Rengi göz kapağına sür. Üst üste geçtikçe koyulaşır; dış köşeye daha koyu bir ton ekleyebilirsin.":
		"Sweep colour over the lid. It deepens with every pass; try a darker shade at the outer corner.",
	"geçiş": "blend",
	"geçiş fırçası": "blending brush",
	"Bir rengi ötekine eritir. Her dokunuştan önce temizlenmiş sayılır, renk taşımaz.":
		"Melts one shade into the next. It starts clean on every touch and carries no colour.",
	"maskara": "mascara",
	"Kirpiklerin üstünden uca doğru geç. Her kat biraz daha koyulaştırır ve uzatır.":
		"Brush from the lash line to the tips. Each coat makes the lashes darker and longer.",
	"ruj": "lipstick",
	"Rengini seç ve dudağı doldur. Kenardan taşarsa pamuklu çubukla düzeltirsin.":
		"Pick a colour and fill the lips. If it goes over the edge, tidy it with the cotton swab.",
	"parlatıcı": "gloss",
	"dudak parlatıcısı": "lip gloss",
	"Dudağa ıslak bir parlaklık verir. Rujun üstüne de tek başına da sürülür.":
		"Gives the lips a wet shine, over lipstick or on its own.",
	"çubuk": "swab",
	"pamuklu çubuk": "cotton swab",
	"Taşan rujun üstünden geç, dudak çizgisi temizlenir.": "Run it over any smudges to clean up the lip line.",
	"Fondöteni nokta nokta bırak, yayma fırçasıyla yedir. Çok örtmesini istemiyorsan hafif seç.":
		"Dot on foundation and blend it with the buffing brush. Choose sheer for a lighter veil.",
	"Yanağa birkaç nokta allık bırak, damla süngerle dağıt.":
		"Place a few dots of blush on the cheek and blend with the teardrop sponge.",
	"Kapağa farı sür, renkleri geçiş fırçasıyla erit, maskarayla bitir.":
		"Sweep shadow over the lid, melt the shades with the blending brush and finish with mascara.",
	"Ruj ya da parlatıcı sür, fırçayla dağıt, kenarını pamuklu çubukla temizle.":
		"Apply lipstick or gloss, spread it with the brush and clean the edge with the swab.",
	"dudak fırçası": "lip brush",
	"Ruju dudağa eşit dağıtır, boş kalan yerleri doldurur.": "Spreads lipstick evenly and fills the gaps.",
	"Göz çevresine dökülen farı alır.": "Lifts stray shadow from around the eye.",
	"örtücülük": "coverage",
	"bitiş": "finish",
	"hafif": "sheer",
	"tam": "full",
	"mat": "matte",
	"doğal": "natural",
	"ışıltılı": "dewy",
	"açık soğuk": "light cool",
	"açık sıcak": "light warm",
	"orta soğuk": "medium cool",
	"orta nötr": "medium neutral",
	"orta sıcak": "medium warm",
	"koyu sıcak": "deep warm",
	"gül": "rose",
	"şeftali": "peach",
	"mercan": "coral",
	"erik": "plum",
	"pembe": "pink",
	"tarçın": "cinnamon",
	"ela": "hazel",
	"koyu kahve": "deep brown",
	"bakır": "copper",
	"gül kurusu": "dusty rose",
	"altın": "gold",
	"füme": "smoke",
	"kiraz": "cherry",
	"böğürtlen": "blackberry",
	"ten rengi": "nude",
	"saydam": "clear",
	"başlayalım": "let's begin",
	"başka müşteri": "another client",
	"Kaşlarım derli toplu olsun, göz kapağıma da ela bir gölge isterim.":
		"I'd like tidy brows and a touch of hazel on the lids.",
	"Akşam yemeğe çıkıyorum. Kiraz kırmızısı bir dudak yeter bana.":
		"I'm going out to dinner. Cherry red lips are all I need.",
	"Çillerim biraz yumuşasın, yanaklarımda da gül rengi bir canlılık olsun.":
		"Soften my freckles a little and give my cheeks a rosy glow.",
	"Cildim yorgun. Güzel bir maske yap, kirpiklerim de belli olsun.":
		"My skin is tired. I'd love a good mask, and lashes that stand out.",
	"Göz kapağıma koyu kahve, dudağıma yalnızca bal parlatıcı.":
		"Deep brown on my lids and nothing but honey gloss on my lips.",
	"Bugün canın ne isterse onu yap, sana bırakıyorum.": "Do whatever you feel like today. I'm in your hands.",
	"Tam istediğim gibi olmuş. Bir dahaki sefere yine sana gelirim.": "Exactly what I wanted. I'll be back to see you.",
	"Çok güzel olmuş, bir iki isteğim eksik kalsa da.": "It looks lovely, even if a wish or two was missed.",
	"Ellerine sağlık. İstediğimi bir dahaki sefere deneriz.": "Thank you. Let's try what I asked for next time.",
	"Bunu ben de seçerdim. Aynaya bakmaya doyamıyorum.":
		"I'd have picked this myself. I can't stop looking in the mirror.",
	"Yalnızca oturup dinlenmek de iyi geldi.": "Just sitting here and resting did me good too.",
	"fondöten yedirildi": "foundation blended",
	"allık sürüldü": "blush applied",
	"far sürüldü": "eyeshadow applied",
	"maskara sürüldü": "mascara applied",
	"ruj sürüldü": "lipstick applied",
	"parlatıcı sürüldü": "gloss applied",
	"fotoğrafı kaydet": "save photo",
	"indirildi": "downloaded",
	"Resimler'e kaydedildi": "saved to Pictures",
	"kaydedilemedi": "could not save",
	"önce makyajı nemli süngerle sil": "wipe the makeup off with the damp sponge first",
	"önce serumu ruloyla yedir ya da süngerle sil": "roll the serum in or wipe it off first",
	"noktaları cilde bırak": "place the dots on the skin",
	"önce nokta nokta fondöten bırak": "dot on some foundation first",
	"önce yanağa birkaç nokta allık bırak": "place a few dots of blush on the cheek first",
	"farı göz kapağına sür": "apply shadow to the eyelid",
	"dudağın üstünde gezdir": "glide it over the lips",
}

static var _english: Translation


static func use(index: int) -> void:
	if _english == null:
		_english = Translation.new()
		_english.locale = "en"
		for source: String in ENGLISH:
			_english.add_message(source, ENGLISH[source])
		TranslationServer.add_translation(_english)
	TranslationServer.set_locale(CODES[index])
