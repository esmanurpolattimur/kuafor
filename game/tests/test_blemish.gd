extends SceneTree
## Sivilce sıkma.
## Çalıştırma: godot --headless --path game --script res://tests/test_blemish.gd

var _failed := 0
var _hints: Array[String] = []
var _sounds: Array[String] = []
var t: Treatment
var b: Blemishes


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	var turn := Clients.LIST.find(Clients.LIST.filter(func(c: Array) -> bool: return c[0] == "Melis")[0])
	Clients.turn = turn
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await create_timer(0.3).timeout
	check(game.treatment.blemishes.count() == 0, "menüdeki yüzde sivilce yok")
	await game.start()
	t = game.treatment
	b = t.blemishes
	t.set_process(false)
	t.hint.connect(func(text: String) -> void: _hints.append(text))
	t.sounded.connect(func(name_: String) -> void: _sounds.append(name_))
	var face: ShaderMaterial = t.character.face_material
	check(b.count() == 9 and face.get_shader_parameter("blemish_count") == 9, "Melis dokuz sivilceyle geliyor")
	check(Clients.score(t) == Vector2i(0, 1), "başta istek yerine gelmedi")

	# --- yerler
	var clear := true
	var apart := INF
	b.appear(Blemishes.MAX)
	for i in b.count():
		clear = clear and t.mask.allows(b.at[i]) and t.makeup.on_face(b.at[i])
		for j in i:
			apart = minf(apart, b.at[i].distance_to(b.at[j]))
	check(clear, "hepsi ciltte; göz, dudak ve kaştan uzak")
	check(b.plug_at.size() > 35 and Array(b.plug_at).all(func(p: Vector2) -> bool: return t.mask.allows(p) and absf(p.x) < 0.16), "burunda bir sürü küçük gözenek var (%d)" % b.plug_at.size())
	check(apart > Blemishes.REACH, "aralarında halkanın sığacağı yer var (%.2f)" % apart)
	b.appear(9, turn)

	# --- alet
	var zoom := t.camera.zoom
	var hud: Hud = game.hud
	check(hud._slots[Treatment.Tool.EXTRACT].visible and hud._slots[Treatment.Tool.EXTRACT].get_index() == 0, "sivilce aleti cilt rafının başında")
	hud._slots[Treatment.Tool.EXTRACT].pressed.emit()
	check(t.tool == Treatment.Tool.EXTRACT and t.extractor.visible and t.camera.zoom > zoom, "alet seçilince kamera yaklaşıyor")
	t.press(Vector2(0.28, 0.20))
	check(not t._pressed and "halkayı beyaz ucun üstüne koy" in _hints, "boş yerde sıkmıyor, ne yapılacağını söylüyor")

	# --- küçük: tek sıkma
	var small := pick(false)
	t.press(b.at[small] + Vector2(0.03, 0.0))
	step(0.3)
	check(t._shown.distance_to(b.at[small]) < 0.005, "halka sivilcenin üstüne oturuyor")
	t.release()
	check(b.core[small] == 1.0 and b.thread[small] == 0.0 and not t._undo, "erken bırakınca içi geri çekiliyor")
	check("içi çıkana kadar basılı tut" in _hints, "basılı tutması söyleniyor")
	t.press(b.at[small])
	step(0.5)
	t.move(b.at[small] + Vector2(0.14, 0.0))
	check(b.held < 0 and b.core[small] == 1.0, "uzağa kayınca halka çıkıyor")
	t.release()
	t.press(b.at[small])
	step(1.5)
	check(b.core[small] == 0.0 and b.thread[small] == 1.0 and b.red[small] == 1.0, "basılı tutunca içi çıkıyor")
	check(_sounds.count("patla") == 1, "çıkarken bir kez ses geliyor")
	t.release()
	check(b.popped() == 1 and b.cleaned() == 0, "silinene kadar temiz sayılmıyor")
	t.undo()
	check(b.popped() == 0 and b.core[small] == 1.0, "geri alınıyor")
	t.redo()
	check(b.popped() == 1, "yineleniyor")
	t.release()
	var red := b.red[small]
	step(2.0)
	check(b.red[small] == red, "silinmeden iyileşmeye başlamıyor")

	# --- büyük: iki sıkma
	var big := pick(true)
	squeeze_once(big)
	check(b.core[big] == 0.5 and "biraz daha var, bir kez daha sık" in _hints, "büyük sivilce ilk sıkmada yarılanıyor")
	squeeze_once(big)
	check(b.core[big] == 0.0, "ikinci sıkmada boşalıyor")

	# --- silme
	t.select(Treatment.Tool.SWAB)
	check(t.camera.zoom > zoom, "çubuğa geçince kamera yerinde kalıyor")
	check(hud._body.text == Hud.SKIN_SWAB, "çubuğun ciltteki işi anlatılıyor")
	dab(small)
	check(b.thread[small] == 0.0 and b.cleaned() == 1, "pamuklu çubuk çıkanı siliyor")
	t.undo()
	check(b.thread[small] == 1.0, "silme geri alınıyor")
	t.redo()
	t.select(Treatment.Tool.SPONGE)
	check(is_equal_approx(t.camera.zoom, zoom), "başka alette kamera geri çekiliyor")
	t.press(b.at[big])
	t.release()
	check(b.cleaned() == 2, "nemli sünger de siliyor")

	# --- iyileşme
	step(3.0)
	check(b.red[small] < 0.95 and b.red[small] > Blemishes.SCAR, "kızarıklık yavaşça sönüyor (%.2f)" % b.red[small])
	t.select(Treatment.Tool.SERUM)
	t.press(b.at[small])
	step(0.6)
	t.release()
	t.select(Treatment.Tool.ROLLER)
	var at := b.at[small]
	t.press(at + Vector2(0.12, 0.10))
	for k in 6:
		for target: Vector2 in [at - Vector2(0.10, 0.08), at + Vector2(0.10, 0.08)]:
			t.move(target)
			step(0.25)
	t.release()
	check(b.red[small] == 0.0, "yedirilen serum kızarıklığı alıyor")
	for i in 30:
		step(1.0)
	check(is_equal_approx(b.red[big], Blemishes.SCAR) and b.swell[big] == 0.0, "serumsuz hafif bir pembelik kalıyor")

	# --- öbür aletlerle
	t.select(Treatment.Tool.NONE)
	var left := b.nearest(Vector2(0, 0))
	for i in 3:
		t.mask.stroke(b.at[left], b.at[left], 0.10)
	t.select(Treatment.Tool.EXTRACT)
	t.press(b.at[left])
	check(not t._pressed and b.held < 0, "maskenin altındaki sivilce sıkılmıyor")
	t.mask.clear()

	# --- burun: bastırarak gezdirme
	t.press(b.plug_at[0])
	step(0.1)
	t.release()
	check(b.plugs_out() == 0 and Array(b.plug_thread).max() == 0.0, "kısa dokunuş gözenekleri boşaltmıyor")
	t.press(b.plug_at[0])
	step(1.0)
	var first := b.plugs_out()
	check(first > 0 and first < 20, "halkanın altındakiler birlikte çıkıyor (%d)" % first)
	check(_sounds.count("pit") > 0, "küçük sesler geliyor")
	t.release()
	t.undo()
	check(b.plugs_out() == 0, "burun tek adımda geri alınıyor")
	t.redo()
	glide_nose(1.0)
	check(b.plugs_out() == b.plug_at.size(), "gezdirince hepsi boşalıyor (%d / %d)" % [b.plugs_out(), b.plug_at.size()])

	# --- çubuktan alete dönünce
	t.select(Treatment.Tool.NONE)
	t.select(Treatment.Tool.EXTRACT)
	var seen := t._sought
	t.select(Treatment.Tool.SWAB)
	t.select(Treatment.Tool.EXTRACT)
	check(t._sought == seen, "bakılan yerde iş kaldıysa kamera kıpırdamıyor")
	for i in b.count():
		if b.at[i].distance_to(seen) < 0.35:
			while b.core[i] > 0.0:
				squeeze_once(i)
	t.select(Treatment.Tool.SWAB)
	t._sought = seen                 # kamera kendiliğinden ilerlemeden çubuğa geçilmiş gibi
	t.select(Treatment.Tool.EXTRACT)
	check(b.nearest(seen, 0.35) < 0 and t._sought != seen and b.nearest(t._sought, 0.35) >= 0, "iş bittiyse sıradaki sivilceye gidiyor")

	# --- hepsi
	for i in b.count():
		while b.core[i] > 0.0:
			squeeze_once(i)
	_hints.clear()
	t.press(Vector2(0.4, 0.0))
	check("sıkılacak sivilce kalmadı" in _hints, "bitince söylüyor")
	t.select(Treatment.Tool.SWAB)
	for i in b.count():
		dab(i)
	check(not "cilt temizlendi, serum kızarıklığı alır" in _hints, "burun silinmeden bitmiyor")
	glide_nose(0.0)
	check(b.all_clear() and not b.is_messy(), "çubuk burnu da temizliyor")
	check(b.cleaned() == 9 and "cilt temizlendi, serum kızarıklığı alır" in _hints and "temiz" in _sounds, "hepsi temizlenince kutlanıyor")
	check(Clients.comment(t) == Clients.ALL_DONE, "Melis memnun")
	t.set_process(true)
	await game.finish()
	var rows := game.menus._steps.get_children().map(func(row: Node) -> String: return (row.get_child(1) as Label).text)
	check("sivilceler temizlendi" in rows and "burun gözenekleri sıkıldı" in rows, "sonuç ekranında yazıyor")

	# --- sonraki müşteri
	await game.restart()
	check(game.treatment.blemishes.count() in [3, 4, 5] and game.treatment.blemishes.cleaned() == 0, "sonraki müşteri kendi sivilceleriyle geliyor")
	print("SONUÇ: %s" % ("BAŞARILI" if _failed == 0 else "%d HATA" % _failed))
	quit(mini(_failed, 1))


func pick(large: bool) -> int:
	for i in b.count():
		if b.core[i] >= 1.0 and (b.size[i] > Blemishes.LARGE) == large:
			return i
	return -1


func squeeze_once(i: int) -> void:
	t.select(Treatment.Tool.EXTRACT)
	t.press(b.at[i])
	step(1.6)
	t.release()


## Burnu yukarıdan aşağı satır satır tarar; wait: her durakta bekleme (sn).
func glide_nose(wait: float) -> void:
	t.press(Vector2(0.0, 0.10))
	for row in 8:
		for k in 7:
			t.move(Vector2((-0.15 + 0.05 * k) * (1.0 if row % 2 else -1.0), 0.32 - 0.042 * row))
			step(wait)
	t.release()


func dab(i: int) -> void:
	t.press(b.at[i] + Vector2(0.06, 0.0))
	t.move(b.at[i])
	t.release()


func step(seconds: float) -> void:
	for i in int(seconds * 60.0):
		t.advance(1.0 / 60.0)


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("[%s] %s" % ["tamam" if ok else "HATA", what])
