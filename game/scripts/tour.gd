class_name Tour
extends Node
## Test aracı: bakımı gerçek fare olaylarıyla baştan sona oynar, her adımın kare süresini ölçer.
## Hem projede hem dışa aktarılan .exe'de çalışır: -- --tour=<çıktı klasörü> [--tour-fullscreen]

const NOSE: Array[Vector2] = [Vector2(0, 0.40), Vector2(0, 0.28), Vector2(-0.10, 0.22), Vector2(0.10, 0.22),
	Vector2(0.17, 0.155), Vector2(-0.17, 0.155), Vector2(-0.22, 0.09), Vector2(0.22, 0.09), Vector2(0.23, 0.025),
	Vector2(-0.23, 0.025), Vector2(-0.21, -0.04), Vector2(0.21, -0.04), Vector2(0.13, -0.105), Vector2(-0.13, -0.105)]
## Alın, yanaklar ve burun: en ağır maske
const WIDE: Array[Vector2] = [Vector2(-0.42, 0.72), Vector2(0.42, 0.72), Vector2(0.42, 0.60), Vector2(-0.42, 0.60),
	Vector2(0.0, 0.60), Vector2(0.0, 0.15), Vector2(-0.48, 0.15), Vector2(0.48, 0.15), Vector2(0.48, 0.03),
	Vector2(-0.48, 0.03), Vector2(-0.46, -0.09), Vector2(0.46, -0.09)]

const DEVICE := 7                 ## Turun kendi fare olayları; gerçek fare ölçümü bozmasın diye yok sayılır

var folder := ""
var fullscreen := false           ## Ölçümü pencere yerine tam ekranda yapar

var _game: Game
var _t: Treatment
var _cam: CameraRig
var _hud: Hud
var _view: Inspection
var _times := PackedFloat32Array()
var _last := 0
var _failed := 0
var _loudest := -200.0
var _frames := 0
var _unfocused := 0


