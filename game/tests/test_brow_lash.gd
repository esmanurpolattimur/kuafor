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
	await click(hud._tabs[1])
	check(t.section == Treatment.Section.BROWS and shelf() == Hud.ON_SHELF[1] and cam.zoom == Treatment.CLOSE_UP, "kaş sekmesi: aletler ve yakınlaşma")
	for i in 5:
		await process_frame
	check(not hud._next.disabled and hud._previous.disabled, "yedi aletli sekmede sağ ok açık")
	check(hud._tabs[1].button_pressed and not hud._tabs[0].button_pressed, "seçili sekme işaretli")
	await click(hud._tabs[1])
	check(hud._tabs[1].button_pressed, "aynı sekmeye basmak seçimi bozmuyor")

	# --- teller: kaşın tamamı tek tek tellerden oluşuyor
	var b := t.brows
	var right := true
	for i in b.total():
		right = right and Brows.in_shape(b.roots[i]) == (b.stray[i] == 0)
	check(right and b.total() == 2 * (Brows.FULL + Brows.LOOSE) and b.strays_total() == 2 * Brows.LOOSE, "%d telin %d'i kaşın dışında" % [b.total(), b.strays_total()])
	check(b._mesh.instance_count == b.total(), "her tel ayrı çiziliyor")

	var untouched := b.snapshot()

	# --- cımbız: istenen tel, kaşın içinden de
	await click(hud._slots[Treatment.Tool.PLUCK])
	check(t.tool == Treatment.Tool.PLUCK and t.tweezers.visible, "cımbız elde")
	t.press(Vector2(0.0, 0.85))
	check(not t._pressed and "bir kaş telini ucundan tut" in _hints, "boş cilde basınca yol gösteriyor")
	t.set_process(false)
	var inner := b.nearest(Vector2(0.34, 0.655))
	t.move(Vector2(0.34, 0.655))
	for i in 30:
		t.advance(0.05)
	check(b._aimed.size() == 1 and b._aimed[0] == inner, "cımbızın ucundaki tel parlıyor")
	t.press(Vector2(0.34, 0.655))
	check(b.held == inner and b.stray[inner] == 0, "kaşın içindeki tel de tutuluyor")
	var way := (b.curve(inner)[6] - b.curve(inner)[0]).normalized()
	t.move(Vector2(0.34, 0.655) + way * 0.02)
	check(b.plucked() == 0, "az çekince kopmuyor")
	t.release()
	check(b.held < 0 and b.plucked() == 0 and not b.is_gone(inner), "bırakınca tel yerinde kalıyor")
	var steps := t._undo.size()
	pull(b, inner)
	check(b.plucked() == 1 and t._undo.size() == steps + 1, "çekince kopuyor, tek geri alma adımı")
	t.advance(0.02)
	check(face.get_shader_parameter("spot_count") == 1, "çekilen yer hafif pembeleşiyor")
	t.undo()
	check(b.plucked() == 0, "geri alınca tel geri geliyor")
	t.redo()
	check(b.plucked() == 1, "yinele çalışıyor")
	t.undo()
	var missed := 0
	for i in range(0, b.total(), 9):
		if not pull(b, i):
			missed += 1
	check(missed == 0, "kaşın her yerinden tek tek tel alınıyor (%d denemede %d kaçtı)" % [ceili(b.total() / 9.0), missed])
	var last := b.plucked()
	for i in Treatment.HISTORY:
		t.undo()
	check(b.plucked() == last - Treatment.HISTORY, "son %d işlem geri alınabiliyor" % Treatment.HISTORY)
	b.restore(untouched)
	t._undo.clear()

	# --- tarama: teller fırçanın yönüne yatar
	t.select(Treatment.Tool.BRUSH)
	var before_ := b._angle.duplicate()
	brush(1.0, 0.13)
	var up := lean(b)
	check(up > 1.1 and before_ != b._angle, "yukarı tarayınca teller kalkıyor (%.2f)" % up)
	steps = t._undo.size()
	brush(1.0, -0.13)
	check(lean(b) < up - 0.5, "aşağı tarayınca yatıyor (%.2f)" % lean(b))
	var made := 0
	while made < 24 and not is_equal_approx(lean(b), up):
		t.undo()
		made += 1
	check(is_equal_approx(lean(b), up), "tarama geri alınıyor")

	# --- makas
	t.select(Treatment.Tool.SCISSORS)
	check(t.scissors.visible and t._blades.size() == 2, "makas elde")
	var spot := Vector2(0.33, Brows.edges(0.33).x + 0.010)
	t.move(spot)
	for i in 40:
		t.advance(0.05)
	var marked := b._aimed.duplicate()
	check(marked.size() >= 3 and absf(t._blades[0].rotation.z) > 0.1, "kesilecek teller parlıyor (%d), ağız açık" % marked.size())
	steps = t._undo.size()
	t.press(spot)
	t.advance(0.01)
	check(b.trimmed() == marked.size() and absf(t._blades[0].rotation.z) < 0.05, "parlayan teller kesiliyor, ağız kapanıyor")
	var short := true
	for i: int in marked:
		short = short and b._kept[i] < 1.0 and b._kept[i] > Brows.STUB - 0.001
	check(short and b.plucked() == 0, "teller kökünde kalıyor, yalnız kısalıyor")
	check(b._falling.size() == marked.size(), "kesilen uçlar düşüyor")
	t.release()
	check(t._undo.size() == steps + 1, "kesim tek geri alma adımı")
	t.undo()
	check(b.trimmed() == 0, "kesim geri alınıyor")
	t.press(spot)
	for i in 40:
		t.move(spot + Vector2(0.004 * i, 0.0))
		t.advance(0.02)
	t.release()
	check(b.trimmed() > marked.size(), "basılı tutup ilerleyince kesmeyi sürdürüyor (%d)" % b.trimmed())
	t.undo()

	# --- beyaz kalem
	await click(hud._slots[Treatment.Tool.PENCIL])
	check(t.pencil.visible and hud._line_box.visible and hud._erase.disabled and t.line.is_empty(), "kalem elde, hazır çizgi yok")
	t.press(Vector2(0.3, 0.2))
	check(not t._pressed and "çizgiyi kaşın çevresine çek" in _hints, "kalem yalnız kaş çevresinde çiziyor")
	draw(1.0, 60)
	check(t.line._strokes.size() == 1 and t.line.closed == 0 and not hud._erase.disabled, "yarım çizgi kalıyor, bir yeri çevirmiyor")
	check(t.wax.allows(Vector2(0.34, 0.655)), "açık çizgi kaşı korumuyor")
	t.undo()
	check(t.line.is_empty(), "çizgi geri alınıyor")
	draw(1.0, 80)
	check(t.line.closed > 300 and "çizgi kapandı, içi ağdadan korunur" in _hints, "çizgi kapanınca içi korunuyor (%d)" % t.line.closed)
	check(not t.wax.allows(Vector2(0.34, 0.655)) and t.wax.allows(Vector2(-0.34, 0.655)) and t.wax.allows(Vector2(0.34, 0.58)), "koruma yalnız çevrilen kaşta")
	await click(hud._erase)
	check(t.line.is_empty() and t.wax.allows(Vector2(0.34, 0.655)), "çizgiyi sil düğmesi çalışıyor")
	t.undo()
	check(not t.line.is_empty() and not t.wax.allows(Vector2(0.34, 0.655)), "silme geri alınıyor")

	# --- çevre temizliği
	t.select(Treatment.Tool.PLUCK)
	for round_ in 3:
		for i in b.total():
			if b.stray[i] == 1 and not b.is_gone(i):
				pull(b, i)
	check(b.is_clean() and "kaşların çevresi tertemiz" in _hints, "bütün dağınık tüyler alınabiliyor (%d / %d)" % [b.strays_gone(), b.strays_total()])
	var clock_ := Time.get_ticks_usec()
	for i in 30:
		b.nearest(Vector2(0.3, 0.65))
	var find_ms := (Time.get_ticks_usec() - clock_) / 30000.0
	clock_ = Time.get_ticks_usec()
	for i in 30:
		b.comb(Vector2(0.3, 0.62), Vector2(0.302, 0.64 + 0.001 * (i % 2)))
	var comb_ms := (Time.get_ticks_usec() - clock_) / 30000.0
	print("       en yakın teli bulma %.2f ms, tarama %.2f ms" % [find_ms, comb_ms])
	check(find_ms < 5.0 and comb_ms < 5.0, "tellerle uğraşmak akıcı")
	t.set_process(true)
	t._undo.clear()

	# --- kirpik: sıra
	await click(hud._tabs[2])
	check(shelf() == Hud.ON_SHELF[2], "kirpik sekmesi: ped, ipek, yelpaze, fırça")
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


