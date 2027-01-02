class_name Menus
extends CanvasLayer
## Ana menü, duraklatma, ayarlar, onay ve sonuç ekranları. Oyunun akışını Game yönetir.

signal start_pressed
signal resume_pressed
signal restart_pressed
signal home_pressed
signal quit_pressed
signal back_to_care_pressed
signal settings_changed
signal sample_requested           ## Efekt düzeyi değişince örnek ses

enum Screen { NONE, MAIN, PAUSE, SETTINGS, CONFIRM, RESULT }

const FADE := 0.22

const MAKEUP_STEPS := [[Treatment.Tool.DOTS, "fondöten yedirildi"], [Treatment.Tool.CONTOUR, "kontür yapıldı"],
	[Treatment.Tool.BLUSH, "allık sürüldü"], [Treatment.Tool.HIGHLIGHT, "aydınlatıcı sürüldü"],
	[Treatment.Tool.SHADOW, "far sürüldü"], [Treatment.Tool.LINER, "simli eyeliner çekildi"], [Treatment.Tool.MASCARA, "maskara sürüldü"],
	[Treatment.Tool.LIPSTICK, "ruj sürüldü"], [Treatment.Tool.GLOSS, "parlatıcı sürüldü"]]

var photo_folder := ""            ## Boşsa kullanıcının Resimler klasörü
var screen := Screen.NONE
var settings: Settings
var compare: Compare

var _root: Control
var _dim: ColorRect
var _pages: Dictionary[int, Control] = {}
var _first: Dictionary[int, Button] = {}      ## Ekran açılınca klavye odağının geldiği düğme
var _behind := Screen.NONE                    ## Ayarlar ve onay kapanınca dönülecek ekran
var _confirm_text: Label
var _confirm_yes: Button
var _on_yes: Callable
var _options: Dictionary[String, Array] = {}
var _sliders: Dictionary[String, HSlider] = {}
var _score: Label
var _score_note: Label
var _steps: VBoxContainer
var _fitting := false
var _client_name: Label
var _comment: Label
var _shades: Label
var _photo_button: Button
var _time: Label
var _tween: Tween
var _main: VBoxContainer
var _main_sheet: Panel
var _main_title: Label
var _cards: Array[PanelContainer] = []
var _result: BoxContainer
var _result_card: PanelContainer
var _result_extras: BoxContainer
var _rows: Dictionary[String, Control] = {}
var _settings_note: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP     # Arkadaki yüze dokunulmasın
	_root.gui_input.connect(func(_event: InputEvent) -> void: _root.accept_event())   # Tekerlek de geçmesin
	_root.theme = Hud._theme()
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	_build_main()
	_build_pause()
	_build_settings()
	_build_confirm()
	_build_result()
	_root.visible = false
	_hide_missing()
	get_window().size_changed.connect(_arrange)
	_arrange()


## Bulunulan cihazda karşılığı olmayan seçenekler görünmez.
func _hide_missing() -> void:
	_rows["reach"].visible = DisplayServer.is_touchscreen_available()
	if Layout.on_the_go():
		for key: String in ["vsync", "limit"]:
			_rows[key].visible = false
		_settings_note.visible = false
		_rows["fullscreen"].visible = Layout.on_web() and bool(JavaScriptBridge.eval("!!document.fullscreenEnabled", true))
	_rows["quit"].visible = not Layout.on_web()


