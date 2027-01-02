extends SceneTree
## Ana menü, duraklatma, ayarlar, onay ve sonuç ekranı; gerçek fare ve klavye olaylarıyla.
## Çalıştırma: godot --headless --path game --script res://tests/test_menu.gd

var _failed := 0
var game: Game


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	Settings.path = "user://test_ayarlar.cfg"      # Oyuncunun ayarlarına dokunmaz
	DirAccess.remove_absolute(Settings.path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.4)
	root.size = Vector2i(1920, 1080)
	await wait(0.1)
	var menus := game.menus

	# --- ana menü
	check(game.state == Game.State.MENU and menus.screen == Menus.Screen.MAIN and not game.hud.visible, "oyun ana menüyle açılıyor")
	await wheel(Vector2(700, 500))
	check(game.studio.get_node("Camera").zoom == 1.0, "menüdeyken yüz yakınlaşmıyor")
	check(menus.quit_pressed.is_connected(game.quit_game), "çıkış düğmesi bağlı")

	# --- ayarlar
	await press("ayarlar")
	check(menus.screen == Menus.Screen.SETTINGS, "ayarlar açılıyor")
	await click(menus._options["limit"][1])
	await click(menus._options["quality"][0])
	await click(menus._options["vsync"][0])
	check(Engine.max_fps == 60, "kare sınırı uygulanıyor")
	check(root.msaa_3d == Viewport.MSAA_DISABLED and is_equal_approx(root.scaling_3d_scale, 0.7), "kalite uygulanıyor")
	check(menus._options["limit"][1].button_pressed and not menus._options["limit"][2].button_pressed, "seçili seçenek işaretli")
	var again := Settings.new()
	again.load_file()
	check(again.limit == 1 and again.quality == 0 and not again.vsync and not again.fullscreen, "ayarlar dosyadan geri okunuyor")
	var broken := FileAccess.open(Settings.path, FileAccess.WRITE)
	broken.store_string("[goruntu]\nkalite=99\nkare_siniri=-4\n")
	broken.close()
	again.load_file()
	check(again.quality == 2 and again.limit == 0, "bozuk değerler sınırlanıyor")
	await click(menus._options["limit"][2])
	await click(menus._options["quality"][2])
	await key(KEY_ESCAPE)
	check(menus.screen == Menus.Screen.MAIN, "Esc ayarlardan menüye dönüyor")

	# --- başlat ve duraklat
	await press("bakıma başla")
	await wait(0.4)
	check(game.state == Game.State.CARE and game.hud.visible and not paused and not menus._root.visible, "bakım başlıyor")
	var t := game.treatment
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	t.press(Vector2(0, 0.7))
	await key(KEY_ESCAPE)
	check(paused and game.state == Game.State.PAUSED and not t._pressed, "Esc duraklatıyor, süren darbe bitiyor")
	var time := game.seconds
	var covered := t.mask.covered_cells()
	await button(Vector2(660, 420), true)
	await button(Vector2(660, 420), false)
	await wait(0.3)
	check(game.seconds == time and t.mask.covered_cells() == covered, "duraklatınca süre duruyor, yüze dokunulmuyor")
	await press("ayarlar")
	await press("tamam")
	check(menus.screen == Menus.Screen.PAUSE and paused, "ayarlardan duraklatmaya dönülüyor")
	await key(KEY_ESCAPE)
	check(not paused and game.state == Game.State.CARE and t.tool == Treatment.Tool.CHARCOAL, "Esc ile kaldığı yerden sürüyor")

	# --- yeniden başlatma onayı
	await click(game.hud._menu_button)
	check(game.state == Game.State.PAUSED, "üç nokta düğmesi duraklatıyor")
	await press("yeniden başla")
	check(menus.screen == Menus.Screen.CONFIRM, "yeniden başlatmadan önce soruyor")
	await press("vazgeç")
	check(menus.screen == Menus.Screen.PAUSE and game.treatment == t and not t.mask.is_empty(), "vazgeçince bakım duruyor")
	await press("yeniden başla")
	await press("baştan başla")
	await wait(0.4)
	check(game.treatment != t and game.treatment.mask.is_empty() and game.state == Game.State.CARE and game.seconds < 1.0 and not paused, "onaylayınca temiz yüzle başlıyor")
	check(game.find_children("*", "Treatment", true, false).size() <= 1, "eski stüdyo siliniyor")

	# --- bakım adımları sayılıyor, geri alınınca düşüyor
	t = game.treatment
	var play := TestPlayer.new(t)
	t.select(Treatment.Tool.CLAY)
	t.dip()
	play.drag(PackedVector2Array([Vector2(-0.1, 0.72), Vector2(0.1, 0.72)]))
	t.release()
	t.select(Treatment.Tool.SPONGE)
	for i in 8:
		play.drag(PackedVector2Array([Vector2(-0.25, 0.72), Vector2(0.25, 0.72)]))
		t.release()
	check(t.done.clay == 1, "silinen kil bir kez sayılıyor")
	while not t._undo.is_empty():
		t.undo()
	check(t.done.clay == 0, "geri alınca adım da geri alınıyor")
	var expected := play.make_dry_mask()
	play.peel_off()
	t.set_process(true)
	t.release()
	await click(game.hud._finish_button)
	check(game.state == Game.State.CARE, "parça düşerken bakım bitirilemiyor")
	await wait(3.4)
	check(game.studio.get_node("Inspection").is_open(), "tepsi açık")
	await key(KEY_ESCAPE)
	check(game.state == Game.State.CARE and not paused, "tepside Esc yalnızca tepsiyi kapatıyor")
	await wait(0.6)

	# --- sonuç
	await click(game.hud._finish_button)
	await wait(1.5)
	check(game.state == Game.State.RESULT and paused and menus.screen == Menus.Screen.RESULT, "bakımı bitir sonuç ekranını açıyor")
	check(expected > 0 and menus._score.text == str(expected), "temizlenen gözenek sayısı doğru (%s)" % menus._score.text)
	var marks := menus._steps.get_children().map(func(row: Node) -> String: return row.get_child(0).icon_name)
	check(marks == ["dash", "dash", "check", "dash", "dash", "dash", "dash", "dash"], "yalnızca yapılan adım işaretli")
	check(Array(menus.compare._left).count(0) == expected, "sonra karesinde temizlenen noktalar yok")
	var full := MaskLayer.new()
	for y in range(-9, 10):
		full.stroke(Vector2(-1.0, y * 0.1), Vector2(1.0, y * 0.1), 0.14)
	check(menus.compare.total() == Pores.new().under(full).size() and menus._score_note.text.ends_with(str(menus.compare.total())), "gösterilen toplamın hepsi temizlenebiliyor (%d)" % menus.compare.total())
	var box := menus.compare.get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(menus._pages[Menus.Screen.RESULT].get_child(0).get_global_rect()), "sonuç kartı ekrana sığıyor")
	await button(box.position + Vector2(box.size.x * 0.25, 400), true)
	check(absf(menus.compare.split - 0.25) < 0.01, "karşılaştırma çizgisi sürükleniyor")
	await button(box.position + Vector2(box.size.x * 0.25, 400), false)
	await press("bakıma dön")
	check(game.state == Game.State.CARE and game.treatment == t and not paused, "bakıma dönülebiliyor")
	await click(game.hud._finish_button)
	await wait(0.4)
	await press("yeni bakım")
	await wait(0.4)
	check(game.state == Game.State.CARE and game.treatment.pores.cleaned.is_empty(), "yeni bakım sıfırdan başlıyor")
	await key(KEY_ESCAPE)
	await press("ana menü")
	await press("ana menüye dön")
	check(game.state == Game.State.MENU and menus.screen == Menus.Screen.MAIN and not paused, "ana menüye dönülüyor")

	# --- Android'in geri tuşu
	await press("bakıma başla")
	await wait(0.4)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.3)
	check(game.state == Game.State.PAUSED and paused, "telefonun geri tuşu duraklatıyor")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.3)
	check(game.state == Game.State.CARE and not paused, "ikinci geri bakıma döndürüyor")

	DirAccess.remove_absolute(Settings.path)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	await game.sound.hush()
	quit(1 if _failed else 0)


func press(text: String) -> void:
	for b: Button in game.menus._pages[game.menus.screen].find_children("*", "Button", true, false):
		if b.text == text:
			await click(b)
			return
	check(false, "düğme yok: " + text)


func click(target: Control) -> void:
	var p := target.get_global_rect().get_center()
	await button(p, true)
	await button(p, false)
	await wait(0.05)


func button(p: Vector2, down: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m, true)
	await process_frame
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func wheel(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await wait(0.05)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
