class_name Clients
extends RefCounted
## Stüdyoya gelen müşteriler: ne istedikleri ve bakım bitince ne dedikleri.

## ad, isteği, istenen ürünler: alet -> uygun renk sıraları (boşsa her renk olur)
const LIST := [
	["Mira", "Kaşlarım derli toplu olsun, göz kapağıma da ela bir gölge isterim.",
		{Treatment.Tool.PLUCK: [], Treatment.Tool.SHADOW: [0]}],
	["Lina", "Akşam yemeğe çıkıyorum. Kiraz kırmızısı bir dudak yeter bana.",
		{Treatment.Tool.LIPSTICK: [0]}],
	["Defne", "Çillerim biraz yumuşasın, yanaklarımda da gül rengi bir canlılık olsun.",
		{Treatment.Tool.DOTS: [], Treatment.Tool.BLUSH: [0, 4]}],
	["Selin", "Cildim yorgun. Güzel bir maske yap, kirpiklerim de belli olsun.",
		{Treatment.Tool.PEEL: [], Treatment.Tool.MASCARA: []}],
	["Derin", "Göz kapağıma koyu kahve, dudağıma yalnızca bal parlatıcı.",
		{Treatment.Tool.SHADOW: [1], Treatment.Tool.GLOSS: [1]}],
	["Ada", "Bugün canın ne isterse onu yap, sana bırakıyorum.", {}],
]
const ALL_DONE := "Tam istediğim gibi olmuş. Bir dahaki sefere yine sana gelirim."
const SOME_DONE := "Çok güzel olmuş, bir iki isteğim eksik kalsa da."
const NONE_DONE := "Ellerine sağlık. İstediğimi bir dahaki sefere deneriz."
const FREE := "Bunu ben de seçerdim. Aynaya bakmaya doyamıyorum."
const UNTOUCHED := "Yalnızca oturup dinlenmek de iyi geldi."

static var turn := 0


static func current() -> Array:
	return LIST[turn % LIST.size()]


## İsteklerden kaçı yerine geldi: x yapılan, y istenen.
static func score(care: Treatment) -> Vector2i:
	var wishes: Dictionary = current()[2]
	var worn := care.makeup.worn()
	var met := 0
	for tool: int in wishes:
		if tool == Treatment.Tool.PLUCK:
			met += int(care.brows.strays_gone() > 0)
		elif tool == Treatment.Tool.PEEL:
			met += int(care.done.peel + care.done.clay > 0)
		elif worn.has(tool) and (wishes[tool].is_empty() or worn[tool] in wishes[tool]):
			met += 1
	return Vector2i(met, wishes.size())


static func comment(care: Treatment) -> String:
	var marks := score(care)
	if marks.y == 0:
		var any: bool = not care.makeup.worn().is_empty() or care.done.values().max() > 0 or care.brows.strays_gone() > 0 or care.lashes.count() > 0
		return FREE if any else UNTOUCHED
	return ALL_DONE if marks.x == marks.y else SOME_DONE if marks.x > 0 else NONE_DONE