func _arrange() -> void:
	Layout.fit(get_window())
	var up := Layout.portrait
	var view := get_viewport().get_visible_rect().size
	_main.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if up else Control.PRESET_CENTER_RIGHT)
	_main.grow_vertical = Control.GROW_DIRECTION_BEGIN if up else Control.GROW_DIRECTION_BOTH
	var side := maxf((view.x - 560.0) * 0.5, 40.0)
	_main.offset_left = side if up else -560.0
	_main.offset_right = -side if up else -150.0
	_main.offset_top = -46.0 if up else 0.0
	_main.offset_bottom = -46.0 if up else 0.0
	_main_title.add_theme_font_size_override("font_size", 72 if up else 104)
	# Kareye yakın yatay ekranda (tablet) yazı saçın üstüne gelir; arkasına panel konur
	var tight := not up and view.x < view.y * 1.55
	_main_sheet.visible = up or tight
	_main_sheet.set_anchors_preset(Control.PRESET_RIGHT_WIDE if tight else Control.PRESET_BOTTOM_WIDE)
	_main_sheet.offset_left = -510.0 if tight else 0.0
	_main_sheet.offset_top = 0.0 if tight else -Layout.SHEET
	_main_sheet.offset_right = 0.0
	_main_sheet.offset_bottom = 0.0
	if tight:
		_main.offset_left = -465.0
		_main.offset_right = -45.0
	for card in _cards:
		card.custom_minimum_size.x = minf(card.get_meta("width"), view.x - 32.0)
	_result.vertical = up
	_result.add_theme_constant_override("separation", 20 if up else 48)
	_result_card.add_theme_stylebox_override("panel", Hud._box(Hud.PANEL, 34, Color.WHITE, 2, 18, 26 if up else 36))
	_result_extras.vertical = not up
	_fit_result()
	compare.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_score.add_theme_font_size_override("font_size", 56 if up else 96)


## Dik ekranda fotoğraf, yazılardan kalan yere göre büyür; yer hiç yetmezse kart bütünüyle küçülür.
func _fit_result() -> void:
	var tall := float(Compare.SHOT.y)
	var room := get_viewport().get_visible_rect().size - Vector2(24, 24)
	if Layout.portrait:
		tall = clampf(compare.custom_minimum_size.y + room.y - _result_card.get_combined_minimum_size().y, 300.0, minf(tall, (room.x - 52.0) * Compare.SHOT.y / Compare.SHOT.x))
	compare.custom_minimum_size = Vector2(Compare.SHOT) * tall / Compare.SHOT.y
	_result_card.reset_size()
	var k := minf(1.0, room.y / _result_card.get_combined_minimum_size().y)
	_result_card.pivot_offset = _result_card.size * 0.5
	_result_card.scale = Vector2(k, k)


func _fit_later() -> void:
	if screen == Screen.RESULT and not _fitting:
		_fitting = true
		await get_tree().process_frame
		_fit_result()
		_fitting = false


func show_screen(next: Screen) -> void:
	screen = next
	for id: int in _pages:
		_pages[id].visible = id == next
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if next == Screen.NONE:
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tween.tween_property(_root, "modulate:a", 0.0, FADE)
		_tween.tween_callback(_root.hide)
		return
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	if not _root.visible:
		_root.modulate.a = 0.0
		_root.visible = true
	_dim.color = Color(0.07, 0.06, 0.055, 0.0 if next == Screen.MAIN else (0.80 if next == Screen.RESULT else 0.55))
	_tween.tween_property(_root, "modulate:a", 1.0, FADE)
	_first[next].grab_focus()


func open_settings() -> void:
	if Layout.on_web():             # Tarayıcıda tam ekrandan Esc ile de çıkılır
		settings.fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_behind = screen
	_mark_options()
	show_screen(Screen.SETTINGS)


func ask(question: String, yes: String, action: Callable) -> void:
	_behind = screen
	_confirm_text.text = question
	_confirm_yes.text = yes
	_on_yes = action
	show_screen(Screen.CONFIRM)


## Üstteki ekranı kapatıp bir öncekine döner; dönecek yer yoksa false.
func go_back() -> bool:
	if screen not in [Screen.SETTINGS, Screen.CONFIRM]:
		return false
	if screen == Screen.SETTINGS:
		settings_changed.emit()       # Klavyeyle değişen düzeyler de kaydedilsin
	show_screen(_behind)
	return true


