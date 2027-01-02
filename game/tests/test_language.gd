extends SceneTree
## Türkçe / İngilizce: eksik çeviri, anında geçiş, kayıt ve yazıların yerine sığması.
## Çalıştırma: godot --headless --path game --script res://tests/test_language.gd

const SAME := ["atelier", "serum", "matcha", "dil  ·  language", "Türkçe", "English"]    ## İki dilde aynı yazılanlar

var _failed := 0
var game: Game


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	Settings.path = "user://test_dil.cfg"          # Oyuncunun ayarlarına dokunmaz
	DirAccess.remove_absolute(Settings.path)

	# --- kaynak tarama: Türkçe harfli ya da ipucu olan her metnin İngilizcesi var
	var sources := {}
	for file in ["treatment", "brows", "lashes", "hud", "menus", "inspection", "compare", "jelly", "makeup", "clients", "hair", "brow_thread", "eyeliner", "head_turn"]:
		sources[file] = _code("res://scripts/%s.gd" % file)
	var missing := []
	var quoted := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var turkish := RegEx.create_from_string("[çğıöşüÇĞİÖŞÜâ]")
	var hints := RegEx.create_from_string("hint\\.emit\\((.*)\\)")
	var used := {}
	for file: String in sources:
		for line: String in sources[file].split("\n"):
			var is_hint := hints.search(line) != null
			for found in quoted.search_all(line):
				var text := found.get_string(1).c_unescape()
				used[text] = true
				if (is_hint or turkish.search(text)) and not Language.ENGLISH.has(text) and text not in SAME:
					missing.append(text)
	check(missing.is_empty(), "koddaki her Türkçe metnin İngilizcesi var %s" % [missing])
	var stale := Language.ENGLISH.keys().filter(func(key: String) -> bool: return not used.has(key))
	check(stale.is_empty(), "tabloda kullanılmayan çeviri yok %s" % [stale])
	var bad := []
	for key: String in Language.ENGLISH:
		var value: String = Language.ENGLISH[key]
		if value.strip_edges() == "" or turkish.search(value) or _marks(key) != _marks(value):
			bad.append(key)
	check(bad.is_empty(), "çeviriler dolu, sayı yerleri aynı %s" % [bad])

	# --- açılış
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.4)
	root.size = Vector2i(1920, 1080)
	await wait(0.1)
	var menus := game.menus
	check(TranslationServer.get_locale() == "tr" and shown(menus._first[Menus.Screen.MAIN]) == "bakıma başla", "oyun Türkçe açılıyor")
	await press("bakıma başla")
	await wait(0.4)
	var hud := game.hud
	var t := game.treatment

	# --- bakım sürerken geçiş
	t.select(Treatment.Tool.CHARCOAL)
	t.press(Vector2(0, 0.7))
	check(shown(hud._hint) == "spatulayı kaba batır", "ipucu Türkçe")
	await key(KEY_ESCAPE)
	await press("ayarlar")
	check(menus._options["language"][0].button_pressed, "seçili dil işaretli")
	await click(menus._options["language"][1])
	check(TranslationServer.get_locale() == "en" and menus._options["language"][1].button_pressed, "İngilizceye geçiyor")
	check(shown(menus._first[Menus.Screen.SETTINGS]) == "done" and shown(hud._title) == "charcoal mask" and shown(hud._hint) == "dip the spatula in the bowl",
			"menü, panel ve açık ipucu anında değişiyor")
	check(game.treatment == t and t.tool == Treatment.Tool.CHARCOAL, "bakım olduğu gibi sürüyor")
	var again := Settings.new()
	again.load_file()
	check(again.language == 1, "dil kaydediliyor")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(game.state == Game.State.CARE, "Esc ile bakıma dönülüyor")

	# --- her yazı İngilizce ve yerine sığıyor
	for language in [1, 0]:
		Language.use(language)
		var plain := []
		var wide := []
		for section in 3:
			t.open_section(section)
			for id: int in Hud.ON_SHELF[section]:
				t.select(id)
				await process_frame
				await process_frame
				gather(hud, plain, language)
				var card := hud._body.get_parent().get_parent() as Control
				var panel := Rect2(1432, 40, 456, 1000)
				if not panel.encloses(card.get_global_rect()) or card.get_combined_minimum_size().y > card.size.y + 0.5:
					wide.append("kart: " + hud._title.text)
				var label: Label = hud._slots[id].get_node("Name")
				if label.get_minimum_size().x > Hud.SLOT_STEP:
					wide.append(shown(label))
		for tab in hud._tabs:
			if tab.size.x > 100.0:
				wide.append(shown(tab))
		t.select(Treatment.Tool.NONE)
		for page: int in menus._pages:
			if page == Menus.Screen.RESULT:
				continue
			menus.show_screen(page)
			await process_frame
			await process_frame
			gather(menus._pages[page], plain, language)
			var card: Control = menus._pages[page].get_child(0)
			if not Rect2(0, 0, 1920, 1080).encloses(card.get_global_rect()):
				wide.append("ekran %d" % page)
			for b: Button in card.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and b.get_theme_default_font().get_string_size(shown(b), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x > b.size.x - 8.0:
					wide.append(shown(b))
		menus.show_screen(Menus.Screen.NONE)
		check(plain.is_empty(), "%s: çevrilmemiş yazı kalmıyor %s" % [Language.NAMES[language], plain])
		check(wide.is_empty(), "%s: yazılar yerine sığıyor %s" % [Language.NAMES[language], wide])

	# --- sayılı yazılar
	Language.use(1)
	var view: Inspection = game.studio.get_node("Inspection")
	view.piece = PeeledPiece.new(t.mask, PackedInt32Array([1, 2]), t.pores.texture)
	view._set_count(2)
	check(shown(view._count) == "2 pores cleared", "tepsi sayısı İngilizce")
	view._set_count(1)
	check(shown(view._count) == "1 pore cleared", "tekil doğru")
	t.done.peel = 3
	await click(hud._finish_button)
	await wait(1.5)
	check(game.state == Game.State.RESULT and shown(menus._score_note) == "pores cleared  ·  out of %d" % menus.compare.total(), "sonuç ekranı İngilizce")
	var row: Array = menus._steps.get_child(0).get_children().slice(1).map(shown)
	check(row == ["mask peeled", "3 times"] and menus._time.text.begins_with("time  0 min"), "adımlar ve süre İngilizce %s" % [row])
	check(Rect2(0, 0, 1920, 1080).encloses(menus._pages[Menus.Screen.RESULT].get_child(0).get_global_rect()), "sonuç kartı ekrana sığıyor")

	# --- bozuk kayıt
	var broken := FileAccess.open(Settings.path, FileAccess.WRITE)
	broken.store_string("[genel]\ndil=42\n")
	broken.close()
	again.load_file()
	check(again.language == 1, "geçersiz dil sınırlanıyor")

	DirAccess.remove_absolute(Settings.path)
	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	await game.sound.hush()
	quit(1 if _failed else 0)


## Açıklamaları atılmış kaynak.
func _code(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var inside := false
		var end := line.length()
		for i in line.length():
			if line[i] == "\"" and (i == 0 or line[i - 1] != "\\"):
				inside = not inside
			elif line[i] == "#" and not inside:
				end = i
				break
		out.append(line.left(end))
	return "\n".join(out)


func _marks(text: String) -> Array:
	return RegEx.create_from_string("%\\d*d").search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func shown(node: Control) -> String:
	return node.atr(node.text)


## İngilizcede karşılığı olmayan görünür yazı ve araç ipuçlarını toplar.
func gather(top: Node, out: Array, language: int) -> void:
	for node: Control in top.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree():
			continue
		for text: String in [node.get("text") if node.get("text") != null else "", node.tooltip_text]:
			var plain := text in SAME or text == "" or text.is_valid_int() or Language.ENGLISH.has(text)
			var right: bool = node.atr(text) == (Language.ENGLISH.get(text, text) if language == 1 else text)
			if not (plain and right) and text not in out:
				out.append(text)


func press(text: String) -> void:
	for b: Button in game.menus._pages[game.menus.screen].find_children("*", "Button", true, false):
		if b.text == text:
			await click(b)
			await wait(0.3)
			return
	check(false, "düğme bulunamadı: " + text)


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


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await wait(0.3)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