func run() -> void:
	_game = get_tree().current_scene
	await _wait(1.2)
	await _shot("6_menu")
	await _press_button("ayarlar")
	await _click(_game.menus._options["fullscreen"][1].get_global_rect().get_center())
	await _wait(0.8)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "tam ekran açıldı")
	await _shot("6_ayarlar")
	await _click(_game.menus._options["fullscreen"][0].get_global_rect().get_center())
	await _wait(0.8)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "pencereye dönüldü")
	await _press_button("tamam")
	await _press_button("bakıma başla")
	await _wait(0.6)
	_check(_game.state == Game.State.CARE, "menüden bakım başladı")
	_game.settings.vsync = false
	_game.settings.fullscreen = fullscreen
	_game.settings.apply(get_viewport())
	await _wait(0.8)
	print("TUR ortam %s, çizim %s, ekran %.0f Hz" % [RenderingServer.get_video_adapter_name(), get_window().size, DisplayServer.screen_get_refresh_rate()])
	var studio := _game.studio
	_t = studio.get_node("Treatment")
	_cam = studio.get_node("Camera")
	_hud = studio.get_node("Hud")
	_view = studio.get_node("Inspection")
	await _wait(1.0)
	_start()
	await _wait(1.5)
	_report("bekleme")
	await _pimples()
	await _care("burun", NOSE, 1)
	await _care("geniş", WIDE, 2)
	await _care("jöle", NOSE, 1, Treatment.Tool.JELLY)
	await _mirror()
	await _clay()
	await _serum()
	await _brows()
	await _lashes()
	await _makeup()
	await _hair()
	await _screens()
	print("TUR ekran belleği %.0f MB, pencere öndeyken geçen kare %%%.0f" % [
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 100.0 - 100.0 * _unfocused / maxi(_frames, 1)])
	DirAccess.remove_absolute(Settings.path)
	_check(_loudest > -40.0 and _loudest < -0.5, "ses çıkıyor, patlamıyor (en yüksek %.1f dB)" % _loudest)
	print("TUR SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	await _press_button("çıkış")
	await _wait(2.0)
	print("TUR [HATA] çıkış düğmesi oyunu kapatmadı")
	get_tree().quit(1)


func _tab(index: int) -> void:
	await _click(_hud._tabs[index].get_global_rect().get_center())
	await _wait(1.0)
	_check(_t.section == index, "sekme: " + Hud.SECTIONS[index])


## Ayna: büyüt, küçült.
func _mirror() -> void:
	var m := _hud.mirror
	for big: bool in [true, false]:
		await _click(m.get_global_rect().get_center())
		await _wait(0.5)
		_check(m.large == big and is_equal_approx(m.size.x, Mirror.LARGE if big else Mirror.SMALL), "ayna büyüdü" if big else "ayna küçüldü")
		if big:
			await _shot("5_ayna")


## Makyaj: fondöten, allık, far, maskara, ruj ve parlatıcı.
func _makeup() -> void:
	var m := _t.makeup
	_start()
	await _tab(3)
	await _pick(Treatment.Tool.DOTS)
	for y: float in [0.72, 0.25, 0.05, -0.12, -0.55]:
		for side: float in [-1.0, 1.0]:
			await _sweep([Vector2(0.08 * side, y), Vector2(0.44 * side, y)], 0.12)
	_check(m.dot_count() > 20, "%d nokta fondöten" % m.dot_count())
	await _shot("8_fondoten")
	await _pick(Treatment.Tool.BUFF)
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var y := 0.84 - 0.18 * i
			await _sweep([Vector2(0.0, y), Vector2(0.56 * side, y - 0.06), Vector2(0.0, y - 0.10)], 0.14)
	_check(m.base_share() > 0.4, "fondöten yüzün %%%.0f'ini örttü" % (m.base_share() * 100.0))
	_report("fondöten")
	_start()
	await _tab(4)
	await _pick(Treatment.Tool.CONTOUR)
	for side: float in [-1.0, 1.0]:
		await _sweep([Vector2(0.55 * side, 0.01), Vector2(0.34 * side, -0.12)], 0.2)
		await _sweep([Vector2(0.50 * side, -0.42), Vector2(0.32 * side, -0.64)], 0.2)
	await _shot("8_kontur")
	await _pick(Treatment.Tool.BLUSH)
	for side: float in [-1.0, 1.0]:
		await _sweep([Vector2(0.32 * side, 0.03), Vector2(0.48 * side, 0.14)], 0.15)
	await _pick(Treatment.Tool.PUFF)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			await _sweep([Vector2(0.30 * side, 0.02), Vector2(0.50 * side, 0.15), Vector2(0.40 * side, 0.02)], 0.12)
		await _sweep([Vector2(0.54 * side, -0.02), Vector2(0.36 * side, -0.13), Vector2(0.52 * side, 0.0)], 0.12)
		await _sweep([Vector2(0.50 * side, -0.44), Vector2(0.34 * side, -0.62), Vector2(0.48 * side, -0.46)], 0.12)
	await _pick(Treatment.Tool.HIGHLIGHT)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			await _sweep([Vector2(0.36 * side, 0.19), Vector2(0.54 * side, 0.26)], 0.12)
	await _tab(5)
	await _pick(Treatment.Tool.SHADOW)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			await _sweep([Vector2(0.20 * side, 0.39), Vector2(0.48 * side, 0.40)], 0.15)
	await _pick(Treatment.Tool.BLEND)
	for side: float in [-1.0, 1.0]:
		await _sweep([Vector2(0.20 * side, 0.45), Vector2(0.48 * side, 0.45), Vector2(0.20 * side, 0.45)], 0.15)
	await _pick(Treatment.Tool.LINER)
	for eye in 2:
		var line := []
		for i in range(0, Eyeliner.STEPS, 5):
			line.append(Eyeliner.base(eye * Eyeliner.STEPS + i, 1.0) + Vector2(0, 0.010))
		await _sweep(line, 0.05)
	_check(m.liner.share() > 0.7, "simli eyeliner kirpik dibinin %%%.0f'inde" % (m.liner.share() * 100.0))
	await _pick(Treatment.Tool.MASCARA)
	for side: float in [-1.0, 1.0]:
		for i in 12:
			await _sweep([Vector2((0.20 + i * 0.026) * side, 0.34), Vector2((0.20 + i * 0.026) * side, 0.27)], 0.07)
	await _shot("8_goz")
	_report("kontür, allık, aydınlatıcı, far, eyeliner ve maskara")
	_start()
	await _tab(6)
	await _pick(Treatment.Tool.LIPSTICK)
	for y: float in [-0.262, -0.29, -0.33, -0.36, -0.395]:
		var half := 0.23 - absf(y + 0.31) * 1.2
		await _sweep([Vector2(-half, y), Vector2(half, y)], 0.25)
	await _pick(Treatment.Tool.BLEND)
	await _sweep([Vector2(-0.2, -0.29), Vector2(0.2, -0.29), Vector2(0.15, -0.38), Vector2(-0.15, -0.38)], 0.25)
	await _pick(Treatment.Tool.GLOSS)
	await _sweep([Vector2(-0.16, -0.36), Vector2(0.16, -0.36), Vector2(0.10, -0.27), Vector2(-0.10, -0.27)], 0.25)
	await _shot("8_dudak")
	_report("ruj ve parlatıcı")
	_check(m.worn().size() == 9, "dokuz makyaj ürünü de yüzde: %s" % [m.worn()])


## Saç: fırça, düzleştirme, dalga, bukle ve topuz; her biri bütün saça uygulanır.
func _hair() -> void:
	var h := _t.hair
	await _tab(7)
	_start()
	await _wait(1.4)
	_check(h.is_open and h._loose >= 1.0, "saç açıldı")
	_report("saçın açılması")
	_start()
	await _press(Vector2(0.0, 0.1))
	for i in 8:
		await _glide(Vector2(-0.3 + 0.075 * i, 0.1), Vector2(-0.225 + 0.075 * i, 0.1), 0.05)
	await _release(Vector2(0.3, 0.1))
	_check(absf(_t.turn.yaw) > 0.3, "yüzden sürükleyince model döndü")
	_t.turn.push = 1.0
	await _wait(3.2)
	_t.turn.push = 0.0
	_report("360 derece dönüş")
	await _shot("9_sac_donus")
	_t.turn.home()
	await _wait(1.0)
	await _pick(Treatment.Tool.LENGTH)
	for i: int in [2, 0, 1]:
		await _click(_hud._hair_lengths[i].get_global_rect().get_center())
		await _wait(1.1)
		_check(h.length == i, "saç boyu: " + Hair.LENGTHS[i])
	await _pick(Treatment.Tool.DYE)
	_start()
	await _click((_hud._shade_row.get_child(7) as Control).get_global_rect().get_center())
	for side: float in [-1.0, 1.0]:
		await _sweep([Vector2(0.8 * side, -0.1), Vector2(0.9 * side, -0.75)], 0.5)
	_report("saç boyama")
	_check(h._average.w > 0.0, "uçlar boyandı")
	await _click(_hud._dye_all.get_global_rect().get_center())
	_check(h.color_index() == 7, "bütün saç boyandı")
	for step: Array in [[Treatment.Tool.HAIRBRUSH, "fırça", -1, 1], [Treatment.Tool.STRAIGHTEN, "düzleştirme", 0, 2],
			[Treatment.Tool.WAVE, "dalga", 1, 2], [Treatment.Tool.CURL, "bukle", 2, 2]]:
		await _pick(step[0])
		_start()
		for turn: int in step[3]:
			_t.turn.yaw = PI * turn           # İkinci geçiş arkadan
			await _wait(0.2)
			for x: float in [0.15, 0.45, 0.72, 0.95]:
				for side: float in [-1.0, 1.0]:
					var top := Vector2(x * side, 1.30 - 0.75 * x * x)
					if _t.wants_turn(top):
						_check(false, "saça basılamadı: %s" % top)
					await _sweep([top, Vector2(x * side, 0.95 if x < 0.5 and turn == 0 else -0.98)], 0.14 if x < 0.5 and turn == 0 else 0.5)
		_report("saç: " + step[1])
		_t.turn.yaw = 0.0
		await _wait(0.2)
		if step[2] >= 0:
			_check(h.look() == step[2], "saç biçimi: " + step[1])
		await _shot("9_sac_%d" % (step[2] + 1))
	await _pick(Treatment.Tool.BUN)
	_start()
	for x: float in [-0.95, 0.95, -0.6, 0.6, -0.3, 0.3, 0.0]:
		if not h.tied:
			await _sweep([Vector2(x, -0.95), Vector2(x * 0.9, 0.5), Vector2(x * 0.3, 1.35)], 0.3)
	_check(h.tied, "topuz bağlandı")
	await _wait(0.8)
	_report("topuz")
	await _shot("9_sac_4")


func _sweep(points: Array, seconds: float) -> void:
	await _press(points[0])
	for i in range(1, points.size()):
		await _glide(points[i - 1], points[i], seconds)
	await _release(points[-1])


## Kaş: tara, iki kaşı beyaz kalemle çevir, kısalt, ağda yap, kalan tüyleri çek.
func _brows() -> void:
	await _tab(1)
	var b := _t.brows
	await _pick(Treatment.Tool.BRUSH)
	_start()
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var x := 0.13 + 0.05 * i
			await _press(Vector2(x * side, 0.56))
			await _glide(Vector2(x * side, 0.56), Vector2((x + 0.02) * side, 0.70), 0.10)
			await _release(Vector2((x + 0.02) * side, 0.70))
	_report("kaş tarama")
	await _pick(Treatment.Tool.PENCIL)
	_start()
	for side: float in [-1.0, 1.0]:
		await _press(_outline(0, side))
		for k in range(1, 41):
			await _glide(_outline(k - 1, side), _outline(k, side), 0.04)
			if k == 30 and side > 0.0:
				await _shot("7_kalem")
		await _release(_outline(40, side))
	_report("beyaz kalem")
	_check(_t.line.closed > 600, "iki kaş da çevrildi")
	await _pick(Treatment.Tool.SCISSORS)
	_start()
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var x := 0.20 + 0.05 * i
			var p := Vector2(x * side, Brows.edges(x).x + 0.014)
			await _move(p)
			await _wait(0.25)
			if i == 3 and side > 0.0:
				await _shot("7_makas")
			await _press(p)
			await _wait(0.1)
			await _release(p)
	_report("kaş makası")
	_check(b.trimmed() >= 20, "makas %d teli kısalttı" % b.trimmed())
	await _wax()
	await _pick(Treatment.Tool.THREAD)
	_start()
	var before := b.plucked()
	for x: float in [-0.04, 0.04]:
		await _sweep([Vector2(x, 0.48), Vector2(x, 0.72)], 0.5)
		await _shot("7_ip")
	_report("iple alma")
	_check(b.plucked() > before, "ip kaşların arasından %d tüy aldı" % (b.plucked() - before))
	await _pick(Treatment.Tool.PLUCK)
	_start()
	var left := 0
	for i in b.total():
		if b.stray[i] == 0 or b.is_gone(i) or i % 3:
			continue
		var c := b.curve(i)
		for at: Vector2 in [c[5], c[3], c[1], c[6]]:
			if b.nearest(at) == i:
				await _press(at)
				var way := (c[6] - c[0]).normalized()
				await _glide(at, at + way * 0.09, 0.08)
				if left == 8:
					await _shot("7_kas")
				await _release(at + way * 0.09)
				left += int(b.is_gone(i))
				break
	_report("kaş alma")
	_check(left >= 15, "cımbız %d tüyü tek tek aldı" % left)


func _outline(k: int, side: float) -> Vector2:
	var a := TAU * k / 40.0
	var x := lerpf(0.122, 0.575, 0.5 - 0.5 * cos(a))
	var e := Brows.edges(x)
	return Vector2(x * side, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.005) * pow(absf(sin(a)), 0.45) * signf(sin(a)))