func show_result(before: Texture2D, after: Texture2D, care: Treatment, seconds: float) -> void:
	compare.show_photos(before, after, care)
	var cleaned := care.pores.cleaned.size()
	_score.text = str(cleaned)
	_score_note.text = tr("gözenek temizlendi  ·  toplam %d") % compare.total()
	for row in _steps.get_children():
		_steps.remove_child(row)
		row.queue_free()
	var done := care.done
	if care.blemishes.count() > 0:
		var clear := care.blemishes.cleaned()
		_step("sivilceler temizlendi", clear, "%d / %d" % [clear, care.blemishes.count()])
		var out := care.blemishes.plugs_out()
		_step("burun gözenekleri sıkıldı", out, "%d / %d" % [out, care.blemishes.plug_at.size()])
	_step("maske soyuldu", done.peel, tr("%d kez") % done.peel)
	_step("kil maskesi sürülüp silindi", done.clay, tr("%d kez") % done.clay)
	_step("serum ciltte yedirildi", done.serum, "")
	var hairs := care.brows.strays_gone()
	_step("taşan kaş tüyleri alındı", hairs, "%d / %d" % [hairs, care.brows.strays_total()])
	var cut := care.brows.trimmed()
	_step("kaş telleri kısaltıldı", cut, tr("%d tel") % cut)
	var lashes := care.lashes.count()
	_step("ipek kirpik takıldı", lashes, tr("%d demet") % lashes)
	var worn := care.makeup.worn()
	for entry: Array in MAKEUP_STEPS:
		if worn.has(entry[0]):            # Makyaj istenirse yapılır; yapılmayan eksik gibi durmasın
			_step(entry[1], 1, "")
	if care.hair.styled:
		var look := care.hair.look()
		if look >= 0:
			_step(["saç düzleştirildi", "saça dalga verildi", "saça bukle yapıldı"][look], 1, "")
		if care.hair.length != 1:
			_step("saç kısaltıldı" if care.hair.length == 0 else "saç uzatıldı", 1, "")
		if care.hair.color_index() > 0:
			_step("saç boyandı", 1, "")
		if care.hair.tied:
			_step("topuz yapıldı", 1, "")
		elif look < 0 and care.hair.length == 1 and care.hair.color_index() == 0:
			_step("saç tarandı", 1, "")
	_client_name.text = Clients.current()[0]
	_comment.text = Clients.comment(care)
	var shades := PackedStringArray()
	for tool: int in worn:
		if Makeup.PALETTES.has(tool):
			shades.append(tr(Makeup.PALETTES[tool][worn[tool]][0]))
	_shades.text = "  ·  ".join(shades)
	_shades.visible = not shades.is_empty()
	_photo_button.text = "fotoğrafı kaydet"
	_time.text = tr("süre  %d dk %02d sn") % [int(seconds) / 60, int(seconds) % 60]
	if not care.mask.is_empty():
		_time.text += "\n" + tr("yüzde hâlâ maske var; bakıma dönüp temizleyebilirsin")
	show_screen(Screen.RESULT)
	_fit_result()
	get_tree().process_frame.connect(_fit_result, CONNECT_ONE_SHOT)      # Satır sayısı bir kare sonra belli olur
	compare.split = 1.0
	_tween.tween_property(compare, "split", 0.5, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Bakımın sonundaki yüzü resim olarak kaydeder; tarayıcıda indirir.
func save_photo() -> void:
	var image := compare.photo()
	if image == null:
		return
	var file := "atelier_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	if Layout.on_web():
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(), file, "image/png")
		_photo_button.text = "indirildi"
		return
	var folder := photo_folder if photo_folder != "" else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Atelier")
	DirAccess.make_dir_recursive_absolute(folder)
	var saved := image.save_png(folder.path_join(file)) == OK
	_photo_button.text = "Resimler'e kaydedildi" if saved else "kaydedilemedi"


# ------------------------------------------------------------ ekranlar

func _build_main() -> void:
	var page := _page(Screen.MAIN)
	_main_sheet = Panel.new()
	_main_sheet.add_theme_stylebox_override("panel", Hud._box(Hud.PANEL, 0, Color.WHITE, 0, 18, 0))
	_main_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_main_sheet.offset_top = -Layout.SHEET
	_main_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_main_sheet)
	var column := VBoxContainer.new()
	_main = column
	column.add_theme_constant_override("separation", 16)
	page.add_child(column)
	var title := Hud._label("atelier", 104, Hud.INK)
	_main_title = title
	column.add_child(title)
	column.add_child(Hud._label("sakin bir güzellik stüdyosu", 24, Hud.INK_SOFT.darkened(0.25)))
	column.add_child(Hud._gap(34))
	_first[Screen.MAIN] = _button(column, "bakıma başla", start_pressed.emit, true)
	_button(column, "ayarlar", open_settings)
	_rows["quit"] = _button(column, "çıkış", quit_pressed.emit)


