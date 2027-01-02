extends SceneTree
## Kil maskesi ve sünger.
## Çalıştırma: godot --headless --path game --script res://tests/test_clay.gd

const NOSE := Vector2(0.0, 0.16)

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
	hud._shelf.ensure_control_visible(hud._slots[Treatment.Tool.CLAY])
	await process_frame
	await click(hud._slots[Treatment.Tool.CLAY])
	check(t.tool == Treatment.Tool.CLAY and t.clay_brush.visible and not t.sponge.visible, "kil panelden seçiliyor")
	check(hud._pot.visible and hud._gel.modulate == Hud.CLAY and hud._size_box.visible and not hud._color_box.visible, "kil kabı ve fırça boyu görünüyor")
	t.press(NOSE)
	check(t.mask.is_empty() and "fırçayı kaba batır" in _hints, "batırmadan kil sürülmüyor")
	await click(hud._pot)
	play.drag(TestPlayer.nose_path())
	t.release()
	t.advance(0.016)
	var full := t.mask.covered_cells()
	check(full > 500 and t.mask.kind == MaskLayer.Kind.CLAY and face.get_shader_parameter("clay"), "kil sürülüyor (%d hücre)" % full)

	# --- soyulmaz, karışmaz
	t.select(Treatment.Tool.FAN)
	play.wave(5.5)
	check(t.mask.dry_fraction() >= Treatment.READY, "kil yelpazeyle kuruyor")
	t.select(Treatment.Tool.PEEL)
	var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	play.drag(PackedVector2Array([rim, rim + Vector2(-0.85, -1.0)]))
	t.release()
	check(t.fold_dir == Vector2.ZERO and not t.detached and "kil soyulmaz, süngerle sil" in _hints, "kuru kil cımbızla soyulmuyor")
	for other: Treatment.Tool in [Treatment.Tool.CHARCOAL, Treatment.Tool.JELLY, Treatment.Tool.SERUM, Treatment.Tool.ROLLER]:
		_hints.clear()
		t.select(other)
		t.dip()
		t.press(NOSE)
		check(not t._pressed and "önce kili süngerle sil" in _hints, "kilin üstünde çalışmıyor: %s" % Treatment.Tool.keys()[other])
		t.release()

	# --- sünger
	await click(hud._next)
	await create_timer(0.35).timeout
	await click(hud._slots[Treatment.Tool.SPONGE])
	check(t.tool == Treatment.Tool.SPONGE and t.sponge.visible and not hud._pot.visible, "sünger panelden seçiliyor")
	var steps := t._undo.size()
	t.press(Vector2(0.45, 0.72))
	t.move(Vector2(0.40, 0.70))
	t.release()
	check(t._undo.size() == steps, "boş cilde sürmek geri alma adımı üretmiyor")
	var dry_passes := passes(play)
	check(dry_passes >= 2 and dry_passes <= 5, "kuru kil birkaç geçişte siliniyor (%d)" % dry_passes)
	check(t.mask.is_empty() and Array(t.mask.thick).max() == 0.0, "geride film kalmıyor")
	check(t.moisture.at(NOSE) > 0.05, "silinen cilt hafif nemli")
	check(t._foam.albedo_color != Color.WHITE, "sünger kirleniyor")
	t.undo()
	check(not t.mask.is_empty() and t.mask.kind == MaskLayer.Kind.CLAY, "silme geri alınıyor")
	while not t._undo.is_empty():
		t.undo()
	check(t.mask.is_empty(), "başa kadar geri alınıyor")

	# --- ıslak kil daha kolay
	t.select(Treatment.Tool.CLAY)
	t.dip()
	play.drag(TestPlayer.nose_path())
	t.release()
	t.select(Treatment.Tool.SPONGE)
	check(t._foam.albedo_color == Color.WHITE, "yeniden alınan sünger temiz")
	var wet_passes := passes(play)
	check(wet_passes <= dry_passes, "ıslak kil daha kolay siliniyor (%d / %d)" % [wet_passes, dry_passes])

	# --- kömür: ıslakken silinir, kuruyken soyulur
	play.nose_mask()
	t.select(Treatment.Tool.SPONGE)
	var before := t.mask.covered_cells()
	play.drag(TestPlayer.nose_path())
	t.release()
	check(t.mask.covered_cells() < before, "ıslak kömür siliniyor")
	while not t.mask.is_empty():
		t.undo()
	play.make_dry_mask()
	before = t.mask.covered_cells()
	_hints.clear()
	t.select(Treatment.Tool.SPONGE)
	t.press(NOSE)
	check(not t._pressed and "kuruyan maskeyi cımbızla soy" in _hints, "kuru kömür silinmiyor")
	play.drag(PackedVector2Array([Vector2(0.6, 0.1), Vector2(-0.6, 0.1)]))
	t.release()
	check(t.mask.covered_cells() >= before * 0.97, "dışarıdan sürükleyince de kuru kömür duruyor")
	while not t.mask.is_empty():
		t.undo()

	# --- serum damlaları
	t.select(Treatment.Tool.SERUM)
	for x: float in [0.3, -0.3]:
		t.press(Vector2(x, 0.0))
		t.release()
	t.select(Treatment.Tool.SPONGE)
	play.drag(PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.2, 0.0)]))
	t.release()
	for i in 60:
		t.advance(0.016)
	check(t.drops.count() == 1 and t.drops.at[0].x < 0.0, "sünger yalnızca değdiği damlayı alıyor")

	# --- hız
	t.mask.clear()
	t.mask.kind = MaskLayer.Kind.CLAY
	t.mask.stroke(Vector2(-0.4, 0.7), Vector2(0.4, 0.7), 0.14)
	var clock := Time.get_ticks_usec()
	for i in 60:
		t._wipe(Vector2(-0.3 + i * 0.01, 0.7), Vector2(-0.2 + i * 0.01, 0.7))
		t.mask.upload()
	var ms := (Time.get_ticks_usec() - clock) / 60000.0
	print("       hızlı silme karesi %.2f ms" % ms)
	check(ms < 8.0, "işlem süresi 60 FPS bütçesine sığıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


## Burun yolunu maske bitene kadar tekrar siler; geçiş sayısını döndürür.
func passes(play: TestPlayer) -> int:
	for i in 10:
		play.drag(TestPlayer.nose_path())
		t.release()
		if t.mask.is_empty():
			return i + 1
	return 99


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
