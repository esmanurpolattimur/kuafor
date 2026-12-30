class_name Settings
extends RefCounted
## Oyuncunun görüntü seçenekleri. user:// altında saklanır, açılışta uygulanır.

const LIMITS: PackedInt32Array = [30, 60, 0]          ## 0: sınırsız
## Çizim ölçeği ve kenar yumuşatma
const QUALITY := [
	[0.70, Viewport.MSAA_DISABLED],
	[0.85, Viewport.MSAA_2X],
	[1.0, Viewport.MSAA_4X],
]

static var path := "user://ayarlar.cfg"

var fullscreen := false
var vsync := true
var limit := 2                    ## LIMITS sırası
var quality := 2                  ## QUALITY sırası


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	fullscreen = bool(file.get_value("goruntu", "tam_ekran", fullscreen))
	vsync = bool(file.get_value("goruntu", "dikey_esitleme", vsync))
	limit = clampi(int(file.get_value("goruntu", "kare_siniri", limit)), 0, LIMITS.size() - 1)
	quality = clampi(int(file.get_value("goruntu", "kalite", quality)), 0, QUALITY.size() - 1)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("goruntu", "tam_ekran", fullscreen)
	file.set_value("goruntu", "dikey_esitleme", vsync)
	file.set_value("goruntu", "kare_siniri", limit)
	file.set_value("goruntu", "kalite", quality)
	var error := file.save(path)
	if error != OK:
		push_warning("Ayarlar kaydedilemedi: " + error_string(error))


func apply(view: Viewport) -> void:
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if is_full != fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = LIMITS[limit]
	view.scaling_3d_scale = QUALITY[quality][0]
	view.msaa_3d = QUALITY[quality][1]