## Ağda: sağ kaşın altına sür, bandı bastır, hızla çek.
func _wax() -> void:
	await _pick(Treatment.Tool.WAX)
	await _click(_hud._pot.get_global_rect().get_center())
	_start()
	var under := func(x: float) -> Vector2: return Vector2(x, Brows.edges(x).y - 0.032)
	await _press(under.call(0.17))
	for i in 12:
		await _glide(under.call(0.17 + 0.03 * i), under.call(0.20 + 0.03 * i), 0.08)
	await _release(under.call(0.53))
	_report("ağda sürme")
	await _pick(Treatment.Tool.STRIP)
	_start()
	var at := Vector2(0.345, 0.59)
	await _press(at)
	for i in 5:
		await _glide(at, at + Vector2(0.13, 0.0), 0.10)
		await _glide(at + Vector2(0.13, 0.0), at, 0.10)
	await _release(at)
	_check(_t.wax.pressed >= 1.0, "bant yapıştı")
	await _press(at - Vector2(0.17, 0.0))
	await _glide(at - Vector2(0.17, 0.0), at + Vector2(0.30, 0.03), 0.30)
	await _shot("7_agda")
	await _glide(at + Vector2(0.30, 0.03), at + Vector2(0.62, 0.05), 0.25)
	await _wait(0.2)
	_check(_t.wax.detached and _t.brows.plucked() >= 8, "bant %d tüyü aldı" % _t.brows.plucked())
	await _release(at + Vector2(0.62, 0.05))
	_report("ağda bandı")
	_check(_t.wax.is_clean(), "ciltte ağda kalmadı")


