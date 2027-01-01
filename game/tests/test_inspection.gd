extends SceneTree
## Tepsi, büyüteç ve gözenek sayacı; gerçek fare olaylarıyla.
## Çalıştırma: godot --headless --path game --script res://tests/test_inspection.gd

var _failed := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 5:
		await process_frame
	root.size = Vector2i(1920, 1080)          # Penceresiz modda sahne yüklenince sıfırlanıyor
	await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var view: Inspection = studio.get_node("Inspection")
	var play := TestPlayer.new(t)
	check(not view.visible, "başta kapalı")

	var expected := play.make_dry_mask()
	var drawn := t.mask.snapshot()
	print("       ızgara / doku kopyası aynı mı: ", t.mask._image().get_data() == t.mask.texture.get_image().get_data())
	play.peel_off()
	t.set_process(true)
	t.release()
	await create_timer(0.3).timeout
	check(not view.visible, "parça düşerken henüz açılmıyor")
	await create_timer(0.75).timeout
	check(view.visible, "maske kopunca tepsi açılıyor")
	var same := MaskLayer.new()
	same.restore(drawn)
	check(t.mask.is_empty() and view.piece.texture.get_image().get_data() == same._image().get_data(), "tepsideki şekil sürülen şekille birebir aynı")
	await create_timer(2.2).timeout
	check(view.shown_count == expected and expected > 40, "sayaç örtülen gözenek sayısında duruyor (%d)" % view.shown_count)
	check(view._count.text.begins_with(str(expected)), "sayı ekranda yazıyor")
	var wrong := 0
	for id in view.piece.pore_ids:
		var px := view.tray_point(t.pores.points[id])
		if not Rect2(Vector2.ZERO, Inspection.TRAY).has_point(px) or not view.face_point(px).is_equal_approx(t.pores.points[id]):
			wrong += 1
	check(wrong == 0, "bütün gözenekler tepsinin içinde")

	# --- mercek
	var origin := view._tray.global_position
	var spot := view.tray_point(t.pores.points[view.piece.pore_ids[0]])
	await motion(origin + spot)
	await create_timer(0.5).timeout
	check(view._shown_at.distance_to(spot) < 3.0, "mercek işaretçiyi izliyor")
	check(view._glass.material.get_shader_parameter("bead_count") > 0, "mercekte tıkaçlar var")
	await click(origin + spot)
	check(view.is_open(), "merceğin içine tıklamak kapatmıyor")
	await motion(origin - Vector2(5, 5))
	check(Rect2(Vector2.ZERO, Inspection.TRAY).has_point(view.lens_at), "mercek tepsinin dışına çıkmıyor")

	# --- arkaya girdi sızmıyor
	var cam: CameraRig = studio.get_node("Camera")
	var zoom := cam.zoom
	await button(origin + spot, true, MOUSE_BUTTON_WHEEL_UP)
	check(cam.zoom == zoom, "açıkken tekerlek arkadaki yüzü yakınlaştırmıyor")
	check(t.mask.is_empty(), "açıkken yüze maske sürülmüyor")

	# --- kapanış
	await click(Vector2(20, 540))
	await create_timer(0.4).timeout
	check(not view.visible, "merceğin dışına tıklayınca kapanıyor")
	play = TestPlayer.new(t)
	play.nose_mask()
	check(not t.mask.is_empty(), "kapandıktan sonra yeni maske sürülebiliyor")
	check(t.pores.under(t.mask).is_empty(), "temizlenen gözenekler yeniden sayılmıyor")
	t.dip()
	play.drag(PackedVector2Array([Vector2(-0.3, 0.74), Vector2(0.3, 0.74)]))
	t.release()
	var fresh := t.pores.under(t.mask).size()
	check(fresh > 0 and fresh < t.pores.points.size() - expected, "yeni bölgenin gözenekleri sayılıyor (%d)" % fresh)
	view.open(PeeledPiece.new(t.mask, PackedInt32Array(), t.pores.texture))
	check(view._count.text == "bu bölge zaten temiz", "temiz bölgede sıfır yerine açıklama yazıyor")
	await create_timer(0.8).timeout
	view.close()
	await create_timer(0.4).timeout

	# --- küçük ve büyük parça tepsiye sığıyor; Esc kapatıyor
	for wide in [false, true]:
		t.mask.clear()
		var r := 0.8 if wide else 0.02
		for i in 9 if wide else 1:
			t.mask.stroke(Vector2(-r, 0.8 - i * 0.18), Vector2(r, 0.8 - i * 0.18), 0.12)
		view.open(PeeledPiece.new(t.mask, t.pores.under(t.mask), t.pores.texture))
		var box := view.piece.bounds
		var fits := Rect2(Vector2(60, 60), Inspection.TRAY - Vector2(120, 120))
		check(fits.has_point(view.tray_point(box.position)) and fits.has_point(view.tray_point(box.end)), "%s parça tepsiye sığıyor" % ["küçük", "büyük"][int(wide)])
		await create_timer(0.8).timeout
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		root.push_input(esc, true)
		await create_timer(0.4).timeout
		check(not view.visible, "Esc kapatıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func click(p: Vector2) -> void:
	await motion(p)
	await button(p, true)
	await button(p, false)


func button(p: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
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


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
