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
		var wide := int(clampf(size.x / density() * PER_POINT, NARROW.x, NARROW.y))
		base = Vector2i(wide, wide)
	if window.content_scale_size != base:
		window.content_scale_size = base


## Bir ekran noktasına düşen piksel. Android ölçek bildirmez, sıklığından bulunur.
static func density() -> float:
	if OS.has_feature("android"):
		return maxf(DisplayServer.screen_get_dpi() / 160.0, 1.0)
	return maxf(DisplayServer.screen_get_scale(), 1.0)


static func on_web() -> bool:
	return OS.has_feature("web")


## Telefon ve tabletteki uygulama ya da tarayıcı: güç ve ekran sıklığı baştan bilinmez.
static func on_the_go() -> bool:
	return on_web() or OS.has_feature("mobile")


## Ekranın üstünde çentik ya da kameranın kapladığı yer, arayüz birimiyle.
static func notch(view: Viewport) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var size := DisplayServer.window_get_size()
	return DisplayServer.get_display_safe_area().position.y * view.get_visible_rect().size.y / maxf(size.y, 1.0)