## Kirpik: ped, demetler, kurutma, tarama, pedleri çıkarma, gözleri açma.
func _lashes() -> void:
	await _tab(2)
	await _pick(Treatment.Tool.PAD)
	for side: float in [-1.0, 1.0]:
		await _click(_px(Vector2(0.33 * side, 0.30)))
	_check(_t.lashes.pads == ([true, true] as Array[bool]), "pedler yerleşti")
	await _pick(Treatment.Tool.LASH)
	await _click(_hud._lengths[2].get_global_rect().get_center())
	_start()
	for turn in 40:
		var from := _t.lashes._size.find(-1)
		if from < 0:
			break
		if _t.lashes.glue == 0:
			await _click(_hud._pot.get_global_rect().get_center())
		var last := mini(from + 7, (from / Lashes.PER_EYE + 1) * Lashes.PER_EYE - 1)
		await _press(Lashes.root_at(from, 1.0))
		for slot in range(from, last):
			await _glide(Lashes.root_at(slot, 1.0), Lashes.root_at(slot + 1, 1.0), 0.05)
		await _release(Lashes.root_at(last, 1.0))
	_report("kirpik takma")
	_check(_t.lashes.count() == Lashes.PER_EYE * 2, "ipek kirpikler takıldı (%d)" % _t.lashes.count())
	await _shot("7_kirpik")
	await _pick(Treatment.Tool.FAN)
	_start()
	await _press(Vector2(0, 0.35))
	var began := Time.get_ticks_msec()
	while _t.lashes.is_wet() and Time.get_ticks_msec() - began < 15000:
		var s := (Time.get_ticks_msec() - began) / 1000.0
		await _move(Vector2(0.33 * sin(s * 2.0), 0.35) + Vector2(0.10, 0.12) * sin(s * TAU / 0.4))
	await _release(Vector2(0, 0.35))
	_report("kirpik kurutma")
	_check(not _t.lashes.is_wet(), "tutkal kurudu")
	await _pick(Treatment.Tool.BRUSH)
	for pass_no in 4:
		for side: float in [-1.0, 1.0]:
			await _press(Vector2(0.18 * side, 0.32))
			await _glide(Vector2(0.18 * side, 0.32), Vector2(0.50 * side, 0.33), 0.4)
			await _release(Vector2(0.50 * side, 0.33))
	_check(_t.lashes.is_tidy(), "kirpikler tarandı")
	await _pick(Treatment.Tool.PAD)
	for side: float in [-1.0, 1.0]:
		await _click(_px(Vector2(0.33 * side, 0.30)))
	await _click(_hud._eye_button.get_global_rect().get_center())
	await _wait(0.8)
	_check(not _t.character.eyes_closed, "gözler açıldı")
	await _pick(Treatment.Tool.BRUSH)
	await _click(_hud._eye_button.get_global_rect().get_center())
	await _wait(0.8)
	await _shot("7_sonuc")
	await _tab(0)