func _build_pause() -> void:
	var column := _card(Screen.PAUSE, "duraklatıldı", 460)
	_first[Screen.PAUSE] = _button(column, "devam et", resume_pressed.emit, true)
	_button(column, "yeniden başla", ask.bind("Bakım baştan başlasın mı?\nBu bakımda yaptıkların silinir.", "baştan başla", restart_pressed.emit))
	_button(column, "ayarlar", open_settings)
	_button(column, "ana menü", ask.bind("Ana menüye dönülsün mü?\nBu bakımda yaptıkların silinir.", "ana menüye dön", home_pressed.emit))


func _build_settings() -> void:
	var column := _card(Screen.SETTINGS, "ayarlar", 720)
	_option(column, "language", "dil  ·  language", Language.NAMES)     # İki dilde de aynı: yanlış dilde kalan bulabilsin
	_slider(column, "effects", "efekt sesi")
	_slider(column, "ambience", "ortam sesi")
	_option(column, "reach", "parmakta alet mesafesi", ["yok", "yakın", "uzak"])
	_option(column, "fullscreen", "görünüm", ["pencere", "tam ekran"])
	_option(column, "quality", "görüntü kalitesi", ["düşük", "orta", "yüksek"])
	_option(column, "vsync", "dikey eşitleme", ["kapalı", "açık"])
	_option(column, "limit", "kare hızı sınırı", ["30", "60", "sınırsız"])
	var note := Hud._label("Bilgisayar ısınıyor ya da pil hızlı bitiyorsa kareyi 60'la sınırla, kaliteyi düşür.", 18, Hud.INK_SOFT.darkened(0.2))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_note = note
	column.add_child(note)
	column.add_child(Hud._gap(4))
	_first[Screen.SETTINGS] = _button(column, "tamam", go_back, true)


func _build_confirm() -> void:
	var column := _card(Screen.CONFIRM, "emin misin?", 560)
	_confirm_text = Hud._label("", 22, Hud.INK_SOFT.darkened(0.3))
	column.add_child(_confirm_text)
	column.add_child(Hud._gap(4))
	_first[Screen.CONFIRM] = _button(column, "vazgeç", go_back, true)
	_confirm_yes = _button(column, "", func() -> void: _on_yes.call())


func _build_result() -> void:
	var page := _page(Screen.RESULT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Hud._box(Hud.PANEL, 34, Color.WHITE, 2, 18, 36))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.add_child(card)
	_result_card = card
	card.minimum_size_changed.connect(_fit_later)         # Satırlar sarılınca boy sonradan değişir
	var row := BoxContainer.new()
	_result = row
	card.add_child(row)
	compare = Compare.new()
	row.add_child(compare)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 470
	column.add_theme_constant_override("separation", 14)
	row.add_child(column)
	_client_name = Hud._label("", 44, Hud.INK)
	column.add_child(_client_name)
	_comment = Hud._label("", 21, Hud.INK_SOFT.darkened(0.3))
	_comment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_comment)
	_shades = Hud._label("", 18, Hud.INK_SOFT.darkened(0.15))
	_shades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_shades)
	_score = Hud._label("", 96, Hud.INK)
	column.add_child(_score)
	_score_note = Hud._label("", 21, Hud.INK_SOFT.darkened(0.25))
	column.add_child(_score_note)
	column.add_child(Hud._gap(12))
	_steps = VBoxContainer.new()
	_steps.add_theme_constant_override("separation", 12)
	column.add_child(_steps)
	_time = Hud._label("", 19, Hud.INK_SOFT.darkened(0.25))
	_time.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_time)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	var key := Hud._label("Fotoğraftaki koyu noktalar temizlenmemiş gözenekler. Karşılaştırmak için çizgiyi sürükle.", 18, Hud.INK_SOFT.darkened(0.25))
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(key)
	column.add_child(Hud._gap(4))
	_first[Screen.RESULT] = _button(column, "yeni bakım", restart_pressed.emit, true)
	_result_extras = BoxContainer.new()
	_result_extras.add_theme_constant_override("separation", 14)
	column.add_child(_result_extras)
	_photo_button = _button(_result_extras, "fotoğrafı kaydet", save_photo)
	for b in [_photo_button, _button(_result_extras, "bakıma dön", back_to_care_pressed.emit), _button(_result_extras, "ana menü", home_pressed.emit)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ------------------------------------------------------------ parçalar

func _page(id: Screen) -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.visible = false
	_root.add_child(page)
	_pages[id] = page
	return page


func _card(id: Screen, title: String, width: float) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Hud._box(Hud.PANEL, 34, Color.WHITE, 2, 18, 40))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.set_meta("width", width)
	_cards.append(card)
	_page(id).add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	card.add_child(column)
	column.add_child(Hud._label(title, 40, Hud.INK))
	column.add_child(Hud._gap(6))
	return column


