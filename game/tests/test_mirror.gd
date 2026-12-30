extends SceneTree
## Paneldeki yuvarlak ayna.
## Çalıştırma: godot --headless --path game --script res://tests/test_mirror.gd

var _failed := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	root.size = Vector2i(1920, 1080)          # Penceresiz modda sahne yüklenince sıfırlanıyor
	for i in 10:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var hud: Hud = studio.get_node("Hud")
	var cam: CameraRig = studio.get_node("Camera")
	var m := hud.mirror
	var screen := Rect2(0, 0, 1920, 1080)

	# --- yerleşim
	var card := hud._body.get_parent().get_parent() as Control
	check(is_equal_approx(m.size.x, Mirror.SMALL) and screen.encloses(m.get_global_rect()), "ayna panelin altında, ekranın içinde")
	var free := true
	for id: int in [Treatment.Tool.NONE, Treatment.Tool.JELLY, Treatment.Tool.CLAY, Treatment.Tool.LASH]:
		t.select(id)
		for i in 4:
			await process_frame
		free = free and not card.get_global_rect().intersects(m.get_global_rect())
	check(free, "küçükken alet kartına değmiyor")

	# --- görüntü
	check(m._view.find_world_3d() == root.find_world_3d(), "ayna aynı stüdyoyu gösteriyor")
	var lens := m._view.get_camera_3d()
	cam.zoom_at(Vector2(700, 500), 3.0)
	await create_timer(0.5).timeout
	check(cam.size < 1.5 and is_equal_approx(lens.size, Mirror.VIEW_HEIGHT), "yakın planda da yüzün tamamı görünüyor")
	check(root.get_camera_3d() == cam, "oyunun kendi kamerası değişmiyor")
	check(m._view.size.x >= int(Mirror.SMALL * Mirror.GLASS), "çözünürlük ekrana uygun (%d)" % m._view.size.x)

	check(m._view.msaa_3d == root.msaa_3d, "kenar yumuşatma ana görüntüyle aynı")

	# --- tıklama
	var steps := t._undo.size()
	t.select(Treatment.Tool.JELLY)
	t.dip()
	await click(m.get_global_rect().get_center())
	await create_timer(0.4).timeout
	check(m.large and is_equal_approx(m.size.x, Mirror.LARGE) and screen.encloses(m.get_global_rect()), "tıklayınca büyüyor, ekrandan taşmıyor")
	check(m._view.size.x >= int(Mirror.LARGE * Mirror.GLASS), "büyükken görüntü de keskinleşiyor (%d)" % m._view.size.x)
	check(t._undo.size() == steps and not t._pressed, "aynaya tıklamak yüze maske sürmüyor")
	var corner := m.get_global_rect().position + Vector2(8, 8)
	await click(corner)
	check(m.large, "yuvarlağın dışındaki köşe aynaya sayılmıyor")
	await click(m.get_global_rect().get_center())
	await create_timer(0.4).timeout
	check(not m.large and is_equal_approx(m.size.x, Mirror.SMALL), "yeniden tıklayınca küçülüyor")
	await click(m.get_global_rect().get_center())
	t.select(Treatment.Tool.CLAY)
	await create_timer(0.4).timeout
	check(not m.large, "alet değişince küçülüp kartı açıyor")

	# --- gizliyken boşa çizmiyor
	hud.visible = false
	await process_frame
	m._view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await create_timer(0.2).timeout
	check(m._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "arayüz gizliyken yansıma çizilmiyor")
	hud.visible = true
	await create_timer(0.1).timeout
	check(m._view.render_target_update_mode != SubViewport.UPDATE_DISABLED, "arayüz açılınca yeniden canlanıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func click(p: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = p
	move.global_position = p
	root.push_input(move, true)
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