## Ayarlardan İngilizceye geçip geri döner.
func _switch_language() -> void:
	await _press_button("ayarlar")
	for i: int in [1, 0]:
		await _click(_game.menus._options["language"][i].get_global_rect().get_center())
		await _wait(0.3)
		_check(TranslationServer.get_locale() == Language.CODES[i] and _hud._title.atr("bakıma başla") == ["bakıma başla", "start"][i],
				"dil: " + Language.NAMES[i])
		if i == 1:
			await _shot("8_ingilizce")
	await _press_button("tamam")


## Duraklat, sonuç, ana menü.
func _screens() -> void:
	_t.drops.restore({"at": PackedVector2Array(), "size": PackedFloat32Array()})   # Ölçüm için konan 32 damla
	await _click(_hud._menu_button.get_global_rect().get_center())
	await _wait(0.5)
	_check(get_tree().paused and _game.state == Game.State.PAUSED, "üç nokta duraklattı")
	await _shot("6_duraklat")
	await _switch_language()
	await _press_button("devam et")
	await _wait(0.4)
	_check(not get_tree().paused, "bakım sürüyor")
	await _click(_hud._finish_button.get_global_rect().get_center())
	await _wait(1.8)
	_check(_game.state == Game.State.RESULT and int(_game.menus._score.text) == _t.pores.cleaned.size(), "sonuç ekranı açıldı")
	_start()
	await _wait(0.5)
	_report("sonuç ekranı")
	await _shot("6_sonuc")
	await _press_button("ana menü")
	await _wait(0.5)
	_check(_game.state == Game.State.MENU, "ana menüye dönüldü")


