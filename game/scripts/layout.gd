class_name Layout
extends RefCounted
## Ekranın biçimi. Yatayda panel sağda durur; dik telefon ve tablette alttan açılan bir tepsi olur.
## Arayüzün ölçüsü burada seçilir, yerleşimi Hud, Menus ve CameraRig kendisi kurar.

const WIDE := Vector2i(1440, 1080)
const SHEET := 540.0              ## Dik ekranda alttaki panelin yüksekliği
const NARROW := Vector2(720, 1080)      ## Dik ekranda arayüzün en az ve en çok eni
const PER_POINT := 1.85           ## Dik ekranda bir ekran noktasına düşen arayüz birimi

static var portrait := false


static func fit(window: Window) -> void:
	var size := Vector2(window.size)
	portrait = size.y > size.x
	var base := WIDE
	if portrait:
		var wide := int(clampf(size.x / maxf(DisplayServer.screen_get_scale(), 1.0) * PER_POINT, NARROW.x, NARROW.y))
		base = Vector2i(wide, wide)
	if window.content_scale_size != base:
		window.content_scale_size = base


static func on_web() -> bool:
	return OS.has_feature("web")
