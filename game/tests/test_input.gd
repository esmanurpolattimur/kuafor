extends SceneTree
## Gerçek fare/klavye olaylarıyla arayüz dahil deneme.
## Çalıştırma: godot --headless --path game --script res://tests/test_input.gd

var _failed := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 10:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var cam: CameraRig = studio.get_node("Camera")
	var hud: Hud = studio.get_node("Hud")

	await click(hud._slots[Treatment.Tool.CHARCOAL].get_global_rect().get_center())
	check(t.tool == Treatment.Tool.CHARCOAL, "panelden alet seçiliyor")
	await click(hud._pot.get_global_rect().get_center())
	check(t.load_left > 0.0, "kaba tıklayınca spatula doluyor")
	check(t.mask.is_empty(), "arayüze tıklamak yüze maske sürmüyor")

	var nose := cam.unproject_position(Vector3(0.0, 0.25, 0.0))
	var panel: Vector2 = hud._title.get_global_rect().get_center()
	await button(nose, true)
	await motion(nose + Vector2(40, 30))
	check(not t.mask.is_empty(), "yüzde sürükleyince maske sürülüyor")
	await motion(panel)
	await button(panel, false)
	check(not t._pressed, "fare panelin üstünde bırakılınca alet de bırakılıyor")
	var cells := t.mask.covered_cells()
	await motion(cam.unproject_position(Vector3(0.0, 0.75, 0.0)))
	check(t.mask.covered_cells() == cells, "basılı değilken hareket maske sürmüyor")

	await key(KEY_Z)
	check(t.mask.is_empty(), "Ctrl+Z geri alıyor")
	await key(KEY_Y)
	check(t.mask.covered_cells() == cells, "Ctrl+Y yineliyor")

	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = nose
	wheel.global_position = nose
	root.push_input(wheel, true)
	await process_frame
	check(cam.zoom > 1.0, "tekerlek yakınlaştırıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func click(p: Vector2) -> void:
	await motion(p)
	await button(p, true)
	await button(p, false)


func button(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func motion(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.ctrl_pressed = true
		e.pressed = down
		root.push_input(e, true)
		await process_frame


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
