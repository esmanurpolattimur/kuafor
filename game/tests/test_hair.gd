extends SceneTree
## Saç: açılma, 360 derece dönüş, boy, boya, fırça, düzleştirme, dalga, bukle, topuz, geri alma, sonuç; bir de iple kaş alma.
## Çalıştırma: godot --headless --path game --script res://tests/test_hair.gd

var _failed := 0
var game: Game
var t: Treatment
var h: Hair
var heard := ""
var sounds := []


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	Settings.path = "user://test_sac.cfg"
	DirAccess.remove_absolute(Settings.path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.4)
	root.size = Vector2i(1920, 1080)
	await wait(0.1)
	Clients.turn = Clients.LIST.find(Clients.LIST.filter(func(c: Array) -> bool: return c[0] == "Ece")[0])
	await game.start()
	await wait(0.2)
	t = game.treatment
	h = t.hair
	t.hint.connect(func(text: String) -> void: heard = text)
	t.sounded.connect(func(name_: String) -> void: sounds.append(name_))
	check(not h.is_open and not h._strands.visible, "bakımda saç tokalı duruyor")
	check(Clients.comment(t) == Clients.NONE_DONE, "başta istek yerine gelmedi")

	# --- iple kaş alma
	t.open_section(Treatment.Section.BROWS)
	t.select(Treatment.Tool.THREAD)
	check(t.thread.visible, "ip elde görünüyor")
	var brows := t.brows
	var full := left_hairs()
	var strays := brows.strays_total()
	stroke([Vector2(0.0, 0.52), Vector2(0.0, 0.66)])
	check(heard == "kaşı beyaz kalemle çevirirsen içi korunur", "çizgi yoksa uyarıyor")
	check(left_hairs() < full, "ip iki kaşın arasındaki tüyleri alıyor (%d -> %d)" % [full, left_hairs()])
	check("cek" in sounds, "çekme sesi geliyor")
	t.undo()
	check(left_hairs() == full, "ipin aldığı geri geliyor")
	t.redo()
	check(left_hairs() < full, "yineleniyor")
	t.undo()
	# Kaş çizgisinin içi korunur: izin verilen yer yalnızca başıboş tüyler
	var inside := 0
	outline(-1.0)
	outline(1.0)
	t.select(Treatment.Tool.THREAD)
	for i in brows.total():
		inside += int(not t.wax.allows(brows.roots[i]))
	for x in range(-60, 61, 5):
		stroke([Vector2(x / 100.0, 0.44), Vector2(x / 100.0, 0.80)])
	var left := 0
	for i in brows.total():
		left += int(not brows.is_gone(i) and not t.wax.allows(brows.roots[i]))
	check(inside > 100 and left == inside, "beyaz çizginin içindeki tüyler duruyor (%d / %d)" % [left, inside])
	check(brows.strays_gone() > strays * 0.65, "dışarıdaki tüyler alındı (%d -> %d)" % [strays, brows.strays_gone()])

	# --- raftaki her aletin adı, simgesi ve açıklaması var (ekrandaki sırayı test_brow_lash denetler)
	var order := []
	for row: Array in Hud.TOOLS:
		order.append(row[0])
	for shelf: Array in Hud.ON_SHELF:
		check(shelf.all(func(id: int) -> bool: return id in order), "raftaki aletler listede")

	# --- saç açılıyor
	t.open_section(Treatment.Section.HAIR)
	check(h.is_open and not t.character.eyes_closed, "saç sekmesi tokaları açıyor, gözler açık")
	await wait(1.6)
	check(h._strands.visible and h._loose >= 1.0, "saç döküldü")
	check(t.camera.zoom < 1.0, "kamera saç sığsın diye uzaklaştı (%.2f)" % t.camera.zoom)
	check(game.hud.mirror.wide, "ayna bütün saçı gösteriyor")
	check(h.look() == -1, "baştaki saç kendi hâlinde")
	t.select(Treatment.Tool.HAIRBRUSH)
	stroke([Vector2(0.0, -0.3)])
	check(heard == "saçın üstünde gezdir", "yüzün ortasında fırça uyarıyor")
	var rough := mean(h.frizz)
	cover()
	check(mean(h.frizz) < rough - 0.25, "fırça kabarığı yatırıyor (%.2f -> %.2f)" % [rough, mean(h.frizz)])

	# --- şekillendirici
	for look: int in [Hair.Look.STRAIGHT, Hair.Look.WAVE, Hair.Look.CURL]:
		t.select(Treatment.Tool.STRAIGHTEN + look)
		cover(4)
		check(h.look() == look, "%s: saç biçimi değişti (dalga %.2f bukle %.2f kabarık %.2f)" % [["düz", "dalga", "bukle"][look], mean(h.wave), mean(h.curl), mean(h.frizz)])
	check(t.hair.styled, "saç yapıldı sayılıyor")
	var curl := mean(h.curl)
	t.undo()
	check(mean(h.curl) < curl, "bukle geri alınıyor")
	t.redo()
	check(is_equal_approx(mean(h.curl), curl), "bukle yineleniyor")
	t.select(Treatment.Tool.HAIRBRUSH)
	cover()
	check(mean(h.curl) < curl and mean(h.wave) > 0.05, "fırça bukleyi dalgaya açıyor (%.2f)" % mean(h.curl))

	# --- basılı tutunca da şekil alır
	t.select(Treatment.Tool.STRAIGHTEN)
	var held := mean(h.wave) + mean(h.curl)
	t.press(Vector2(0.85, 0.3))
	check(t.motion_sound() == "hava", "şekillendirici üflüyor")
	await wait(0.5)
	t.release()
	check(mean(h.wave) + mean(h.curl) < held, "dururken de sıcak hava işliyor")

	# --- hazırlık çizimi erken kesilince 3B baş ekranda kalmaz
	t.turn._warm = 90
	t.turn.advance(0.016, 0.0, true)
	t.turn.advance(0.016, 0.0, false)
	check(not t.turn._head.visible, "sekme erken kapanınca 3B baş görünmüyor")

	# --- 360 derece dönüş
	var turn := t.turn
	t.select(Treatment.Tool.HAIRBRUSH)
	check(t.wants_turn(Vector2(0.0, 0.1)) and t.wants_turn(Vector2(2.0, 0.0)), "yüzden ve boşluktan tutunca döner")
	check(not t.wants_turn(Vector2(0.85, 0.2)), "saçın üstünde alet çalışır")
	check(game.hud._turns.visible and not game.hud._single.visible, "çevirme düğmeleri saç sekmesinde")
	await wait(0.3)
	check(not turn._shown and t.character.face.visible and brows.visible, "önden bakışta portre duruyor")
	await drag_empty(0.5)
	check(turn.yaw > 0.3 and turn._head.visible, "boşluğu sürükleyince döndü (%.2f)" % turn.yaw)
	check(not t.character.face.visible and not brows.visible and not t.lashes.visible, "dönünce yerini 3B baş aldı")
	turn.push = 1.0
	var total := 0.0
	var last := turn.yaw
	for i in 260:
		turn.advance(0.016, 0.0, true)
		total += absf(wrapf(turn.yaw - last, -PI, PI))
		last = turn.yaw
	turn.push = 0.0
	check(total > TAU, "tam tur atıyor (%.0f derece)" % rad_to_deg(total))
	turn._speed = 0.0
	turn.yaw = PI
	h._look_again()
	var n := 20
	check(is_equal_approx(h._down[n].x, -h._down3[n].x), "arkadan bakınca sağ sol yer değiştiriyor")
	check(h.touches(Vector2(0.0, 0.3)), "arkada saç kafanın ortasında da var")
	var nape := mean(h.wave)
	t.select(Treatment.Tool.WAVE)
	stroke([Vector2(0.0, 1.0), Vector2(0.0, -0.6)])
	check(mean(h.wave) > nape, "arkadaki saç da şekilleniyor")
	t.open_section(Treatment.Section.LIPS)
	await wait(1.2)
	check(turn.yaw == 0.0 and t.character.face.visible and brows.visible, "başka bölüme geçince öne dönüyor")
	t.open_section(Treatment.Section.HAIR)
	await wait(1.6)

	# --- boy
	var middle := lowest()
	t.select(Treatment.Tool.LENGTH)
	check(game.hud._hair_box.visible, "boy seçenekleri panelde")
	t.set_hair_length(2)
	check(lowest() < middle - 0.3, "uzun saç daha aşağı iniyor (%.2f -> %.2f)" % [middle, lowest()])
	t.set_hair_length(0)
	check(lowest() > middle + 0.3 and sounds.back() == "makas", "kısa saç çenede bitiyor (%.2f)" % lowest())
	t.undo()
	check(h.length == 2, "boy geri alınıyor")
	t.undo()
	check(h.length == 1 and is_equal_approx(lowest(), middle), "eski boyuna dönüyor")

	# --- boya
	t.select(Treatment.Tool.DYE)
	await wait(0.1)
	check(Hair.DYES.size() == 14 and game.hud._shade_row.get_child_count() == 14, "on dört saç rengi panelde")
	check(h.color_index() == 0, "başta kestane")
	t.set_shade(10)
	stroke([Vector2(0.85, -0.2), Vector2(0.85, -0.8)])
	h.advance(0.016, 0.0)
	check(h._average.w > 0.0 and h.color_index() == 0, "yalnız uçlar boyanabiliyor")
	check(h._roots.w < 0.05, "uçlar boyanınca saç derisi renk almıyor (%.3f)" % h._roots.w)
	t.undo()
	h.advance(0.016, 0.0)
	check(h._average.w == 0.0, "boya geri alınıyor")
	t.dye_all()
	h.advance(0.016, 0.0)
	check(h.color_index() == 10 and h._average.w == 1.0, "bütün saç pembe")
	check((t.character.face_material.get_shader_parameter("hair_dye") as Vector4).w == 1.0, "tokalı saç da boyanıyor")

	# --- topuz
	t.select(Treatment.Tool.BUN)
	stroke([Vector2(0.9, -0.6), Vector2(0.9, 0.2)])
	check(h.bun_share() > 0.05 and not h.tied, "bir yanı toplamak yetmiyor (%.2f)" % h.bun_share())
	check(heard == "kalan saçı da tepeye topla", "kalanı da istiyor")
	for x: float in [-0.9, -0.6, 0.6, 0.9, 0.3, -0.3, 0.0]:
		stroke([Vector2(x, -0.9), Vector2(x * 0.9, 0.5), Vector2(x * 0.3, 1.4)])
		if h.tied:
			break
	check(h.tied and "lastik" in sounds, "topuz bağlandı (%.2f)" % h.bun_share())
	await wait(1.0)
	check(h._band.visible and h.gathered[0] >= 1.0, "lastik topuzda")
	t.select(Treatment.Tool.CURL)
	var before := mean(h.curl)
	stroke([Vector2(0.0, 1.5), Vector2(0.1, 1.4)])
	check(heard.begins_with("önce topuzu çöz") and is_equal_approx(before, mean(h.curl)), "topuzluyken şekillendirici çalışmıyor")
	t.open_section(Treatment.Section.LIPS)
	await wait(0.3)
	check(h.is_open and h._strands.visible, "topuz öbür bölümlerde de duruyor")
	check(t.camera.zoom >= 1.0, "kamera öbür bölümde yakın")

	# --- sonuç
	await game.finish()
	await wait(0.3)
	check(game.menus.compare.wide, "sonuç karesi saçı da alıyor")
	var card := labels(game.menus._result_card)
	check(card.contains("topuz yapıldı") and card.contains("saç boyandı"), "sonuçta topuz ve boya yazıyor")
	check(Clients.comment(t) == Clients.SOME_DONE, "eyeliner eksik, müşteri yarı memnun")
	game.menus.resume_pressed.emit()
	await wait(0.3)
	t.open_section(Treatment.Section.HAIR)
	t.select(Treatment.Tool.BUN)
	for x: float in [0.0, -0.6, 0.6, -0.9, 0.9]:
		stroke([Vector2(x * 0.3, 1.6), Vector2(x, 0.2), Vector2(x, -0.9)])
	check(not h.tied and h.bun_share() < 0.1, "aşağı çekince çözülüyor (%.2f)" % h.bun_share())
	t.open_section(Treatment.Section.SKIN)
	await wait(1.4)
	check(not h._strands.visible and h._cover == 0.0, "bakıma dönünce saç yine tokalı")

	# --- süre
	h.set_open(true, true)
	var start := Time.get_ticks_usec()
	for i in 30:
		h.shape(Vector2(0.8, 0.2), Vector2(0.82, 0.1), i % 3, 0.016)
		h.advance(0.016, 0.0)
	var ms := (Time.get_ticks_usec() - start) / 30000.0
	check(ms < 12.0, "şekillendirme karesi %.1f ms" % ms)
	DirAccess.remove_absolute(Settings.path)
	# --- aynı hareket yavaş ve hızlı bilgisayarda aynı sonucu verir
	var shares := []
	for fps: int in [30, 150]:
		var h := Hair.new()
		root.add_child(h)
		h.wave.fill(0.0)
		for k in fps:
			h.shape(Vector2(0.9, 0.8).lerp(Vector2(0.9, -0.9), float(k) / fps), Vector2(0.9, 0.8).lerp(Vector2(0.9, -0.9), (k + 1.0) / fps), Hair.Look.WAVE, 1.0 / fps)
		shares.append(Array(h.wave).reduce(func(sum: float, v: float) -> float: return sum + v, 0.0))
		h.queue_free()
	check(shares[1] > 10.0 and absf(shares[0] / shares[1] - 1.0) < 0.06, "şekil alma hızı kare hızına bağlı değil (30 / 150 FPS: %.0f / %.0f)" % shares)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(_failed)


