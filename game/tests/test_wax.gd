extends SceneTree
## Kaş ağdası: sürme, bant, çekme, geri alma.
## Çalıştırma: godot --headless --path game --script res://tests/test_wax.gd

const DT := 1.0 / 60.0

var _failed := 0
var _hints: Array[String] = []
var _sounds: Array[String] = []
var t: Treatment
var w: Wax
var b: Brows


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 5:
		await process_frame
	t = studio.get_node("Treatment")
	t.set_process(false)
	w = t.wax
	b = t.brows
	var hud: Hud = studio.get_node("Hud")
	t.hint.connect(func(text: String) -> void: _hints.append(text))
	t.sounded.connect(func(name: String) -> void: _sounds.append(name))
	t.open_section(Treatment.Section.BROWS)

	# --- sürme
	t.select(Treatment.Tool.WAX)
	check(hud._pot.visible and hud._pot.texture_normal.resource_path.ends_with("agda_kabi.png") and t.wax_stick.visible and b.guide, "ağda kabı, çubuk ve şekil çizgisi görünüyor")
	t.press(under(0.3, 1.0))
	check(not t._pressed or w.is_clean(), "batırmadan sürülmüyor")
	check("çubuğu ağdaya batır" in _hints, "batırması söyleniyor")
	t.release()
	spread(1.0)
	check(w.coat_at(under(0.35, 1.0)) >= Wax.COATED and t._undo.size() == 1, "ağda sürülüyor, tek geri alma adımı")
	var hit := 0
	for i in 200:
		var x := lerpf(Brows.SHAPE[0][0], Brows.SHAPE[-1][0], i / 199.0)
		var e := Brows.edges(x)
		hit += int(w.coat_at(Vector2(x, (e.x + e.y) * 0.5)) > 0.0)
	t.press(Vector2(0.2, 0.62))
	t.move(Vector2(0.5, 0.65))
	t.release()
	for i in 200:
		var x := lerpf(0.15, 0.54, i / 199.0)
		var e := Brows.edges(x)
		hit += int(w.coat_at(Vector2(x, (e.x + e.y) * 0.5)) > 0.0)
	check(hit == 0, "kaşın üstünden geçince bile kaşa bulaşmıyor")
	t.undo()

	# --- ağda dururken
	t.select(Treatment.Tool.PLUCK)
	t.press(under(0.35, 1.0))
	check(not t._pressed and "önce ağdayı bantla al" in _hints, "ağdalı tüy cımbızla çekilmiyor")
	t.open_section(Treatment.Section.SKIN)
	check(t.section == Treatment.Section.BROWS, "ağda dururken sekme değişmiyor")

	# --- bant
	t.select(Treatment.Tool.STRIP)
	t.advance(DT)
	check(w._strip.visible and w.ghost, "bant işaretçiyi izliyor")
	t.press(Vector2(-0.35, 0.60))
	check(not w.laid and "önce ağdayı sür" in _hints, "ağdasız yere bant konmuyor")
	var at := Vector2(0.345, 0.59)
	t.press(at)
	t.release()
	check(w.laid and w.pressed == 0.0, "bant konuyor")
	t.press(at)
	t.move(at + Vector2(0.6, 0.0))
	t.release()
	check(w.laid and w.lift == 0.0, "yapışmadan çekilmiyor")
	rub(at)
	check(w.pressed >= 1.0 and "yapis" in _sounds, "bastırınca yapışıyor")
	var steps := t._undo.size()
	var expected := caught(1.0)
	pull(at, 0.35, 0.45)
	check(w.laid and w.lift > 0.1 and b.plucked() > 0 and b.plucked() < expected, "yarıda bırakınca bant kalktığı yerde duruyor (%d / %d)" % [b.plucked(), expected])
	t.press(w._tip())
	check(t._pressed, "kalkan ucundan yeniden tutuluyor")
	drag(w._tip(), w._tip() + Vector2(0.6, 0.0), 0.4)
	check(w.detached and not w.laid and "bant" in _sounds, "bant kopuyor")
	check(b.plucked() == expected and expected >= 8, "hızlı çekince ağdalı tüylerin hepsi çıkıyor (%d)" % b.plucked())
	check(w._caught.size() == expected and w._hairs.visible, "tüyler bandın arkasında görünüyor")
	t.release()
	check(w.is_clean(), "bant ağdayı da götürüyor")
	check(t.character.face_material.get_shader_parameter("flush_count") == 1, "cilt hafif pembeleşiyor")
	for i in 90:
		t.advance(DT)
	check(w.ghost and w._strip.visible and not w._falling, "bant düşüyor, yenisi hazır")
	for i in 700:
		t.advance(DT)
	check(t.character.face_material.get_shader_parameter("flush_count") == 0, "pembelik sönüyor")

	# --- geri alma
	check(t._undo.size() == steps + 2, "iki çekiş iki adım")
	t.undo()
	t.undo()
	check(b.plucked() == 0 and w.laid and w.pressed >= 1.0 and w.lift == 0.0, "geri alınca tüyler, ağda ve bant geri geliyor")
	t.advance(DT)
	check(w.coat_at(under(0.35, 1.0)) >= Wax.COATED, "ağda tabakası da geri geliyor")

	# --- yavaş çekiş, öbür yön
	pull(at + Vector2(0.17, 0.0), -0.75, 3.0)
	t.release()
	check(b.plucked() < expected and b.plucked() > expected / 3 and "daha hızlı çekersen tüy kalmaz" in _hints, "yavaş çekince bazı tüyler kalıyor (%d / %d)" % [b.plucked(), expected])
	var left_one := -1
	for i in b.total():
		if not b.is_gone(i) and b.roots[i].x > 0.17 and Brows.edges(b.roots[i].x).y > b.roots[i].y:
			left_one = i
	t.select(Treatment.Tool.BRUSH)
	t.press(Vector2(0.15, 0.58))
	for i in 60:
		t.move(Vector2(0.15 + 0.007 * i, 0.60 + 0.05 * sin(i * 0.8)))
	t.release()
	t.select(Treatment.Tool.PLUCK)
	var c := b.curve(left_one)
	t.press(c[4])
	t.move(c[4] + (c[6] - c[0]).normalized() * 0.08)
	t.release()
	check(b.is_gone(left_one), "kalan tüy cımbızla alınıyor")

	# --- küçük artık kilitlemiyor
	t.select(Treatment.Tool.WAX)
	t.dip()
	t.press(Vector2(0.05, 0.6))
	t.release()
	t.select(Treatment.Tool.STRIP)
	t.press(Vector2(0.05, 0.6))
	t.release()
	check(w.laid, "tek damla ağdaya da bant konuyor")
	rub(Vector2(0.05, 0.6))
	pull(Vector2(-0.1, 0.6), 0.75, 0.4)
	t.release()
	check(w.is_clean(), "damla temizleniyor")
	t.open_section(Treatment.Section.SKIN)
	check(t.section == Treatment.Section.SKIN, "temizlenince sekme değişiyor")
	t.open_section(Treatment.Section.BROWS)

	# --- bütün yüz yalnız ağdayla
	for side: float in [1.0, -1.0]:
		t.select(Treatment.Tool.WAX)
		spread(side)
		strip_off(Vector2(0.345 * side, 0.59))
		t.select(Treatment.Tool.WAX)
		t.dip()
		t.press(Vector2(0.17 * side, Brows.edges(0.17).x + 0.02))
		for i in 32:
			var x := 0.17 + 0.01 * i
			t.move(Vector2(x * side, Brows.edges(x).x + 0.02))
		t.release()
		strip_off(Vector2(0.32 * side, 0.70))
	t.select(Treatment.Tool.WAX)
	t.dip()
	t.press(Vector2(-0.11, 0.58))
	t.move(Vector2(0.11, 0.58))
	t.move(Vector2(0.11, 0.61))
	t.move(Vector2(-0.11, 0.61))
	t.release()
	strip_off(Vector2(0.0, 0.595))
	check(b.plucked() == b.total() and "kaşlar tertemiz" in _hints, "beş bantla bütün taşan tüyler alınabiliyor (%d / %d)" % [b.plucked(), b.total()])

	# --- hız
	var clock := Time.get_ticks_usec()
	for i in 50:
		w.stroke(Vector2(0.2, 0.55), Vector2(0.22, 0.55))
	var ms := (Time.get_ticks_usec() - clock) / 50000.0
	print("       bir darbe %.2f ms" % ms)
	check(ms < 6.0, "sürmek akıcı")
	w.clear()
	t.advance(DT)
	check(w.is_clean() and not w._coat_mesh.visible, "bakım bitince artık kalmıyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func under(x: float, side: float) -> Vector2:
	return Vector2(x * side, Brows.edges(x).y - 0.032)


func spread(side: float) -> void:
	t.dip()
	t.press(under(0.17, side))
	for i in 37:
		t.move(under(0.17 + 0.01 * i, side))
	t.release()


## Bandın altında kalan ağdalı tüy sayısı.
func caught(_side: float) -> int:
	var n := 0
	for i in b.total():
		var q := (b.roots[i] - w._center).rotated(-w._angle)
		n += int(absf(q.x) <= Wax.LENGTH * 0.45 and absf(q.y) <= Wax.WIDTH * 0.5 and w.coat_at(b.roots[i]) >= Wax.COATED)
		n += int(absf(q.x) > Wax.LENGTH * 0.45 and absf(q.x) <= Wax.LENGTH * 0.5 and absf(q.y) <= Wax.WIDTH * 0.5 and w.coat_at(b.roots[i]) >= Wax.COATED)
	return n


func rub(at: Vector2) -> void:
	t.press(at)
	for i in 30:
		t.move(at + Vector2(0.12 * sin(i * 0.7), 0.0))
	t.release()


func pull(from: Vector2, way: float, seconds: float) -> void:
	t.press(from)
	drag(from, from + Vector2(way, 0.0), seconds)
	if not w.detached:
		t.release()


func drag(a: Vector2, z: Vector2, seconds: float) -> void:
	var n := int(seconds / DT)
	for i in n:
		t.move(a.lerp(z, float(i + 1) / n))
		t.advance(DT)


func strip_off(at: Vector2) -> void:
	t.select(Treatment.Tool.STRIP)
	t.press(at)
	t.release()
	rub(at)
	pull(at - Vector2(0.17, 0.0), 0.85, 0.4)
	t.release()


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
