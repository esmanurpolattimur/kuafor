class_name Settings
extends RefCounted
## Oyuncunun dil, görüntü ve ses seçenekleri. user:// altında saklanır, açılışta uygulanır.

const LIMITS: PackedInt32Array = [30, 60, 0]          ## 0: sınırsız
## Çizim ölçeği ve kenar yumuşatma
const QUALITY := [
	[0.70, Viewport.MSAA_DISABLED],
	[0.85, Viewport.MSAA_2X],
	[1.0, Viewport.MSAA_4X],
]

const BUS_GAIN := 6.0             ## Dizüstü hoparlöründe de duyulsun diye genel yükseltme (dB)

static var path := "user://ayarlar.cfg"

var language := 0                 ## Language.CODES sırası
var fullscreen := false
var vsync := true
var limit := 2                    ## LIMITS sırası
var quality := 2                  ## QUALITY sırası
var effects := 0.8                ## Efekt sesi, 0..1
var ambience := 0.5               ## Ortam sesi, 0..1


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	language = clampi(int(file.get_value("genel", "dil", language)), 0, Language.CODES.size() - 1)
	fullscreen = bool(file.get_value("goruntu", "tam_ekran", fullscreen))
	vsync = bool(file.get_value("goruntu", "dikey_esitleme", vsync))
	limit = clampi(int(file.get_value("goruntu", "kare_siniri", limit)), 0, LIMITS.size() - 1)
	quality = clampi(int(file.get_value("goruntu", "kalite", quality)), 0, QUALITY.size() - 1)
	effects = clampf(float(file.get_value("ses", "efekt", effects)), 0.0, 1.0)
	ambience = clampf(float(file.get_value("ses", "ortam", ambience)), 0.0, 1.0)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("genel", "dil", language)
	file.set_value("goruntu", "tam_ekran", fullscreen)
	file.set_value("goruntu", "dikey_esitleme", vsync)
	file.set_value("goruntu", "kare_siniri", limit)
	file.set_value("goruntu", "kalite", quality)
	file.set_value("ses", "efekt", effects)
	file.set_value("ses", "ortam", ambience)
	var error := file.save(path)
	if error != OK:
		push_warning("Ayarlar kaydedilemedi: " + error_string(error))


func apply(view: Viewport) -> void:
	Language.use(language)
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if is_full != fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = LIMITS[limit]
	view.scaling_3d_scale = QUALITY[quality][0]
	view.msaa_3d = QUALITY[quality][1]
	apply_sound()


func apply_sound() -> void:
	_set_bus("Efekt", effects)
	_set_bus("Ortam", ambience)


## Kaydırıcı kulağa eşit adımlarla değişir; sıfırda tamamen susar.
func _set_bus(bus: String, amount: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, amount <= 0.0)
	AudioServer.set_bus_volume_db(i, BUS_GAIN + linear_to_db(maxf(amount * amount, 0.0001)))
