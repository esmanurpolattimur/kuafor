extends SceneTree
## Yüz rulosu ve paneldeki alet kaydırma.
## Çalıştırma: godot --headless --path game --script res://tests/test_roller.gd

const CHEEK := Vector2(0.36, 0.05)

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
	t.set_process(false)
	t.hint.connect(func(text: String) -> void: _hints.append(text))
	var face: ShaderMaterial = studio.get_node("Character").face_material
	var hud: Hud = studio.get_node("Hud")

	# --- panel
	var shelf := hud._shelf.get_global_rect()
	var slot: Button = hud._slots[Treatment.Tool.ROLLER]
	check(slot.get_global_rect().position.x > shelf.end.x - 5 and hud._previous.disabled and not hud._next.disabled, "rulo okun arkasında")
	for i in 2:
		await click(hud._next.get_global_rect().get_center())
		await create_timer(0.35).timeout
	check(shelf.grow(1).encloses(slot.get_global_rect()) and hud._next.disabled and not hud._previous.disabled, "ok aletleri kaydırıyor")
	await click(slot.get_global_rect().get_center())
	check(t.tool == Treatment.Tool.ROLLER and t.roller.visible, "rulo panelden seçiliyor")
	for i in 2:
		await click(hud._previous.get_global_rect().get_center())
		await create_timer(0.35).timeout
	check(hud._previous.disabled, "geri ok başa dönüyor")

	# --- boş cilt
	roll([CHEEK, CHEEK + Vector2(0, 0.2)])
	check("yedirmek için önce serum damlat" in _hints, "serum yokken yol gösteriyor")
	check(t._undo.is_empty() and t.moisture.is_dry(), "boş yuvarlama geri alma kaydı ve nem bırakmıyor")

	# --- yuvarlanma
	t.press(CHEEK)
	var spin := t._spin
	path([CHEEK, CHEEK + Vector2(-0.12, 0.12)])
	var turned := absf(t._spin - spin) * Treatment.STONE_RADIUS
	check(absf(turned - Vector2(0.12, 0.12).length()) < 0.02, "taş kaymadan dönüyor (yol 0.17, taş %.2f)" % turned)
	check(t._dent > 0.8 and face.get_shader_parameter("roller").w > 0.8, "cilt rulonun altında çöküyor")
	t.release()
	wait(1.2)
	check(face.get_shader_parameter("roller").w == 0.0, "cilt geri geliyor")

	# --- emme
	for spot: Vector2 in [CHEEK, Vector2(0.30, -0.12), Vector2(-0.36, 0.05)]:
		drop(spot)
	roll([CHEEK + Vector2(0.12, 0.18), CHEEK, Vector2(0.28, -0.16)])
	wait(1.0)
	check(t.drops.count() == 1 and t.drops.at[0].x < 0.0, "yalnızca değdiği damlalar emiliyor")
	check(t.moisture.at(Vector2(0.31, -0.08)) > 0.3 and t.moisture.at(Vector2(-0.36, 0.05)) == 0.0, "geçtiği yerde nem kalıyor")
	t.undo()
	check(t.drops.count() == 3 and t.moisture.is_dry(), "geri al damlaları getirip nemi siliyor")
	t.redo()
	check(t.drops.count() == 1 and not t.moisture.is_dry(), "yinele yeniden yediriyor")
	wait(Moisture.FADE_TIME + 1.0)
	check(t.moisture.is_dry(), "nem kendiliğinden kuruyor")

	# --- tek karelik hızlı geçiş ve uzaktan dokunuş
	drop(CHEEK)
	t.select(Treatment.Tool.ROLLER)
	t.move(Vector2(0.36, -0.30))
	wait(0.5)
	t.press(Vector2(0.36, 0.28))
	t.advance(1.0 / 60.0)
	t.release()
	check(count_live() == 2, "rulo indiği yere gelirken arada damla yutmuyor")
	t.press(Vector2(0.46, 0.20))
	t.move(Vector2(0.26, -0.10))
	wait(0.3)
	t.release()
	wait(1.0)
	check(t.drops.count() == 1, "çok hızlı geçişte damla atlanmıyor")

	# --- korunan yerler
	t.press(Vector2(0.33, 0.38))
	wait(0.3)
	check(t._dent < 0.05, "göz kapağına bastırmıyor")
	t.release()
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	t.press(CHEEK)
	t.release()
	t.select(Treatment.Tool.ROLLER)
	t.press(CHEEK)
	check(not t._pressed and "önce maskeyi soy" in _hints, "maskenin üstünde yuvarlanmıyor")

	# --- hız
	t.mask.clear()
	var clock := Time.get_ticks_usec()
	for i in 60:
		t.moisture.spread(CHEEK, Vector2.RIGHT, Treatment.STONE, 1.0)
	var spread_ms := (Time.get_ticks_usec() - clock) / 60000.0
	clock = Time.get_ticks_usec()
	for i in 20:
		t.moisture.advance(Moisture.TICK)
	var fade_ms := (Time.get_ticks_usec() - clock) / 20000.0
	print("       yayma %.2f ms, kuruma adımı %.2f ms" % [spread_ms, fade_ms])
	check(spread_ms < 1.5 and fade_ms < 4.0, "işlem süresi 60 FPS bütçesine sığıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func count_live() -> int:
	return t.drops.snapshot().at.size()


func drop(p: Vector2) -> void:
	t.select(Treatment.Tool.SERUM)
	t.press(p)
	wait(0.3)
	t.release()


func roll(points: Array) -> void:
	t.select(Treatment.Tool.ROLLER)
	t.press(points[0])
	path(points)
	t.release()


func path(points: Array) -> void:
	for i in points.size() - 1:
		for k in range(1, 31):
			t.move(points[i].lerp(points[i + 1], k / 30.0))
			t.advance(1.0 / 60.0)
	wait(0.25)


func wait(seconds: float) -> void:
	for i in int(seconds * 60):
		t.advance(1.0 / 60.0)


func click(p: Vector2) -> void:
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