func _button(parent: Control, text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 64
	b.add_theme_font_size_override("font_size", 23)
	var base := Hud.INK if primary else Color("fbf9f7")
	var ink := Color("fbf9f7") if primary else Hud.INK
	for state in ["normal", "hover", "pressed"]:
		var color := base
		if state == "hover":
			color = base.lightened(0.14) if primary else Hud.SLOT.lightened(0.3)
		elif state == "pressed":
			color = base.lightened(0.25) if primary else Hud.SLOT
		b.add_theme_stylebox_override(state, Hud._box(color, 32, Color.WHITE, 0 if primary else 2, 3, 12))
	var ring := Hud._box(Color.TRANSPARENT, 36, Hud.INK_SOFT, 2, 0, 0)
	ring.draw_center = false
	ring.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", ring)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _option(parent: Control, key: String, title: String, names: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	_rows[key] = row
	var label := Hud._label(title, 22, Hud.INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var buttons := []
	for i in names.size():
		var b := Hud._choice(Vector2(118, 50), Color("fbf9f7"), 18)
		b.text = names[i]
		b.pressed.connect(func() -> void:
			settings.set(key, (i == 1) if settings.get(key) is bool else i)
			_mark_options()
			settings_changed.emit())
		row.add_child(b)
		buttons.append(b)
	_options[key] = buttons


func _slider(parent: Control, key: String, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.custom_minimum_size.y = 44
	parent.add_child(row)
	var label := Hud._label(title, 22, Hud.INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var s := HSlider.new()
	s.max_value = 100
	s.step = 5
	s.custom_minimum_size = Vector2(290, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := Hud._box(Hud.SLOT.darkened(0.04), 5, Color.WHITE, 0, 0, 0)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track)
	for part in ["grabber_area", "grabber_area_highlight"]:
		s.add_theme_stylebox_override(part, Hud._box(Hud.INK, 5, Color.WHITE, 0, 0, 0))
	for part in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(part, _knob())
	row.add_child(s)
	var number := Hud._label("", 20, Hud.INK_SOFT.darkened(0.25))
	number.custom_minimum_size.x = 48
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	s.value_changed.connect(func(value: float) -> void:
		number.text = str(int(value))
		settings.set(key, value / 100.0)
		settings.apply_sound())
	s.drag_ended.connect(func(_changed: bool) -> void:
		settings_changed.emit()
		if key == "effects":
			sample_requested.emit())
	_sliders[key] = s


static func _knob() -> Texture2D:
	var image := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
	for y in 30:
		for x in 30:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(15, 15))
			var c := Hud.INK.lerp(Color.WHITE, clampf(11.5 - d, 0.0, 1.0))
			image.set_pixel(x, y, Color(c, clampf(14.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


func _mark_options() -> void:
	for key: String in _sliders:
		_sliders[key].value = roundf(settings.get(key) * 100.0)
		_sliders[key].value_changed.emit(_sliders[key].value)
	for key: String in _options:
		for i in _options[key].size():
			_options[key][i].set_pressed_no_signal(i == int(settings.get(key)))


func _step(text: String, count: int, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_steps.add_child(row)
	var mark := IconButton.new()
	mark.icon_name = "check" if count > 0 else "dash"
	mark.custom_minimum_size = Vector2(30, 30)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var label := Hud._label(text, 21, Hud.INK if count > 0 else Hud.INK_SOFT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if count > 1 and note != "":
		row.add_child(Hud._label(note, 19, Hud.INK_SOFT.darkened(0.2)))