func _press_button(text: String) -> void:
	for b: Button in _game.menus._pages[_game.menus.screen].find_children("*", "Button", true, false):
		if b.text == text:
			await _click(b.get_global_rect().get_center())
			await _wait(0.3)
			return
	_check(false, "düğme bulunamadı: " + text)


func _cover(label: String, path: Array[Vector2], round_no: int, product: Treatment.Tool) -> void:
	await _pick(product)
	await _click(_hud._pot.get_global_rect().get_center())
	_start()
	await _press(path[0])
	for i in path.size() - 1:
		await _glide(path[i], path[i + 1], path[i].distance_to(path[i + 1]) / 2.2)
	await _release(path[-1])
	_report(label + " sürme")
	_check(_t.mask.covered_cells() > 500, "maske sürüldü")

	await _pick(Treatment.Tool.FAN)
	_start()
	var from := Vector2(0, 0.2)
	await _press(from)
	var began := Time.get_ticks_msec()
	var next_look := 0
	while Time.get_ticks_msec() - began < 30000:
		var s := (Time.get_ticks_msec() - began) / 1000.0
		var reach := 0.10 if round_no == 1 else 0.34
		await _move(Vector2(0.05 + reach * sin(s * 2.1), 0.10 if round_no == 1 else 0.28 + 0.34 * sin(s * 1.3)) + Vector2(0.10, 0.16) * sin(s * TAU / 0.4))
		if Time.get_ticks_msec() > next_look:
			next_look = Time.get_ticks_msec() + 250
			if _t.mask.dry_fraction() >= Treatment.READY:
				break
	await _release(from)
	_report(label + " kurutma")
	_check(_t.mask.dry_fraction() >= Treatment.READY, "maske kurudu (%.1f sn)" % ((Time.get_ticks_msec() - began) / 1000.0))


## Kil: sür, kurut, süngerle sil.
func _clay() -> void:
	await _cover("kil", WIDE, 2, Treatment.Tool.CLAY)
	await _pick(Treatment.Tool.SPONGE)
	_start()
	for pass_no in 6:
		await _press(WIDE[0])
		for i in WIDE.size() - 1:
			await _glide(WIDE[i], WIDE[i + 1], WIDE[i].distance_to(WIDE[i + 1]) / 3.0)
			if pass_no == 0 and i == 4:
				await _shot("5_silme")
		await _release(WIDE[-1])
		if _t.mask.is_empty():
			break
	_report("kil silme")
	_check(_t.mask.is_empty(), "sünger kili sildi")


