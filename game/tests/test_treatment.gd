extends SceneTree
## Çalıştırma: godot --headless --path game --script res://tests/test_treatment.gd

var _failed := 0
var _hints: Array[String] = []


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 5:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var play := TestPlayer.new(t)
	t.hint.connect(func(text: String) -> void: _hints.append(text))

	# --- sürme
	t.select(Treatment.Tool.CHARCOAL)
	t.press(Vector2(0, 0.2))
	t.release()
	check(t.mask.is_empty() and "spatulayı kaba batır" in _hints, "batırmadan maske sürülmüyor")
	t.dip()
	t.press(Vector2(-0.4, 0.0))
	t.move(Vector2(0.4, 0.75))
	t.release()
	var gap := false
	for i in 41:
		var p := Vector2(-0.4, 0.0).lerp(Vector2(0.4, 0.75), i / 40.0)
		if t.mask.allow[_cell(p)] >= 0.99 and t.mask.thickness_at(p) < 0.5:
			gap = true
	check(not gap, "tek karelik hızlı harekette bile darbede boşluk yok")
	t.undo()
	check(t.mask.is_empty(), "geri al darbeyi kaldırıyor")
	t.redo()
	check(not t.mask.is_empty(), "yinele darbeyi geri getiriyor")
	t.undo()

	play.nose_mask()
	check(t.mask.covered_cells() > 500, "burun maskesi oluştu (%d hücre)" % t.mask.covered_cells())
	for spot: Array in [["burun delikleri", Vector2(0.076, -0.006)], ["burun delikleri (sol)", Vector2(-0.076, -0.006)]]:
		check(t.mask.thickness_at(spot[1]) < 0.5, spot[0] + " açıkta")
	var before := t.mask.covered_cells()
	t.dip()
	for path: Array in [[Vector2(0.2, 0.38), Vector2(0.45, 0.38)], [Vector2(-0.25, -0.31), Vector2(0.25, -0.31)], [Vector2(1.0, 0.9), Vector2(1.0, -0.6)]]:
		play.drag(PackedVector2Array(path))
		t.release()
	check(t.mask.thickness_at(Vector2(0.33, 0.38)) < 0.5, "göz korunuyor")
	check(t.mask.thickness_at(Vector2(0.0, -0.31)) < 0.5, "dudak korunuyor")
	check(t.mask.thickness_at(Vector2(1.0, 0.0)) < 0.5, "yüzün dışına sürülemiyor")
	for i in 3:
		t.undo()
	check(t.mask.covered_cells() == before, "üç geri almadan sonra maske aynı")

	# --- ıslak soyma
	t.select(Treatment.Tool.PEEL)
	var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	play.drag(PackedVector2Array([rim, rim + Vector2(-0.5, -0.5)]))
	t.release()
	check(t.fold_dir == Vector2.ZERO and "henüz kurumadı" in _hints, "ıslak maske soyulmuyor")

	# --- kurutma
	t.select(Treatment.Tool.FAN)
	play.wave(0.6)
	var edge_dry := 0.0
	var core_dry := 0.0
	var edge_n := 0
	var core_n := 0
	for i in t.mask.thick.size():
		if t.mask.thick[i] >= 0.5:
			if t.mask._inner[i] < 0.2:
				edge_dry += t.mask.dry[i]; edge_n += 1
			elif t.mask._inner[i] > 0.7:
				core_dry += t.mask.dry[i]; core_n += 1
	check(edge_dry / edge_n > core_dry / core_n * 1.2, "kenar ortadan önce kuruyor (%.2f / %.2f)" % [edge_dry / edge_n, core_dry / core_n])
	var seconds := 0.6
	while t.mask.dry_fraction() < Treatment.READY and seconds < 20.0:
		play.wave(0.2)
		seconds += 0.2
	check(seconds >= 2.5 and seconds <= 5.5, "burun maskesi %.1f sn'de kuruyor (hedef 3-5)" % seconds)

	# --- soyma
	var pore_ids := [PackedInt32Array()]
	t.peeled.connect(func(piece: PeeledPiece) -> void: pore_ids[0] = piece.pore_ids)
	var expected := t.pores.under(t.mask).size()
	t.select(Treatment.Tool.PEEL)
	rim = t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	play.drag(PackedVector2Array([rim, rim + Vector2(-0.25, -0.25)]))
	var part := t.lifted
	check(part > 0.02 and part < 0.8, "kısmi çekmede kısmi soyulma (%%%d)" % (part * 100))
	t.release()
	check(t.fold_dir != Vector2.ZERO and not t.detached, "bırakınca parça kalkık kalıyor")
	var tip := rim + Vector2(-0.25, -0.25)
	play.drag(PackedVector2Array([tip, tip + Vector2(-0.6, -0.75)]))
	check(t.detached, "sonuna kadar çekince maske kopuyor")
	t.set_process(true)
	t.release()
	await create_timer(1.0).timeout
	check(pore_ids[0].size() == expected and expected > 40, "gözenek sayısı kaplanan alandan (%d)" % expected)
	check(t.mask.is_empty() and not t.busy and t.fold_dir == Vector2.ZERO, "soyma sonrası yüz temiz, yeni maskeye hazır")

	# --- hız
	t.set_process(false)
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	t.press(Vector2(0, 0.7))
	var clock := Time.get_ticks_usec()
	for i in 60:
		t.mask.stroke(Vector2(-0.1 + i * 0.003, 0.7), Vector2(-0.05 + i * 0.003, 0.68), Treatment.BRUSH_SIZES[2])
		t.mask.upload()
	var stroke_ms := (Time.get_ticks_usec() - clock) / 60000.0
	clock = Time.get_ticks_usec()
	for i in 30:
		t.mask.blow(Vector2(0, 0.7), Treatment.FAN_RADIUS, 0.001)
		t.mask.upload()
	var blow_ms := (Time.get_ticks_usec() - clock) / 30000.0
	print("       darbe %.2f ms, yelpaze adımı %.2f ms" % [stroke_ms, blow_ms])
	check(stroke_ms < 6.0 and blow_ms < 8.0, "işlem süresi 60 FPS bütçesine sığıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func _cell(p: Vector2) -> int:
	var c := MaskLayer.plane_to_cell(p).round()
	return int(c.y) * MaskLayer.N + int(c.x)


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
