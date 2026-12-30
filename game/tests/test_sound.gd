extends SceneTree
## Sesler: harekete bağlı düzey, tek seferlik sesler, ses ayarları. Sessiz sürücüyle çalışır.
## Çalıştırma: godot --headless --path game --script res://tests/test_sound.gd

var _failed := 0
var _heard: Array[String] = []
var game: Game
var t: Treatment
var sound: Sound


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	Settings.path = "user://test_ses.cfg"
	DirAccess.remove_absolute(Settings.path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	root.size = Vector2i(1920, 1080)
	await wait(0.1)
	sound = game.sound
	sound.played.connect(func(n: String) -> void: _heard.append(n))
	check(sound._ambience.playing and sound._ambience.bus == "Ortam", "ortam sesi çalıyor")
	for n in Sound.LOOPS + PackedStringArray(["ortam"]):
		var s: AudioStreamWAV = load("res://assets/sounds/%s.wav" % n)
		check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end > s.mix_rate * 2.9, "döngü kurulu: " + n)

	game.menus._first[Menus.Screen.MAIN].pressed.emit()
	await wait(0.4)
	check(_heard == ["tik"], "düğme tek tık sesi veriyor")
	t = game.treatment

	# --- her aletin kendi sesi
	t.select(Treatment.Tool.CHARCOAL)
	t.press(Vector2(0, 0.3))
	await sweep()
	check(loudest() == "", "boş spatula ses çıkarmıyor")
	t.dip()
	check(_heard[-1] == "batir", "batırma sesi")
	await expect(Treatment.Tool.CHARCOAL, "surme")
	while not t._undo.is_empty():
		t.undo()
	await expect(Treatment.Tool.JELLY, "surme")
	while not t._undo.is_empty():
		t.undo()
	await expect(Treatment.Tool.CLAY, "firca")
	await expect(Treatment.Tool.FAN, "yelpaze")
	await expect(Treatment.Tool.SPONGE, "sunger")
	for i in 12:
		if t.mask.is_empty():
			break
		t.press(Vector2(-0.3, 0.15))
		await sweep(0.5)
		t.release()
	check("temiz" in _heard, "kil bitince temizlik sesi")
	t.select(Treatment.Tool.SERUM)
	t.press(Vector2(0.0, 0.15))
	t.release()
	check(_heard[-1] == "damla", "damla sesi")
	await expect(Treatment.Tool.ROLLER, "rulo")
	check("emilme" in _heard, "damla emilince ses")

	# --- soyma
	for tool: Treatment.Tool in [Treatment.Tool.CHARCOAL, Treatment.Tool.JELLY]:
		t.select(tool)
		t.dip()
		t.press(Vector2(-0.3, 0.72))
		t.move(Vector2(0.3, 0.72))
		t.release()
		t.mask.dry.fill(1.0)
		t.select(Treatment.Tool.PEEL)
		var rim := t.mask.nearest_edge(Vector2(0.45, 0.72), 0.4)
		t.move(rim)
		t.press(rim)
		check(_heard[-1] == "tut", "cımbız tutuyor")
		await wait(0.1)
		var top := 0.0
		for i in 110:
			t.move(rim + Vector2(-0.025 * i, 0))
			await wait(0.016)
			top = maxf(top, sound.gains.soyma)
			if t.detached:
				break
		check(top > 0.2, "soyma çıtırtısı açılıyor (%.2f)" % top)
		check(t.detached and _heard[-1] == ("kopma_jole" if tool == Treatment.Tool.JELLY else "kopma"), "kopma sesi")
		t.release()
		await wait(2.6)
		check(_heard[-1] == "tepsi" and loudest() == "", "tepsi sesi, çıtırtı susmuş")
		game.studio.get_node("Inspection").close()
		await wait(0.4)

	# --- duraklatma, sonuç
	t.select(Treatment.Tool.FAN)
	t.select(Treatment.Tool.SPONGE)
	t.press(Vector2(-0.2, 0.1))
	await sweep()
	game.pause()
	await wait(0.6)
	check(loudest() == "" and sound._ambience.playing, "duraklatınca alet susuyor, ortam sürüyor")
	game.resume()
	game.finish()
	await wait(0.3)
	check(_heard[-1] == "bitis", "sonuç ekranı sesi")

	# --- ayarlar
	var menus := game.menus
	menus.open_settings()
	check(menus._sliders.effects.value == 80 and menus._sliders.ambience.value == 50, "kaydırıcılar kayıtlı düzeyi gösteriyor")
	menus._sliders.effects.value = 50
	menus._sliders.ambience.value = 0
	var fx := AudioServer.get_bus_index("Efekt")
	check(absf(AudioServer.get_bus_volume_db(fx) - Settings.BUS_GAIN - linear_to_db(0.25)) < 0.1 and not AudioServer.is_bus_mute(fx), "efekt düzeyi uygulanıyor")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ortam")), "sıfırda ortam susuyor")
	menus.go_back()
	var again := Settings.new()
	again.load_file()
	check(is_equal_approx(again.effects, 0.5) and again.ambience == 0.0, "ses düzeyi kaydediliyor")
	menus.open_settings()
	await wait(0.3)
	check(Rect2(0, 0, 1920, 1080).encloses(menus._pages[Menus.Screen.SETTINGS].get_child(0).get_global_rect()), "ayarlar kartı ekrana sığıyor")

	DirAccess.remove_absolute(Settings.path)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	await sound.hush()
	quit(1 if _failed else 0)


## Aleti yüzde gezdirir: yalnızca beklenen ses duyulmalı, durunca susmalı.
func expect(tool: Treatment.Tool, loop: String) -> void:
	t.select(tool)
	t.dip()
	t.move(Vector2(-0.3, 0.15))
	await wait(0.1)
	t.press(Vector2(-0.3, 0.15))
	await sweep()
	var name_ := loudest()
	check(name_ == loop and sound.gains[loop] > 0.3, "%s sesi: %s (%.2f)" % [Treatment.Tool.keys()[tool], name_, sound.gains.get(name_, 0.0)])
	await wait(0.7)
	check(loudest() == "", "durunca susuyor")
	t.release()


func sweep(seconds := 0.4) -> void:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < seconds * 1000:
		var k := (Time.get_ticks_msec() - began) / 1000.0
		t.move(Vector2(-0.3 + 1.4 * k, 0.15))
		await process_frame


func loudest() -> String:
	var best := ""
	for n: String in sound.gains:
		if sound.gains[n] > 0.02 and (best == "" or sound.gains[n] > sound.gains[best]):
			best = n
	return best


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
