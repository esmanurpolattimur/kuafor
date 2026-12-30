extends SceneTree
## Kaş alma ve ipek kirpik aşamaları.
## Çalıştırma: godot --headless --path game --script res://tests/test_brow_lash.gd

var _failed := 0
var _hints: Array[String] = []
var t: Treatment
var hud: Hud


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 5:
		await process_frame
	t = studio.get_node("Treatment")
	hud = studio.get_node("Hud")
	var who: Character = studio.get_node("Character")
	var cam: CameraRig = studio.get_node("Camera")
	var face := who.face_material
	t.hint.connect(func(text: String) -> void: _hints.append(text))

	# --- sekmeler
	check(shelf() == Hud.ON_SHELF[0], "cilt sekmesinde bakım aletleri")
	check(not t.brows._hairs.visible, "aşamaya girmeden yüzde fazladan tüy yok")
	await click(hud._tabs[1])
	check(t.section == Treatment.Section.BROWS and shelf() == Hud.ON_SHELF[1] and cam.zoom == Treatment.CLOSE_UP, "kaş sekmesi: aletler ve yakınlaşma")
	for i in 5:
		await process_frame
	check(hud._next.disabled and hud._previous.disabled, "az aletli sekmede oklar kapalı")
	check(hud._tabs[1].button_pressed and not hud._tabs[0].button_pressed, "seçili sekme işaretli")
	await click(hud._tabs[1])
	check(hud._tabs[1].button_pressed, "aynı sekmeye basmak seçimi bozmuyor")

	# --- yerleşim: tüyler kaşın dışında, birbirinden ayırt edilebilir
	var b := t.brows
	var outside := true
	for p in b.roots:
		outside = outside and not Brows.in_shape(p)
	check(outside and b.total() == 34, "taşan tüylerin hepsi çizginin dışında (%d)" % b.total())

	# --- kaş
	await click(hud._slots[Treatment.Tool.PLUCK])
	check(t.tool == Treatment.Tool.PLUCK and t.tweezers.visible and b.guide, "cımbız ve şekil çizgisi görünüyor")
	var c := b.curve(20)
	t.press(c[4])
	check(not t._pressed and "önce kaşı fırçayla tara" in _hints, "taranmamış tüy çekilmiyor")
	t.press(Vector2(0.34, 0.655))
	check(not t._pressed and "kaşın kendi şekli bozulmasın" in _hints, "kaşın kendisi korunuyor")
	t.press(Vector2(0.0, 0.85))
	check(not t._pressed and "çizginin dışındaki bir tüyü tut" in _hints, "boş cilde basınca yol gösteriyor")
	t.select(Treatment.Tool.BRUSH)
	for side: float in [-1.0, 1.0]:
		t.press(Vector2(0.02 * side, 0.58))
		for i in 60:
			t.move(Vector2((0.02 + 0.0095 * i) * side, 0.62 + 0.06 * sin(i * 0.8)))
		t.release()
	check(Array(b._combed).min() >= Brows.COMBED, "fırça bütün tüyleri kaldırıyor (%.2f)" % Array(b._combed).min())
	t.select(Treatment.Tool.PLUCK)
	c = b.curve(20)
	var way := (c[6] - c[0]).normalized()
	t.press(c[4])
	check(b.held >= 0, "tüy tutuluyor")
	t.move(c[4] + way * 0.02)
	check(b.plucked() == 0, "az çekince kopmuyor")
	t.release()
	check(b.held < 0 and b.plucked() == 0, "bırakınca tüy yerinde kalıyor")
	var steps := t._undo.size()
	pull(b, 20)
	check(b.plucked() == 1 and t._undo.size() == steps + 1, "çekince kopuyor, tek geri alma adımı")
	await create_timer(0.2).timeout
	check(face.get_shader_parameter("spot_count") == 1, "çekilen yer hafif pembeleşiyor")
	t.undo()
	check(b.plucked() == 0, "geri alınca tüy geri geliyor")
	t.redo()
	check(b.plucked() == 1, "yinele çalışıyor")
	var missed := 0
	for i in b.total():
		if b._gone[i] == 0:
			pull(b, i)
			missed += int(b._gone[i] == 0)
	check(missed == 0, "cımbız hep nişan alınan tüyü alıyor (%d kaçtı)" % missed)
	check(b.plucked() == b.total() and "kaşlar tertemiz" in _hints, "bütün tüyler alınabiliyor (%d / %d)" % [b.plucked(), b.total()])

	# --- kirpik: sıra
	await click(hud._tabs[2])
	check(shelf() == Hud.ON_SHELF[2] and not b.guide, "kirpik sekmesi: ped, ipek, yelpaze, fırça")
	var l := t.lashes
	var left := Lashes.root_at(5, 1.0)
	await click(hud._slots[Treatment.Tool.LASH])
	check(hud._pot.visible and hud._length_box.visible and not hud._size_box.visible, "tutkal ve boy seçimi görünüyor")
	t.press(left)
	check("önce göz pedini yerleştir" in _hints and l.count() == 0, "ped olmadan takılmıyor")
	t.select(Treatment.Tool.PAD)
	t.press(Vector2(0.0, 0.0))
	check("pedi kirpiklerin altına yerleştir" in _hints and not l.has_pads(), "ped yalnızca göz altına konuyor")
	t.press(Vector2(-0.33, 0.30))
	check(l.pads[0] and not l.pads[1] and who.eyes_closed, "ped yerleşiyor, gözler kapanıyor")
	t.select(Treatment.Tool.LASH)
	t.press(left)
	check("demeti tutkala batır" in _hints and l.count() == 0, "tutkalsız yapışmıyor")
	await click(hud._pot)
	check(l.glue == Lashes.GLUE_DIP, "tutkala batırılıyor")
	await click(hud._lengths[3])
	t.press(left)
	t.release()
	check(l.count() == 1 and l._size[5] == 3 and l.glue == Lashes.GLUE_DIP - 1, "seçilen boyda demet yapışıyor")
	t.press(left)
	t.release()
	check(l.count() == 1 and l.glue == Lashes.GLUE_DIP - 1, "aynı yere ikinci kez yapışmıyor")
	await click(hud._lengths[0])
	t.press(left)
	t.release()
	check(l._size[5] == 0 and l.count() == 1, "başka boy seçince demet değişiyor")
	t.undo()
	check(l._size[5] == 3, "geri alınca eski boy geliyor")
	t.press(Lashes.root_at(PER, 1.0))
	check(l.count() == 1, "pedsiz göze takılmıyor")
	t.release()
	t.select(Treatment.Tool.PAD)
	t.press(Vector2(0.33, 0.30))
	t.select(Treatment.Tool.LASH)
	steps = t._undo.size()
	t.dip()
	t.press(Lashes.root_at(PER, 1.0))
	for slot in range(PER, PER + 14):
		t.move(Lashes.root_at(slot + 1, 1.0))
	t.release()
	check(l.count() == 9 and l.glue == 0 and t._undo.size() == steps + 1, "sürükleyince tutkal bitene kadar sıra sıra yapışıyor (%d)" % l.count())
	for i in 6:
		t.dip()
		for slot in PER * 2:
			if l._size[slot] < 0:
				t.press(Lashes.root_at(slot, 1.0))
				t.release()
	check(l.count() == PER * 2, "iki göz de doluyor (%d)" % l.count())

	# --- kurutma ve tarama
	t.toggle_eyes()
	check(who.eyes_closed and "önce tutkalı kurut" in _hints, "tutkal yaşken gözler açılmıyor")
	t.select(Treatment.Tool.BRUSH)
	t.press(left)
	check(not t._pressed, "yaşken taranmıyor")
	t.select(Treatment.Tool.FAN)
	t.set_process(false)
	t.move(Vector2(0, 0.35))
	t.press(Vector2(0, 0.35))
	var seconds := 0.0
	while l.is_wet() and seconds < 20.0:
		seconds += 1.0 / 60.0
		t.move(Vector2(0.33 * sin(seconds * 2.0), 0.35) + Vector2(0.10, 0.12) * sin(seconds * TAU / 0.4))
		t.advance(1.0 / 60.0)
	t.release()
	t.set_process(true)
	check(seconds > 1.0 and seconds < 9.0, "yelpaze tutkalı kurutuyor (%.1f sn)" % seconds)
	check(t.mask.is_empty(), "yelpaze cilde dokunmuyor")
	_hints.clear()
	t.toggle_eyes()
	check(who.eyes_closed and "önce göz pedlerini çıkar" in _hints, "ped takılıyken gözler açılmıyor")
	t.select(Treatment.Tool.BRUSH)
	check(not l.is_tidy(), "yeni takılan demetler biraz çapraz")
	for pass_no in 4:
		for side: float in [-1.0, 1.0]:
			t.press(Vector2(0.18 * side, 0.32))
			for i in 20:
				t.move(Vector2((0.18 + 0.017 * i) * side, 0.32))
			t.release()
	check(l.is_tidy(), "fırça hizaya getiriyor")
	t.select(Treatment.Tool.PAD)
	t.press(Vector2(-0.33, 0.30))
	t.press(Vector2(0.33, 0.30))
	await click(hud._eye_button)
	check(not l.has_pads() and not who.eyes_closed, "pedler çıkınca gözler açılıyor")
	await create_timer(0.7).timeout
	check(is_equal_approx(l._set[0].material.get_shader_parameter("lids"), who.lids), "ipek kirpikler göz kapağını izliyor")
	var rise := Lashes.root_at(7, 0.0).y - Lashes.root_at(7, 1.0).y
	check(rise > 0.05, "açık gözde kirpik dibi kapakla yükseliyor")

	# --- hız: bir demet takınca yalnız o yeniden kurulur
	var clock := Time.get_ticks_usec()
	for i in 20:
		l._changed[i] = true
		l.advance(0.016, face, 0.0, 0.0, Vector2.ZERO, false, 0)
	var ms := (Time.get_ticks_usec() - clock) / 20000.0
	print("       bir demeti yeniden kurma %.2f ms" % ms)
	check(ms < 4.0, "takma anı akıcı kalıyor")

	# --- cilde dönüş
	await click(hud._tabs[0])
	for i in 5:
		await process_frame
	check(not hud._next.disabled, "cilt sekmesinde ok yeniden etkin")
	check(cam.zoom == 1.0 and shelf() == Hud.ON_SHELF[0], "cilt sekmesine dönülüyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


const PER := Lashes.PER_EYE


func pull(b: Brows, i: int) -> void:
	var c := b.curve(i)
	t.press(c[4])
	t.move(c[4] + (c[6] - c[0]).normalized() * 0.08)
	t.release()


func shelf() -> Array:
	var ids := []
	for id: int in hud._slots:
		if hud._slots[id].visible:
			ids.append(id)
	return ids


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
