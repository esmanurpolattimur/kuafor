extends SceneTree
## Dik ekran düzeni ve parmakla kullanım; gerçek dokunma olaylarıyla.
## Çalıştırma: godot --headless --path game --script res://tests/test_touch.gd

const SCREENS := {"telefon": Vector2i(390, 844), "dik tablet": Vector2i(820, 1180), "kısa telefon": Vector2i(375, 600), "yatay tablet": Vector2i(1180, 820), "bilgisayar": Vector2i(1920, 1080)}

var _failed := 0
var game: Game
var t: Treatment
var cam: CameraRig
var hud: Hud


func _initialize() -> void:
	Settings.path = "user://dokunma_testi.cfg"
	DirAccess.remove_absolute(Settings.path)
	root.size = Vector2i(820, 1180)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(820, 1180)
	for i in 5:
		await process_frame
	await game.start()
	t = game.treatment
	hud = game.hud
	cam = game.studio.get_node("Camera")
	await wait(0.4)

	# --- düzen
	for name: String in SCREENS:
		root.size = SCREENS[name]
		await wait(0.2)
		var view := root.get_visible_rect()
		var upright: bool = SCREENS[name].y > SCREENS[name].x
		check(Layout.portrait == upright, name + ": yön doğru")
		var parts: Array[Control] = [hud._panel, hud._bar, hud._menu_button, hud.mirror, hud._slots[Treatment.Tool.CHARCOAL]]
		t.select(Treatment.Tool.JELLY)
		await wait(0.1)
		parts.append_array([hud._pot, hud._color_box, hud._size_box, hud._body])
		var out := parts.filter(func(c: Control) -> bool: return not view.grow(1.0).encloses(c.get_global_rect()))
		check(out.is_empty(), name + ": panel, düğmeler ve seçenekler ekranda %s" % [out])
		check(not hud._panel.get_global_rect().intersects(hud._bar.get_global_rect()) and not hud._pot.get_global_rect().intersects(hud._bar.get_global_rect()), name + ": parçalar üst üste binmiyor")
		check(hud._panel.get_global_rect().encloses(hud._size_box.get_global_rect()), name + ": seçenekler kartın içinde")
		t.select(Treatment.Tool.NONE)
		cam.reset_view(true)
		var left := cam.unproject_position(Vector3(-0.72, 0.62, 0))
		var right := cam.unproject_position(Vector3(0.72, 0.62, 0))
		var chin := cam.unproject_position(Vector3(0, -0.45, 0))
		var panel := hud._panel.get_global_rect()
		check(left.x > 0 and right.x < view.size.x and not panel.has_point(right) and not panel.has_point(chin), name + ": yüz panelin arkasında kalmıyor")
		for page: int in [Menus.Screen.MAIN, Menus.Screen.PAUSE, Menus.Screen.SETTINGS, Menus.Screen.RESULT]:
			if page == Menus.Screen.RESULT:
				t.select(Treatment.Tool.CHARCOAL)        # Maske kalınca yazı en uzun hâlini alır
				t.dip()
				t.press(Vector2(0.3, 0.1))
				t.move(Vector2(0.36, 0.1))
				t.release()
				game.menus.show_result(game._before.get_texture(), game._after.get_texture(), t, 65.0)
			else:
				game.menus.show_screen(page)
			await process_frame
			await process_frame
			var wide := game.menus._pages[page].find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
				return b.is_visible_in_tree() and not view.grow(1.0).encloses(b.get_global_rect()))
			await process_frame
			if page == Menus.Screen.RESULT:
				check(not t.mask.is_empty() and view.grow(1.0).encloses(game.menus._result_card.get_global_rect()), name + ": sonuç kartı ekrana sığıyor (fotoğraf %d)" % game.menus.compare.size.y)
				t.undo()
			check(wide.is_empty(), name + ": %s ekranının düğmeleri sığıyor %s" % [Menus.Screen.keys()[page], wide])
		game.menus.show_screen(Menus.Screen.NONE)
		await wait(0.3)

	# --- parmak
	root.size = Vector2i(820, 1180)
	await wait(0.3)
	cam.reset_view(true)
	t.touch_offset = Vector2(-30, -50)
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	var cheek := cam.unproject_position(Vector3(0.3, 0.15, 0))
	await touch(0, cheek, true)
	await drag(0, cheek, cheek + Vector2(60, 0))
	check(not t.mask.is_empty(), "tek parmak maske sürüyor")
	check(t.pointer().distance_to(cam.screen_to_plane(cheek + Vector2(60, 0) + t.touch_offset)) < 0.001, "aletin ucu parmağın üstünde")
	await touch(0, cheek + Vector2(60, 0), false)
	check(not t._pressed, "parmak kalkınca alet bırakılıyor")
	var cells := t.mask.covered_cells()
	var steps := t._undo.size()

	# --- iki parmak: yeni darbe silinir, görüntü yakınlaşır
	var a := cam.unproject_position(Vector3(-0.3, 0.1, 0))
	var b := cam.unproject_position(Vector3(0.1, 0.1, 0))
	await touch(0, a, true)
	await drag(0, a, a + Vector2(12, 0))
	await touch(1, b, true)
	check(not t._pressed and t.mask.covered_cells() == cells and t._undo.size() == steps, "ikinci parmak yeni başlayan darbeyi siliyor")
	await drag(1, b, b + Vector2(140, 0))
	check(cam.zoom > 1.3, "iki parmakla yakınlaşıyor (%.2f)" % cam.zoom)
	check(t.mask.covered_cells() == cells, "yakınlaştırırken maske sürülmüyor")
	await touch(1, b + Vector2(140, 0), false)
	await drag(0, a, a + Vector2(30, 20))
	check(t.mask.covered_cells() == cells, "bir parmak kalkınca da sürmeye başlamıyor")
	await touch(0, a, false)
	check(cam._touches.is_empty() and t._fingers.is_empty(), "parmaklar doğru sayılıyor")

	# --- alet yokken tek parmak kaydırır
	t.select(Treatment.Tool.NONE)
	var was := cam.center
	await touch(0, a, true)
	await drag(0, a, a + Vector2(80, 0))
	await touch(0, a + Vector2(80, 0), false)
	check(cam.center.x < was.x - 0.02, "elde alet yokken tek parmak görüntüyü kaydırıyor")

	# --- cımbız ve makas nişan alıyor
	t.undo()
	t.open_section(Treatment.Section.BROWS)
	await wait(1.0)
	t.select(Treatment.Tool.PLUCK)
	var hair := 0
	while t.brows.stray[hair] == 0 or t.brows.roots[hair].x < 0.2 or t.brows.roots[hair].x > 0.45:
		hair += 1
	var goal := cam.unproject_position(to3(t.brows.curve(hair)[5])) - t.touch_offset
	await touch(0, goal + Vector2(50, 40), true)
	check(t._aiming and t.brows.held < 0, "cımbız dokunur dokunmaz tel tutmuyor")
	await drag(0, goal + Vector2(50, 40), goal)
	await wait(0.4)
	check(t.brows.held >= 0, "parmak durunca teli tutuyor")
	await drag(0, goal, goal + Vector2(260, -120))
	check(t.brows.plucked() == 1, "çekince tel çıkıyor")
	await touch(0, goal, false)
	t.select(Treatment.Tool.SCISSORS)
	var over := cam.unproject_position(to3(Vector2(0.33, Brows.edges(0.33).x - 0.004))) - t.touch_offset
	await touch(0, over, true)
	check(t.brows.trimmed() == 0 and t._aiming, "makas önce nişan alıyor")
	await touch(0, over, false)
	check(t.brows.trimmed() > 0 and not t._pressed, "kısa dokunuş bir kez kesiyor")

	# --- ayar
	var saved := Settings.new()
	saved.reach = 2
	saved.save_file()
	var back := Settings.new()
	back.load_file()
	check(back.reach == 2, "alet mesafesi ayarı saklanıyor")
	DirAccess.remove_absolute(Settings.path)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


static func to3(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, 0.0)


func wait(time: float) -> void:
	await create_timer(time).timeout


func touch(index: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = on_screen(p)
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func drag(index: int, from: Vector2, to: Vector2) -> void:
	for k in range(1, 7):
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = on_screen(from.lerp(to, k / 6.0))
		e.relative = on_screen((to - from) / 6.0)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


## Arayüz biriminden pencere pikseline
func on_screen(p: Vector2) -> Vector2:
	return p * root.get_screen_transform().get_scale()


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
