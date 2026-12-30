extends SceneTree
## Serum damlaları.
## Çalıştırma: godot --headless --path game --script res://tests/test_serum.gd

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

	# --- panelden seçip gerçek fareyle damlatma
	var hud: Hud = studio.get_node("Hud")
	var cam: CameraRig = studio.get_node("Camera")
	hud._shelf.ensure_control_visible(hud._slots[Treatment.Tool.SERUM])
	await process_frame
	await click(hud._slots[Treatment.Tool.SERUM].get_global_rect().get_center())
	check(t.tool == Treatment.Tool.SERUM and t.dropper.visible, "damlalık panelden seçiliyor")
	check(t.drops.count() == 0, "panele tıklamak damla bırakmıyor")
	await click(cam.unproject_position(Vector3(CHEEK.x, CHEEK.y, 0)))
	check(t.drops.count() == 1 and t.drops.at[0].distance_to(CHEEK) < 0.01, "tıklanan yere bir damla düşüyor")
	for i in 90:
		t.advance(1.0 / 60.0)
	check(face.get_shader_parameter("drop_count") == 1, "damla ekrana gönderiliyor")
	check(absf(t.drops._shown[0] - t.drops.size[0]) < 0.0005 and not t.drops._moving, "damla titreyip duruluyor")

	# --- boyut
	var small := t.drops.size[0]
	drop(Vector2(-0.36, 0.05), 0.5)
	var middle := t.drops.size[1]
	drop(Vector2(-0.30, -0.20), 4.0)
	check(small < middle and middle < t.drops.size[2], "uzun basınca damla büyüyor (%.1f, %.1f, %.1f mm)" % [small * 100, middle * 100, t.drops.size[2] * 100])
	check(is_equal_approx(t.drops.size[2], SerumDrops.LARGE), "büyüme sınırda duruyor")

	# --- korunan yerler
	for spot: Array in [["göz", Vector2(0.33, 0.38)], ["dudak", Vector2(0, -0.31)], ["burun deliği", Vector2(0.076, -0.006)], ["yüzün dışı", Vector2(1.0, 0.2)]]:
		drop(spot[1])
		check(t.drops.count() == 3, spot[0] + " damla almıyor")
	check("serumu cilde damlat" in _hints, "nedeni söyleniyor")

	# --- geri alma
	t.undo()
	check(t.drops.count() == 2, "geri al son damlayı kaldırıyor")
	t.redo()
	check(t.drops.count() == 3 and is_equal_approx(t.drops.size[2], SerumDrops.LARGE), "yinele aynı boyda geri getiriyor")

	# --- birleşme
	var volume := pow(t.drops.size[0], 3.0) + pow(SerumDrops.SMALL, 3.0)
	drop(CHEEK + Vector2(0.03, 0.0))
	check(t.drops.count() == 3, "değen damlalar birleşiyor")
	check(absf(pow(t.drops.size[-1], 3.0) / volume - 1.0) < 0.02, "birleşince hacim korunuyor")
	t.undo()
	check(t.drops.count() == 3 and CHEEK.distance_to(t.drops.at[0]) < 0.01, "birleşme geri alınabiliyor")

	# --- maskeyle ilişki
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	t.press(CHEEK + Vector2(-0.05, 0.03))
	t.move(CHEEK + Vector2(0.05, -0.03))
	t.release()
	check(t.drops.count() == 2, "üstüne maske sürülen damla siliniyor")
	t.select(Treatment.Tool.SERUM)
	drop(CHEEK)
	check(t.drops.count() == 2 and "önce maskeyi soy" in _hints, "maskenin üstüne damla düşmüyor")
	t.undo()
	check(t.drops.count() == 3 and t.mask.is_empty(), "geri al maskeyi kaldırıp damlayı getiriyor")

	# --- üst sınır
	while t.drops.count() < SerumDrops.MAX:
		t.drops.add(Vector2(0, 5))
	drop(Vector2(0.0, 0.75))
	check(t.drops.count() == SerumDrops.MAX and "ciltte yeterince serum var" in _hints, "en çok %d damla" % SerumDrops.MAX)

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func drop(p: Vector2, hold := 0.0) -> void:
	t.press(p)
	for i in int(hold * 60):
		t.advance(1.0 / 60.0)
	t.release()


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