func _care(label: String, path: Array[Vector2], round_no: int, product := Treatment.Tool.CHARCOAL) -> void:
	await _cover(label, path, round_no, product)

	var expected := _t.pores.under(_t.mask).size()
	await _pick(Treatment.Tool.PEEL)
	var rim := _t.mask.nearest_edge(Vector2(0.25, 0.25) if round_no == 1 else Vector2(0.5, 0.75), 0.5)
	var end := rim + (Vector2(-0.85, -1.0) if round_no == 1 else Vector2(-1.5, -2.0))
	_start()
	await _press(rim)
	await _glide(rim, rim.lerp(end, 0.4), 0.9)
	await _shot(label + "_soyma")
	await _glide(rim.lerp(end, 0.4), end, 1.2)
	_check(_t.detached, "maske koptu")
	await _release(end)
	_report(label + " soyma")
	await _wait(3.2)
	_check(_view.is_open() and _view.shown_count == expected, "tepsi açıldı, %d gözenek" % expected)
	_start()
	var tray := _view._tray.global_position
	for i in 90:
		await _move_px(tray + Inspection.TRAY * 0.5 + Vector2(220 * sin(i * 0.07), 120 * cos(i * 0.05)))
	_report(label + " tepsi")
	await _shot(label + "_tepsi")
	await _click(Vector2(16, 540))
	await _wait(0.5)
	_check(not _view.visible and _t.mask.is_empty(), "tepsi kapandı, yüz temiz")


## Sivilceler: sık, sil; büyükler iki kez sıkılır.
func _pimples() -> void:
	var b := _t.blemishes
	_check(b.count() > 0, "müşteri sivilceyle geldi")
	await _pick(Treatment.Tool.EXTRACT)
	await _wait(0.8)
	await _shot("0_sivilce")
	_start()
	for i in b.count():
		_cam.focus(b.at[i], 2.6, 1.0)
		await _wait(0.5)
		while b.core[i] > 0.0:
			var had := b.core[i]
			await _press(b.at[i])
			await _wait(1.6)
			if i == 0:
				await _shot("0_sikildi")
			await _release(b.at[i])
			if b.core[i] == had:
				break
	_report("sivilce sıkma")
	_cam.focus(Vector2(0.0, 0.12), 3.2, 0.8)
	await _wait(0.8)
	_start()
	for row in 5:
		var y := 0.28 - 0.058 * row
		var side := 1.0 if row % 2 else -1.0
		await _sweep([Vector2(0.15 * side, y) if y < 0.15 else Vector2(0.03 * side, y), Vector2(-0.15 * side, y)], 4.0)
		if row == 3:
			await _shot("0_burun")
	_report("burun gözenekleri")
	_check(b.plugs_out() > b.plug_at.size() * 0.8, "burun gözenekleri sıkıldı (%d / %d)" % [b.plugs_out(), b.plug_at.size()])
	_check(b.popped() == b.count(), "bütün sivilceler sıkıldı")
	await _pick(Treatment.Tool.SWAB)
	_start()
	for i in b.count():
		_cam.focus(b.at[i], 2.6, 1.0)
		await _wait(0.5)
		await _sweep([b.at[i] + Vector2(0.07, 0.02), b.at[i], b.at[i] - Vector2(0.03, 0.0)], 0.2)
	_cam.focus(Vector2(0.0, 0.12), 3.2, 0.8)
	await _wait(0.6)
	for row in 9:
		await _sweep([Vector2(-0.17, 0.33 - 0.038 * row), Vector2(0.17, 0.33 - 0.038 * row)], 0.3)
	_report("sivilce silme")
	_check(b.cleaned() == b.count() and not b.is_messy(), "üstleri silindi")
	await _shot("0_silindi")
	_t.select(Treatment.Tool.NONE)
	_cam.reset_view()
	await _wait(0.6)