## Aleti iki yandaki saçın her yerinden geçirir.
func cover(times := 1) -> void:
	for k in times:
		for x: float in [0.1, 0.35, 0.6, 0.78, 0.95, 1.05]:
			for side: float in [-1.0, 1.0]:
				stroke([Vector2(x * side, 1.35), Vector2(x * side, 0.9)] if x < 0.5 else [Vector2(x * side, 1.3), Vector2(x * side, -1.0)])


## Parmağı ya da fareyi boşlukta sürükler.
func drag_empty(units: float) -> void:
	t.turn.grab()
	for i in 10:
		t.turn.drag(units / 10.0, 0.016)
		await process_frame
	t.turn.let_go()


func lowest() -> float:
	var y := 9.0
	for p in h._down3:
		y = minf(y, p.y)
	return y


func mean(list: PackedFloat32Array) -> float:
	var sum := 0.0
	for v in list:
		sum += v
	return sum / list.size()


func outline(side: float) -> void:
	t.select(Treatment.Tool.PENCIL)
	for k in 81:
		var a := TAU * k / 80.0
		var x := lerpf(0.122, 0.575, 0.5 - 0.5 * cos(a))
		var e := Brows.edges(x)
		var p := Vector2(x * side, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.002) * pow(absf(sin(a)), 0.45) * signf(sin(a)))
		if k == 0:
			t.press(p)
		t.move(p)
	t.release()


func left_hairs() -> int:
	return t.brows.total() - t.brows.plucked()


func labels(node: Node) -> String:
	var text := ""
	for l: Label in node.find_children("*", "Label", true, false):
		text += l.text + "\n"
	return text


## Zaman kare kare ilerler ki basılı tutunca çalışan aletler de işlesin.
func stroke(points: Array) -> void:
	t.press(points[0])
	for i in range(1, points.size()):
		for k in range(1, 9):
			t.move((points[i - 1] as Vector2).lerp(points[i], k / 8.0))
			if t.tool in [Treatment.Tool.STRAIGHTEN, Treatment.Tool.WAVE, Treatment.Tool.CURL]:
				t.advance(0.016)
	t.release()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, text: String) -> void:
	print("  [tamam] " if ok else "  [HATA] ", text)
	if not ok:
		_failed += 1
