extends SceneTree
## Makyaj: ürünlerin sürülmesi, yedirilmesi, silinmesi, geri alma, müşteri ve sonuç ekranı.
## Çalıştırma: godot --headless --path game --script res://tests/test_makeup.gd

var _failed := 0
var game: Game
var t: Treatment
var m: Makeup
var heard := ""


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	Settings.path = "user://test_makyaj.cfg"
	DirAccess.remove_absolute(Settings.path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.4)
	root.size = Vector2i(1920, 1080)      # Penceresiz çalışırken açılışta sıfırlanıyor
	await wait(0.1)
	Clients.turn = 2                       # Defne: çilleri yumuşasın, yanağı gül rengi olsun
	await game.start()
	await wait(0.3)
	t = game.treatment
	m = t.makeup
	t.hint.connect(func(text: String) -> void: heard = text)
	game.hud._show_client()
	check(game.hud._client.visible and game.hud._client_name.text == "Defne", "müşteri kartı açılışta görünüyor")
	game.hud.next_client()
	check(game.hud._client_name.text == "Selin", "başka müşteri seçiliyor")
	Clients.turn = 2
	await wait(0.1)
	check(game.hud._client.size.y < 340.0, "kart yazısı kadar yer kaplıyor (%.0f)" % game.hud._client.size.y)

	# --- ten
	t.open_section(Treatment.Section.BASE)
	t.select(Treatment.Tool.DOTS)
	await wait(0.5)
	check(not game.hud._client.visible, "alet seçilince kart çekiliyor")
	check(not t.character.eyes_closed, "fondöten gözler açıkken sürülüyor")
	check(game.hud._shade_box.visible and game.hud._shade_row.get_child_count() == 6, "altı fondöten tonu var")
	stroke([Vector2(-0.3, 0.05), Vector2(0.0, 0.25)])
	check(m.dot_at(Vector2(-0.3, 0.05)) > 0.5 and m.has_dots(), "nokta bırakıldı")
	check(m.dot_count() in [4, 5, 6], "sürükleyince aralıklı noktalar (%d)" % m.dot_count())
	check(m.base_at(Vector2(-0.3, 0.05)) == 0.0, "yedirilmeden örtmüyor")
	stroke([Vector2(0.0, -0.31)])
	check(heard == "noktaları cilde bırak" and m.dot_at(Vector2(0, -0.31)) == 0.0, "dudağa nokta konmuyor")
	t.select(Treatment.Tool.BUFF)
	check(game.hud._grade_box.visible, "örtücülük ve bitiş seçiliyor")
	t.set_coverage(0)
	scrub(Vector2(-0.3, 0.05), 4)
	var sheer := m.base_at(Vector2(-0.3, 0.05))
	check(sheer > 0.2 and sheer <= 0.41, "hafif örtme sınırında kalıyor (%.2f)" % sheer)
	check(m.dot_at(Vector2(-0.3, 0.05)) == 0.0, "fırça noktayı aldı")
	t.set_coverage(2)
	t.select(Treatment.Tool.DOTS)
	stroke([Vector2(-0.35, 0.0), Vector2(-0.25, 0.10)])
	t.select(Treatment.Tool.BUFF)
	scrub(Vector2(-0.3, 0.05), 6)
	check(m.base_at(Vector2(-0.3, 0.05)) > 0.6, "tam örtme daha yoğun (%.2f)" % m.base_at(Vector2(-0.3, 0.05)))
	check(m.base_at(Vector2(0.0, -0.31)) == 0.0, "dudak boyanmadı")
	var full := m.base_at(Vector2(-0.3, 0.05))
	t.undo()
	check(m.base_at(Vector2(-0.3, 0.05)) < full, "geri alınıyor")
	t.redo()
	check(is_equal_approx(m.base_at(Vector2(-0.3, 0.05)), full), "yineleniyor")

	# --- yanak
	t.open_section(Treatment.Section.CHEEKS)
	t.select(Treatment.Tool.BLUSH)
	for side: float in [-1.0, 1.0]:
		stroke([Vector2(0.32 * side, 0.03), Vector2(0.48 * side, 0.14)])
	t.select(Treatment.Tool.PUFF)
	for side: float in [-1.0, 1.0]:
		scrub(Vector2(0.40 * side, 0.09), 6)
	check(m.color_at(Vector2(0.40, 0.09)) > 0.12, "allık yedirildi (%.2f)" % m.color_at(Vector2(0.40, 0.09)))
	check(m.dot_at(Vector2(0.32, 0.03)) + m.dot_at(Vector2(0.48, 0.14)) < 0.1, "allık noktası kalmadı")
	check(m.worn().get(Treatment.Tool.BLUSH, -1) == 0, "gül allık sayıldı (%.2f)" % m.blush_share())

	# --- kontür ve aydınlatıcı
	t.select(Treatment.Tool.CONTOUR)
	var cheek := Vector2(-0.44, -0.06)
	stroke([Vector2(-0.52, 0.0), Vector2(-0.34, -0.12)])
	stroke([Vector2(0.52, 0.0), Vector2(0.34, -0.12)])
	stroke([Vector2(-0.3, 0.85), Vector2(0.3, 0.85)])
	var line := m.color_at(cheek)
	check(line > 0.25 and line <= 0.51, "kontür saydam bir gölge bırakıyor (%.2f)" % line)
	check(m.worn().has(Treatment.Tool.CONTOUR), "kontür sayıldı (%.2f)" % m.contour_share())
	var blushed := m.blush_share()
	t.undo()
	t.redo()
	check(is_equal_approx(m.blush_share(), blushed) and is_equal_approx(m.color_at(cheek), line), "kontür geri alınıp yineleniyor")
	t.select(Treatment.Tool.PUFF)
	scrub(cheek, 3)
	check(m.color_at(cheek) < line and m.color_at(cheek) > 0.02, "damla sünger kontürü yumuşatıyor (%.2f)" % m.color_at(cheek))
	t.select(Treatment.Tool.HIGHLIGHT)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			stroke([Vector2(0.34 * side, 0.20), Vector2(0.52 * side, 0.24)])
	check(m.glow_at(Vector2(0.42, 0.22)) > 0.25, "aydınlatıcı ışıltı bırakıyor (%.2f)" % m.glow_at(Vector2(0.42, 0.22)))
	check(m.worn().has(Treatment.Tool.HIGHLIGHT), "aydınlatıcı sayıldı (%.2f)" % m.glow_share())
	stroke([Vector2(0.0, -0.33)])
	check(heard == "cildin üstünde gezdir" and m.glow_at(Vector2(0, -0.33)) == 0.0, "aydınlatıcı dudağa sürülmüyor")

	# --- bakım ürünleri makyajın üstüne sürülmez, sünger siler
	t.open_section(Treatment.Section.SKIN)
	t.select(Treatment.Tool.CLAY)
	t.dip()
	t.press(Vector2(0, 0.7))
	check(heard == "önce makyajı nemli süngerle sil" and t.mask.is_empty(), "maske makyajlı yüze sürülmüyor")

	# --- göz
	t.open_section(Treatment.Section.EYES)
	t.select(Treatment.Tool.SHADOW)
	check(t.character.eyes_closed, "far için gözler kapanıyor")
	await wait(0.1)
	check(Makeup.SHADOWS.size() == 20 and game.hud._shade_row.get_child_count() == 20, "yirmi far rengi panelde")
	var tones := {}
	for shade: Array in Makeup.SHADOWS:
		tones[(shade[1] as Color).to_html()] = true
	check(tones.size() == 20, "yirmi rengin hepsi farklı")
	check(game.hud._shade_row.get_combined_minimum_size().x <= 420.0, "palet panele sığıyor (%.0f)" % game.hud._shade_row.get_combined_minimum_size().x)
	stroke([Vector2(0.0, -0.1)])
	check(heard == "farı göz kapağına sür", "far kapağın dışında uyarıyor")
	for i in 5:
		stroke([Vector2(0.20, 0.40), Vector2(0.46, 0.40)])
	var deep := m.color_at(Vector2(0.33, 0.40))
	check(deep > 0.5, "far üst üste koyulaşıyor (%.2f)" % deep)
	check(m.color_at(Vector2(0.33, 0.62)) == 0.0, "far kaşın üstüne çıkmıyor")
	var edge := Vector2(0.33, 0.465)
	var hard := m.color_at(edge)
	t.select(Treatment.Tool.BLEND)
	scrub(Vector2(0.33, 0.45), 4)
	check(m.color_at(edge) > hard, "geçiş fırçası kenarı eritiyor (%.2f -> %.2f)" % [hard, m.color_at(edge)])
	t.select(Treatment.Tool.SWAB)
	scrub(Vector2(0.48, 0.40), 3)
	check(m.color_at(Vector2(0.48, 0.40)) < 0.05, "çubuk farı alıyor")
	t.set_shade(0)
	t.select(Treatment.Tool.SHADOW)
	t.set_shade(6)                          # inci: metalik
	stroke([Vector2(-0.44, 0.40), Vector2(-0.22, 0.40)])
	check(m.glow_at(Vector2(-0.33, 0.40)) > 0.1, "sedefli far parlıyor (%.2f)" % m.glow_at(Vector2(-0.33, 0.40)))
	t.set_shade(0)
	for i in 6:
		stroke([Vector2(-0.46, 0.40), Vector2(-0.20, 0.40)])
	check(m.glow_at(Vector2(-0.33, 0.40)) < 0.1, "mat far sedefi örtüyor (%.2f)" % m.glow_at(Vector2(-0.33, 0.40)))

	# --- simli eyeliner
	t.select(Treatment.Tool.LINER)
	t.set_shade(1)
	stroke([Vector2(0.33, 0.60)])
	check(heard == "çizgiyi kirpik dibinden başlat" and m.liner.share() == 0.0, "eyeliner kirpik dibinden uzakta çizmiyor")
	for eye in 2:
		var lash := []
		for i in range(0, Eyeliner.STEPS, 3):
			lash.append(Eyeliner.base(eye * Eyeliner.STEPS + i, 1.0) + Vector2(0, 0.006))
		stroke(lash)
	check(m.liner.share() > 0.95, "iki göze boydan boya çizildi (%.2f)" % m.liner.share())
	check(m.worn().get(Treatment.Tool.LINER, -1) == 1, "altın sim sayıldı")
	check(m.liner.height[Eyeliner.STEPS - 2] > 0.0, "dış köşede kuyruk var")
	m.liner.advance(1.0, 0.0, Vector2.ZERO)
	check((m.liner.mesh as ArrayMesh).get_surface_count() == 1, "çizginin modeli kuruldu")
	var thin: float = m.liner.height[Eyeliner.STEPS + 20]
	var mid := Eyeliner.base(Eyeliner.STEPS + 20, 1.0)
	stroke([mid, mid + Vector2(0, 0.03)])
	check(m.liner.height[Eyeliner.STEPS + 20] > thin + 0.01, "yukarı çıkınca kalınlaşıyor")
	t.undo()
	check(is_equal_approx(m.liner.height[Eyeliner.STEPS + 20], thin), "eyeliner geri alınıyor")
	t.select(Treatment.Tool.SWAB)
	var drawn := m.liner.share()
	scrub(Eyeliner.base(10, 1.0), 1)
	check(m.liner.share() < drawn, "çubuk eyeliner'ı siliyor")
	t.select(Treatment.Tool.MASCARA)
	for i in 14:
		stroke([Vector2(0.20 + i * 0.022, 0.335), Vector2(0.20 + i * 0.022, 0.27)])
	check(m.coated() >= 18, "maskara kirpikleri kapladı (%d)" % m.coated())
	var coats := m.coated()
	t.undo()
	check(m.coated() < coats or m._coats != t._redo[-1].makeup.coats, "maskara geri alınıyor")
	t.redo()

	# --- dudak
	t.open_section(Treatment.Section.LIPS)
	check(not t.character.eyes_closed, "dudakta gözler yeniden açılıyor")
	t.select(Treatment.Tool.LIPSTICK)
	t.set_shade(0)
	for y: float in [-0.265, -0.29, -0.33, -0.36, -0.39]:
		stroke([Vector2(-0.19, y), Vector2(0.19, y)])
	check(m.color_at(Vector2(0, -0.36)) > 0.7, "ruj örtüyor")
	check(m.smudges() > 0, "ruj kenardan taşabiliyor (%d)" % m.smudges())
	t.select(Treatment.Tool.SWAB)
	for i in 2:
		for a in 40:
			var w := a * TAU / 40.0
			var w2 := (a + 1) * TAU / 40.0
			stroke([Vector2(cos(w) * 0.285, -0.318 + sin(w) * 0.125), Vector2(cos(w2) * 0.285, -0.318 + sin(w2) * 0.125)])
			stroke([Vector2(cos(w) * 0.255, -0.318 + sin(w) * 0.105), Vector2(cos(w2) * 0.255, -0.318 + sin(w2) * 0.105)])
	check(m.smudges() < 12, "çubuk taşanı temizledi (%d)" % m.smudges())
	check(m.color_at(Vector2(0, -0.36)) > 0.7, "çubuk dudağın içini silmedi")
	t.select(Treatment.Tool.GLOSS)
	stroke([Vector2(-0.15, -0.36), Vector2(0.15, -0.36)])
	check(m.gloss_at(Vector2(0, -0.36)) > 0.3 and m.gloss_at(Vector2(0, -0.50)) == 0.0, "parlatıcı yalnız dudakta")
	var worn := m.worn()
	check(worn.get(Treatment.Tool.LIPSTICK, -1) == 0, "kiraz ruj sayıldı")

	# --- bütün aletler boş yerde, her bölümde basınca hata vermiyor
	for section in Treatment.Section.size():
		t.open_section(section)
		for tool: int in Hud.ON_SHELF[section]:
			t.select(tool)
			stroke([Vector2(0.9, 0.9), Vector2(0.95, 0.95)])
	check(t.makeup.worn().size() >= 4, "boşa basmak makyajı bozmadı")

	# --- sonuç ekranı
	await game.finish()
	await wait(0.3)
	check(game.menus._client_name.text == "Defne", "sonuçta müşterinin adı")
	check(game.menus._comment.text in [Clients.ALL_DONE, Clients.SOME_DONE], "müşteri yorum yapıyor: " + game.menus._comment.text)
	check(game.menus._shades.text.contains("kiraz") and game.menus._shades.text.contains("gül"), "kullanılan renkler yazıyor: " + game.menus._shades.text)
	var card: Control = game.menus._result_card
	var room := root.get_visible_rect().size
	check(card.size.y * card.scale.y <= room.y, "sonuç kartı ekrana sığıyor (%.0f x %.2f, ekran %s, en az %s)" % [card.size.y, card.scale.y, room, card.get_combined_minimum_size()])
	game.menus.resume_pressed.emit()
	await wait(0.3)

	# --- sünger her şeyi siler
	t.open_section(Treatment.Section.SKIN)
	t.select(Treatment.Tool.SPONGE)
	for turn in 2:
		for i in 20:
			var y := 0.95 - i * 0.09
			stroke([Vector2(-0.7, y), Vector2(0.7, y)])
	check(not m.covers_face(), "nemli sünger makyajı siliyor")
	t.select(Treatment.Tool.SERUM)
	stroke([Vector2(0.3, 0.05)])
	check(t.drops.count() == 1, "silinince serum damlatılabiliyor")
	t.open_section(Treatment.Section.BASE)
	t.select(Treatment.Tool.DOTS)
	stroke([Vector2(0.0, 0.7)])
	check(heard == "önce serumu ruloyla yedir ya da süngerle sil", "ıslak serumun üstüne fondöten sürülmüyor")

	t.open_section(Treatment.Section.LIPS)
	t.select(Treatment.Tool.LIPSTICK)
	heard = ""
	stroke([Vector2(-0.1, -0.36), Vector2(0.1, -0.36)])
	check(heard == "" and m.color_at(Vector2(0, -0.36)) > 0.3, "yanaktaki serum ruja engel değil")

	# --- süre: en ağır fırça bir karede
	t.select(Treatment.Tool.NONE)
	var start := Time.get_ticks_usec()
	for i in 40:
		m._load = Vector2(50, 50)
		m.work_in(Vector2(-0.3, 0.3), Vector2(-0.27, 0.3), Makeup.BUFF_RADIUS)
		m.advance(0.0, 0.0, Vector2.ZERO)
	var ms := (Time.get_ticks_usec() - start) / 40000.0
	check(ms < 12.0, "yedirme karesi %.1f ms" % ms)
	DirAccess.remove_absolute(Settings.path)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(_failed)


func scrub(p: Vector2, turns: int) -> void:
	var path := []
	for i in turns * 8 + 1:
		path.append(p + Vector2.from_angle(i * TAU / 8.0) * 0.04)
	stroke(path)


func stroke(points: Array) -> void:
	t.press(points[0])
	for i in range(1, points.size()):
		for k in range(1, 5):
			t.move((points[i - 1] as Vector2).lerp(points[i], k / 4.0))
	t.release()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, text: String) -> void:
	print("  [tamam] " if ok else "  [HATA] ", text)
	if not ok:
		_failed += 1