func _serum() -> void:
	await _pick(Treatment.Tool.SERUM)
	_cam.zoom_at(_px(Vector2(0.30, -0.02)), 2.2)
	await _wait(0.8)
	_start()
	var spots: Array[Vector2] = [Vector2(0.30, 0.10), Vector2(0.44, -0.02), Vector2(0.27, -0.10), Vector2(0.37, -0.27)]
	var holds: Array[float] = [0.75, 0.05, 1.1, 0.35]
	for i in spots.size():
		await _press(spots[i])
		await _wait(holds[i])
		if i == 2:
			await _shot("3_damlatma")
		await _release(spots[i])
		await _glide(spots[i], spots[(i + 1) % spots.size()], 0.3)
	_check(_t.drops.count() == 4, "dört damla bırakıldı")
	await _move(Vector2(0.62, -0.42))
	await _wait(0.5)
	_report("serum (yakın)")
	await _shot("3_serum")
	# --- rulo: damlaların üstünden geç
	await _pick(Treatment.Tool.ROLLER)
	_start()
	await _press(Vector2(0.50, 0.24))
	await _glide(Vector2(0.50, 0.24), Vector2(0.34, 0.06), 0.5)
	await _shot("4_rulo")
	await _glide(Vector2(0.34, 0.06), Vector2(0.20, -0.14), 0.6)
	await _glide(Vector2(0.20, -0.14), Vector2(0.48, -0.02), 0.6)
	await _glide(Vector2(0.48, -0.02), Vector2(0.33, -0.30), 0.7)
	await _release(Vector2(0.33, -0.30))
	await _move(Vector2(0.62, -0.42))
	await _wait(0.4)
	_report("rulo (yakın)")
	_check(_t.drops.count() == 0, "rulo dört damlayı da yedirdi")
	await _shot("4_nem")
	_cam.reset_view()
	await _wait(0.8)
	var few := _t.drops.snapshot()
	while _t.drops.count() < SerumDrops.MAX:
		var i := _t.drops.count()
		_t.drops.add(Vector2(-0.5 + 0.14 * (i % 8), 0.75 - 0.2 * (i / 8)))
	await _wait(0.4)
	_start()
	await _wait(1.0)
	_report("32 damla")
	_t.drops.restore(few)


# ------------------------------------------------------------ ölçüm

func _process(_delta: float) -> void:
	_loudest = maxf(_loudest, AudioServer.get_bus_peak_volume_left_db(0, 0))
	var now := Time.get_ticks_usec()
	_times.append((now - _last) / 1000.0)
	_last = now


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device != DEVICE:
		get_viewport().set_input_as_handled()


func _start() -> void:
	_times.clear()
	_last = Time.get_ticks_usec()


func _report(label: String) -> void:
	var sorted := _times.duplicate()
	sorted.sort()
	var sum := 0.0
	for v in sorted:
		sum += v
	var slow := sorted[int((sorted.size() - 1) * 0.99)]
	var longest := sorted[-1]
	var stalls := 0
	for v in sorted:
		stalls += int(v > 33.4)
	print("TUR ölçüm %-15s ort %4.0f FPS   en yavaş %%1 %5.1f ms (%.0f FPS)   en uzun %5.1f ms   33 ms üstü %d / %d kare" % [label, sorted.size() * 1000.0 / sum, slow, 1000.0 / slow, longest, stalls, sorted.size()])


func _check(ok: bool, what: String) -> void:
	print("TUR [tamam] " if ok else "TUR [HATA] ", what)
	if not ok:
		_failed += 1


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var kept := _times.duplicate()
	get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))
	await get_tree().process_frame
	await get_tree().process_frame
	_times = kept                     # Görüntüyü kaydetme süresi oyunun kare süresi değil
	_last = Time.get_ticks_usec()


# ------------------------------------------------------------ fare

func _px(p: Vector2) -> Vector2:
	return _cam.unproject_position(Vector3(p.x, p.y, 0.0))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _glide(a: Vector2, b: Vector2, seconds: float) -> void:
	var began := Time.get_ticks_msec()
	var k := 0.0
	while k < 1.0:
		k = minf((Time.get_ticks_msec() - began) / (seconds * 1000.0), 1.0)
		await _move(a.lerp(b, k))


func _move(p: Vector2) -> void:
	await _move_px(_px(p))


func _press(p: Vector2) -> void:
	await _move(p)
	await _button(_px(p), true)


func _release(p: Vector2) -> void:
	await _button(_px(p), false)


## Alet görünmüyorsa önce paneldeki oklarla kaydırır.
func _pick(tool: Treatment.Tool) -> void:
	var slot := _hud._slots[tool]
	for i in 8:
		var shelf := _hud._shelf.get_global_rect()
		var x := slot.get_global_rect().get_center().x
		if x > shelf.position.x and x < shelf.end.x:
			break
		await _click((_hud._next if x > shelf.end.x else _hud._previous).get_global_rect().get_center())
		await _wait(0.3)
	await _click(slot.get_global_rect().get_center())
	_check(_t.tool == tool, "alet seçildi: " + slot.tooltip_text)


func _click(at: Vector2) -> void:
	await _move_px(at)
	await _button(at, true)
	await _button(at, false)


func _move_px(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.device = DEVICE
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)
	await get_tree().process_frame


func _button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.device = DEVICE
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)
	await get_tree().process_frame