## İstenen teli ucundan tutup çeker; o tel koptuysa true.
func pull(b: Brows, i: int) -> bool:
	if b.is_gone(i):
		return true
	var c := b.curve(i)
	for at: Vector2 in [c[6], c[5], c[4], c[2], c[1], c[3], c[0]]:     # Tellerin üst üste bindiği yerde görünen ucu ara
		if b.nearest(at) == i:
			t.press(at)
			t.move(at + (c[6] - c[0]).normalized() * 0.08)
			t.release()
			return b.is_gone(i)
	return false


func brush(side: float, rise: float) -> void:
	t.select(Treatment.Tool.BRUSH)
	var y := 0.625 - rise * 0.5
	t.press(Vector2(0.13 * side, y))
	for k in 24:
		t.move(Vector2((0.13 + 0.018 * k) * side, y + rise))
		t.release()
		t.press(Vector2((0.13 + 0.018 * k) * side, y))
		if k == 23:
			t.release()


## Sağ kaşın gövdesindeki tellerin ortalama açısı.
func lean(b: Brows) -> float:
	var sum := 0.0
	var n := 0
	for i in b.total():
		if b.stray[i] == 0 and b.roots[i].x > 0.25 and b.roots[i].x < 0.42:
			sum += b._angle[i]
			n += 1
	return sum / n


func draw(side: float, count: int) -> void:
	t.select(Treatment.Tool.PENCIL)
	for k in count + 1:
		var a := TAU * k / 80.0
		var x := lerpf(0.120, 0.580, 0.5 - 0.5 * cos(a))
		var e := Brows.edges(x)
		var p := Vector2(x * side, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.007) * pow(absf(sin(a)), 0.45) * signf(sin(a)))
		if k == 0:
			t.press(p)
		t.move(p)
	t.release()


func shelf() -> Array:
	var ids := []
	for id: int in hud._slots:
		if hud._slots[id].visible:
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool: return hud._slots[a].get_index() < hud._slots[b].get_index())     # ekrandaki sıra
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
