extends SceneTree
## Jöle maske: renk, boyut, karışmama ve esnek soyma.
## Çalıştırma: godot --headless --path game --script res://tests/test_jelly.gd

const FRAME := 1.0 / 60.0

var _failed := 0
var _hints: Array[String] = []
var t: Treatment


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 5:
		await process_frame
	t = studio.get_node("Treatment")
	var play := TestPlayer.new(t)
	t.hint.connect(func(text: String) -> void: _hints.append(text))
	var hud: Hud = studio.get_node("Hud")
	var face: ShaderMaterial = studio.get_node("Character").face_material

	# --- panel
	check(not hud._color_box.visible and not hud._size_box.visible, "alet seçilmeden renk ve boyut görünmüyor")
	await click(hud._slots[Treatment.Tool.JELLY])
	check(t.tool == Treatment.Tool.JELLY and t.jelly_spatula.visible, "jöle panelden seçiliyor")
	check(hud._color_box.visible and hud._size_box.visible and hud._gel.visible, "renkler, boyutlar ve jöle kabı görünüyor")
	await click(hud._pot)
	check(t.load_left > 0.0, "kaba tıklayınca spatula doluyor")
	await click(hud._swatches[1])
	check(t.jelly_color == 1 and hud._color_name.text == "mavi süsen", "renk seçiliyor")
	check(t.load_left == 0.0, "renk değişince yeniden batırmak gerekiyor")
	await click(hud._swatches[1])
	check(hud._swatches[1].button_pressed, "seçili renge yeniden basmak seçimi bozmuyor")

	# --- boyut
	var widths: Array[int] = []
	for i in 4:
		await click(hud._sizes[i])
		t.dip()
		t.press(Vector2(-0.1, 0.72))
		t.move(Vector2(0.1, 0.72))
		t.release()
		widths.append(t.mask.covered_cells())
		t.undo()
	check(widths[0] < widths[1] and widths[1] < widths[2] and widths[2] < widths[3], "1-4 fırça boyu büyüyor %s" % [widths])
	await click(hud._sizes[2])

	# --- renk maskeye işleniyor
	t.dip()
	line(Vector2(-0.35, 0.72), Vector2(-0.12, 0.72))
	t.set_jelly_color(5)
	t.dip()
	line(Vector2(0.12, 0.72), Vector2(0.35, 0.72))
	check(near(tint_at(Vector2(-0.3, 0.72)), Jelly.tint(1)) and near(tint_at(Vector2(0.3, 0.72)), Jelly.tint(5)), "iki renk yan yana duruyor")
	t.undo()
	check(t.mask.thickness_at(Vector2(0.3, 0.72)) < 0.5 and near(tint_at(Vector2(-0.3, 0.72)), Jelly.tint(1)), "geri al yalnızca son rengi kaldırıyor")
	t.advance(FRAME)
	check(face.get_shader_parameter("jelly"), "yüz jöle olarak çiziliyor")

	# --- kömürle karışmıyor
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	t.press(Vector2(0, 0.2))
	check(not t._pressed and "önce yüzdeki maskeyi soy" in _hints, "jölenin üstüne kömür sürülmüyor")
	t.undo()
	check(t.mask.is_empty(), "jöle geri alınabiliyor")
	line(Vector2(-0.1, 0.72), Vector2(0.1, 0.72))
	t.advance(FRAME)
	check(t.mask.kind == MaskLayer.Kind.CHARCOAL and not face.get_shader_parameter("jelly"), "yüz temizken kömür sürülebiliyor")
	t.select(Treatment.Tool.JELLY)
	t.dip()
	t.press(Vector2(0, 0.2))
	check(not t._pressed, "kömürün üstüne jöle sürülmüyor")
	t.undo()

	# --- esnek soyma: aynı çekişte kömürden daha az kalkıyor, uç işaretçide
	var part := {}
	for kind: Treatment.Tool in [Treatment.Tool.CHARCOAL, Treatment.Tool.JELLY]:
		t.select(kind)
		t.dip()
		play.drag(TestPlayer.nose_path())
		t.release()
		t.mask.dry.fill(1.0)
		t.select(Treatment.Tool.PEEL)
		var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
		var goal := rim + Vector2(-0.28, -0.34)
		play.drag(PackedVector2Array([rim, goal]))
		wait(1.2)
		part[kind] = t.lifted
		if kind == Treatment.Tool.JELLY:
			var tip := t.fold_point + t.fold_dir * (t.fold_point - t._grab).dot(t.fold_dir) * t._stretch
			check(t._stretch > 1.25, "çekince jöle uzuyor (x%.2f)" % t._stretch)
			check(tip.distance_to(goal) < 0.02, "uzayan uç cımbızda kalıyor")
			t.release()
			var held := t.lifted
			wait(1.5)
			check(absf(t._stretch - 1.0) < 0.02 and is_equal_approx(t.lifted, held), "bırakınca toplanıyor, kalkan kısım aynı kalıyor")
			t.press(t._pull)
			check(t._pressed, "toplanan ucundan yeniden tutuluyor")
			play.travel(PackedVector2Array([t._pull, rim + Vector2(-1.1, -1.35)]))
			wait(0.5)
			check(t.detached, "sonuna kadar çekince jöle kopuyor")
			check(t._shown.is_finite() and is_finite(t._wobble), "yaylanma kararlı")
		else:
			t.release()
			while not t._undo.is_empty():
				t.undo()
	check(part[Treatment.Tool.JELLY] < part[Treatment.Tool.CHARCOAL] - 0.03, "jöle kömürden geç kalkıyor (%%%d / %%%d)" % [part[Treatment.Tool.JELLY] * 100, part[Treatment.Tool.CHARCOAL] * 100])

	# --- tepsi
	var view: Inspection = studio.get_node("Inspection")
	t.set_process(true)
	t.release()
	await create_timer(1.6).timeout
	check(view.visible and view.piece.kind == MaskLayer.Kind.JELLY and view._tray.material.get_shader_parameter("jelly"), "tepside jöle olarak görünüyor")

	# --- hız
	t.set_process(false)
	t.mask.clear()
	var clock := Time.get_ticks_usec()
	for i in 60:
		t.mask.stroke_tinted(Vector2(-0.1 + i * 0.003, 0.7), Vector2(-0.05 + i * 0.003, 0.68), 0.14, Jelly.tint(i % 7))
		t.mask.upload()
	var ms := (Time.get_ticks_usec() - clock) / 60000.0
	print("       en kalın jöle darbesi %.2f ms" % ms)
	check(ms < 8.0, "işlem süresi 60 FPS bütçesine sığıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func line(a: Vector2, b: Vector2) -> void:
	t.press(a)
	t.move(b)
	t.release()


func wait(seconds: float) -> void:
	for i in int(seconds * 60):
		t.advance(FRAME)


func tint_at(p: Vector2) -> Color:
	var c := MaskLayer.plane_to_cell(p).round()
	return t.mask._tint_image().get_pixel(int(c.x), int(c.y))


func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03


func click(target: Control) -> void:
	var p := target.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m, true)
	await process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
