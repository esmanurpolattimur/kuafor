class_name Hud
extends CanvasLayer
## Sağdaki alet paneli, alt araç çubuğu, maske kabı ve kısa yönergeler.

signal pause_requested
signal finish_requested

const INK := Color("3a3532")
const INK_SOFT := Color("8d857e")
const PANEL := Color("ece7e2")
const SLOT := Color("ddd6d0")
const PANEL_WIDTH := 452.0
const SLOT_STEP := 100.0          ## Yuva eni ve aralığı; panelde dört yuva görünür

const SLOT_HEIGHT := 292.0
const PAGE := 4
const WHOLE: PackedStringArray = ["yelpaze", "sunger", "ped", "makas", "bant"]      ## Simgesi ortada, bütün görünenler
const SHORT_SLOT := 176.0         ## Dik ekranda yuva yüksekliği
const CLAY := Color("a9b096")

const TOOLS := [
	[Treatment.Tool.CHARCOAL, "kömür", "spatula", "kömür maskesi", "Spatulayı kaba batır, sonra ince ve eşit sür. Göz ve dudak çevresi korunur."],
	[Treatment.Tool.JELLY, "jöle", "jole", "jöle maske", "Rengini seç, kaba batır ve sür. Yarı saydamdır; kuruyunca esneyerek soyulur."],
	[Treatment.Tool.CLAY, "kil", "kil", "kil maskesi", "Fırçayı kaba batır ve sür. Kuruyunca rengi açılıp çatlar; soyulmaz, süngerle silinir."],
	[Treatment.Tool.PAD, "göz pedi", "ped", "göz pedi", "İki gözün altına birer ped yerleştir. Alt kirpikleri ayırır; işin bitince üstüne dokunup çıkar."],
	[Treatment.Tool.LASH, "ipek", "kirpik", "ipek kirpik", "Boyunu seç, demeti tutkala batır ve kirpik dibine yerleştir. Çizgi boyunca sürüklersen sıra sıra yapışır."],
	[Treatment.Tool.FAN, "yelpaze", "yelpaze", "el yelpazesi", "Hava önce kenarlardan girer. Parlaklık kaybolunca maske hazırdır."],
	[Treatment.Tool.PEEL, "soy", "cimbiz", "cımbız", "Kuruyan maskeyi kenarından tut ve karşı yöne doğru yavaşça çek."],
	[Treatment.Tool.SPONGE, "sünger", "sunger", "nemli sünger", "Kili birkaç geçişte siler. Islak maskeyi ve fazla serumu da alır; kuruyan kömür ve jöle soyulur."],
	[Treatment.Tool.SERUM, "serum", "damlalik", "serum damlalığı", "Cilde dokunup saydam bir damla bırak. Basılı tutarsan damla büyür, değen damlalar birleşir."],
	[Treatment.Tool.BRUSH, "fırça", "tarak", "kaş fırçası", "Teller fırçayı sürdüğün yöne yatar. Yukarı tararsan uzun olanlar belli olur."],
	[Treatment.Tool.PENCIL, "kalem", "kalem", "beyaz kalem", "Kaşın biçimini sen çiz. Uçlarını birleştirirsen çizginin içine ağda bulaşmaz."],
	[Treatment.Tool.SCISSORS, "makas", "makas", "kaş makası", "Parlayan teller kesilir. Telleri yukarı tara, sonra istediğin boydan kısalt."],
	[Treatment.Tool.PLUCK, "cımbız", "cimbiz", "kaş cımbızı", "Cımbızın ucundaki tel parlar. İstediğin teli tut ve çıktığı yöne doğru çek."],
	[Treatment.Tool.WAX, "ağda", "agda", "ağda çubuğu", "Çubuğu ılık ağdaya batır, almak istediğin tüylerin üstüne sür. Beyaz kalemle çevirdiğin yere bulaşmaz."],
	[Treatment.Tool.STRIP, "bant", "bant", "ağda bandı", "Bandı ağdanın üstüne koy ve gezdirerek bastır. Yapışınca tek hamlede hızla çek."],
	[Treatment.Tool.ROLLER, "rulo", "rulo", "yüz rulosu", "Damlaların üstünde yavaşça gezdir. Taş serumu cilde yedirir, geride nemli bir parlaklık bırakır."],
]

const SECTIONS := ["cilt", "kaş", "kirpik"]
const ON_SHELF := [
	[Treatment.Tool.CHARCOAL, Treatment.Tool.JELLY, Treatment.Tool.CLAY, Treatment.Tool.FAN, Treatment.Tool.PEEL,
		Treatment.Tool.SPONGE, Treatment.Tool.SERUM, Treatment.Tool.ROLLER],
	[Treatment.Tool.BRUSH, Treatment.Tool.PENCIL, Treatment.Tool.SCISSORS, Treatment.Tool.PLUCK, Treatment.Tool.WAX, Treatment.Tool.STRIP],
	[Treatment.Tool.PAD, Treatment.Tool.LASH, Treatment.Tool.FAN, Treatment.Tool.BRUSH],
]
const WELCOME := [
	"Maskeyi sür, kurut ve soy; ardından serum damlatıp ruloyla yedir.",
	"Biçimi beyaz kalemle çiz. Uzun telleri makasla kısalt, çizginin dışındakileri cımbızla ya da ağdayla al.",
	"Pedleri yerleştir, ipek kirpikleri tak, yelpazeyle kurut ve tara. Sonra gözleri aç.",
]
## Kirpik sekmesinde farklı iş gören ortak aletlerin açıklaması
const LASH_TEXT := {
	Treatment.Tool.FAN: "Tutkal parlaklığını kaybedene kadar gözlerin üstünde salla.",
	Treatment.Tool.BRUSH: "Kuruyan ipek kirpikleri tara; çapraz duran demetler hizaya gelir.",
}

@export var treatment: Treatment
@export var camera: CameraRig
@export var character: Character
@export var inspection: Inspection

var mirror: Mirror

var _slots: Dictionary[int, Button] = {}
var _shelf: ScrollContainer
var _previous: IconButton
var _next: IconButton
var _title: Label
var _body: Label
var _hint: Label
var _hint_tween: Tween
var _pot: TextureButton
var _gel: TextureRect
var _color_box: VBoxContainer
var _color_name: Label
var _size_box: VBoxContainer
var _length_box: VBoxContainer
var _line_box: VBoxContainer
var _erase: Button
var _lengths: Array[Button] = []
var _tabs: Array[Button] = []
var _swatches: Array[Button] = []
var _sizes: Array[Button] = []
var _root: Control
var _undo_button: IconButton
var _redo_button: IconButton
var _eye_button: IconButton
var _menu_button: IconButton
var _finish_button: Button
var _panel: PanelContainer
var _top: HBoxContainer
var _head: HBoxContainer
var _card_box: BoxContainer
var _column: VBoxContainer
var _card: PanelContainer
var _bar: HBoxContainer
var _spot: Control                ## Aynanın paneldeki yeri
var _corner: Control              ## Aynanın dik ekrandaki yeri


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_root = root
	_build_panel(root)
	_build_toolbar(root)
	_build_pot(root)
	_build_hint(root)
	treatment.tool_changed.connect(_on_tool)
	treatment.tool_changed.connect(func(_tool: Treatment.Tool) -> void: mirror.large = false)   # Alet kartı görünsün
	treatment.options_changed.connect(_on_options)
	treatment.hint.connect(show_hint)
	treatment.section_changed.connect(_on_section)
	treatment.history_changed.connect(_on_history)
	treatment.load_changed.connect(_on_load)
	character.eyes_changed.connect(func(closed: bool) -> void: _eye_button.icon_name = "eye" if closed else "eye_closed")
	get_window().size_changed.connect(_arrange)
	_arrange()
	inspection.opened.connect(_fade.bind(0.0))
	inspection.closed.connect(_fade.bind(1.0))
	_on_section(treatment.section)
	_on_history(false, false)


func show_hint(text: String, seconds := 1.6) -> void:
	_hint.text = text
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.12)
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)


## Yatay ekranda panel sağda, dik ekranda altta durur.
func _arrange() -> void:
	Layout.fit(get_window())
	var up := Layout.portrait
	_panel.add_theme_stylebox_override("panel", _box(PANEL, 0 if up else 34, Color.WHITE, 0 if up else 2, 18, 20 if up else 30))
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if up else Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = 0.0 if up else -PANEL_WIDTH - 36
	_panel.offset_right = 0.0 if up else -36.0
	_panel.offset_top = -Layout.SHEET if up else 32.0
	_panel.offset_bottom = 0.0 if up else -32.0
	_column.add_theme_constant_override("separation", 12 if up else 18)
	_card.add_theme_stylebox_override("panel", _box(SLOT.lightened(0.25), 22, SLOT.darkened(0.06), 2, 0, 14 if up else 20))
	_top.visible = not up
	_menu_button.reparent(_head if up else _top, false)
	_card_box.vertical = not up
	_card_box.add_theme_constant_override("separation", 28 if up else 10)
	for id: int in _slots:
		_slots[id].custom_minimum_size.y = SHORT_SLOT if up else SLOT_HEIGHT
		# Kısa yuvada aletin sapı değil ucu görünür
		var icon: TextureRect = _slots[id].get_node("Icon")
		icon.texture = icon.get_meta("tip" if up else "whole")
		icon.offset_top = 10.0 if up else 18.0
		icon.offset_bottom = -54.0 if up else -62.0
	_shelf.custom_minimum_size.y = SHORT_SLOT if up else SLOT_HEIGHT
	_spot.visible = not up
	mirror.spot = _corner if up else _spot
	mirror.hangs = up
	mirror.small = _corner.size.x if up else Mirror.SMALL
	var aside := 0.0 if up else -156.0
	for node: Control in [_bar, _hint]:
		node.offset_left = aside
		node.offset_right = aside
	_bar.offset_bottom = -Layout.SHEET - 18 if up else -36.0
	_hint.offset_top = 170.0 if up else 48.0
	var bowl := 150.0 if up else 200.0
	_pot.offset_left = 20.0 if up else 56.0
	_pot.offset_right = _pot.offset_left + bowl
	_pot.offset_bottom = -Layout.SHEET - 100 if up else -56.0
	_pot.offset_top = _pot.offset_bottom - bowl
	_pot.pivot_offset = Vector2.ONE * bowl * 0.5
	_update_arrows.call_deferred()


## Tepsi ekranı açıkken arayüz geri çekilir.
func _fade(alpha: float) -> void:
	create_tween().tween_property(_root, "modulate:a", alpha, 0.25)


func _on_section(section: Treatment.Section) -> void:
	for id: int in _slots:
		_slots[id].visible = id in ON_SHELF[section]
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == section)
	_shelf.scroll_horizontal = 0
	_update_arrows.call_deferred()
	_on_tool(treatment.tool)


func _on_tool(tool: Treatment.Tool) -> void:
	for id: int in _slots:
		_slots[id].set_pressed_no_signal(id == tool)
		_slots[id].get_node("Name").add_theme_color_override("font_color", INK if id == tool else INK_SOFT)
	_title.text = "bir alet seç"
	_body.text = WELCOME[treatment.section]
	for row: Array in TOOLS:
		if row[0] == tool:
			_title.text = row[3]
			_body.text = row[4]
	if treatment.section == Treatment.Section.LASHES and LASH_TEXT.has(tool):
		_body.text = LASH_TEXT[tool]
		if tool == Treatment.Tool.BRUSH:
			_title.text = "kirpik fırçası"
	var lash := tool == Treatment.Tool.LASH
	var waxing := tool == Treatment.Tool.WAX
	_pot.visible = treatment.paints() or lash or waxing
	_pot.texture_normal = load("res://assets/icons/%s.png" % ("tutkal" if lash else "agda_kabi" if waxing else "kap"))
	_length_box.visible = lash
	_line_box.visible = tool == Treatment.Tool.PENCIL
	_size_box.visible = treatment.paints()
	_color_box.visible = tool == Treatment.Tool.JELLY
	_gel.visible = tool in [Treatment.Tool.JELLY, Treatment.Tool.CLAY]
	_pot.tooltip_text = "demeti tutkala batır" if lash else "çubuğu ağdaya batır" if waxing else "fırçayı batır" if tool == Treatment.Tool.CLAY else "spatulayı batır"
	_on_options()


func _on_options() -> void:
	for i in _swatches.size():
		_swatches[i].set_pressed_no_signal(i == treatment.jelly_color)
	for i in _sizes.size():
		_sizes[i].set_pressed_no_signal(i == treatment.brush_size)
	_erase.disabled = treatment.line.is_empty()
	for i in _lengths.size():
		_lengths[i].set_pressed_no_signal(i == treatment.lash_size)
	_color_name.text = Jelly.COLORS[treatment.jelly_color][0]
	_gel.modulate = CLAY if treatment.tool == Treatment.Tool.CLAY else Jelly.COLORS[treatment.jelly_color][1]


func _on_history(can_undo: bool, can_redo: bool) -> void:
	_undo_button.disabled = not can_undo
	_redo_button.disabled = not can_redo


func _on_load(amount: float) -> void:
	_pot.self_modulate = Color.WHITE if amount > 0.0 else Color(1.12, 1.12, 1.12)


func _build_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	_panel = panel
	root.add_child(panel)
	var column := VBoxContainer.new()
	_column = column
	panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_top = top
	var logo := _label("atelier", 34, INK)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(logo)
	_menu_button = _icon(top, "dots", "duraklat (Esc)", pause_requested.emit)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	column.add_child(head)
	_head = head
	for i in SECTIONS.size():
		var tab := _tab(SECTIONS[i])
		tab.pressed.connect(func() -> void:
			treatment.open_section(i)
			for k in _tabs.size():
				_tabs[k].set_pressed_no_signal(k == treatment.section))
		head.add_child(tab)
		_tabs.append(tab)
	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(filler)
	_previous = _icon(head, "left", "önceki aletler", _slide.bind(-1))
	_next = _icon(head, "right", "sonraki aletler", _slide.bind(1))
	for arrow: IconButton in [_previous, _next]:
		arrow.custom_minimum_size = Vector2(44, 32)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_shelf = ScrollContainer.new()
	_shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_shelf.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shelf.custom_minimum_size.y = SLOT_HEIGHT
	column.add_child(_shelf)
	_shelf.add_child(row)
	_shelf.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _update_arrows())
	_shelf.get_h_scroll_bar().changed.connect(_update_arrows)
	for entry: Array in TOOLS:
		row.add_child(_slot(entry))

	var card := PanelContainer.new()
	_card = card
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(card)
	_card_box = BoxContainer.new()
	card.add_child(_card_box)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 10)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_box.add_child(text)
	_title = _label("", 24, INK)
	text.add_child(_title)
	_body = _label("", 19, INK_SOFT.darkened(0.2))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(_body)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 10)
	_card_box.add_child(options)
	_build_options(options)

	_spot = _gap(Mirror.SMALL)
	column.add_child(_spot)
	_corner = Control.new()
	_corner.position = Vector2(20, 20)
	_corner.size = Vector2(130, 130)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_corner)
	mirror = Mirror.new()
	mirror.spot = _spot
	mirror.tooltip_text = "aynayı büyüt / küçült"
	root.add_child(mirror)


## Renk yuvarlakları ve 1-4 boyut seçicisi; yalnızca ürün süren aletlerde görünür.
func _build_options(parent: Control) -> void:
	_color_box = VBoxContainer.new()
	_color_box.add_theme_constant_override("separation", 10)
	parent.add_child(_color_box)
	_color_box.add_child(_gap(8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_color_box.add_child(row)
	for i in Jelly.COLORS.size():
		var b := _choice(Vector2(40, 40), Jelly.COLORS[i][1], 20)
		b.tooltip_text = Jelly.COLORS[i][0]
		b.pressed.connect(func() -> void:
			treatment.set_jelly_color(i)
			_on_options())
		row.add_child(b)
		_swatches.append(b)
	_color_name = _label("", 18, INK)
	_color_box.add_child(_color_name)

	_size_box = VBoxContainer.new()
	_size_box.add_theme_constant_override("separation", 10)
	parent.add_child(_size_box)
	_size_box.add_child(_gap(8))
	_size_box.add_child(_label("fırça boyu", 18, INK_SOFT.darkened(0.2)))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 10)
	_size_box.add_child(sizes)
	for i in Treatment.BRUSH_SIZES.size():
		var b := _choice(Vector2(56, 44), PANEL, 16)
		b.text = str(i + 1)
		b.pressed.connect(func() -> void:
			treatment.set_brush_size(i)
			_on_options())
		sizes.add_child(b)
		_sizes.append(b)


	_length_box = VBoxContainer.new()
	_length_box.add_theme_constant_override("separation", 10)
	parent.add_child(_length_box)
	_length_box.add_child(_gap(8))
	_length_box.add_child(_label("kirpik boyu (mm)", 18, INK_SOFT.darkened(0.2)))
	var lengths := HBoxContainer.new()
	lengths.add_theme_constant_override("separation", 10)
	_length_box.add_child(lengths)
	for i in Lashes.LENGTHS.size():
		var b := _choice(Vector2(56, 44), PANEL, 16)
		b.text = str(Lashes.LENGTHS[i])
		b.pressed.connect(func() -> void:
			treatment.set_lash_size(i)
			_on_options())
		lengths.add_child(b)
		_lengths.append(b)


	_line_box = VBoxContainer.new()
	parent.add_child(_line_box)
	_line_box.add_child(_gap(8))
	_erase = _choice(Vector2(150, 44), PANEL, 16)
	_erase.toggle_mode = false
	_erase.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_erase.text = "çizgiyi sil"
	_erase.add_theme_stylebox_override("disabled", _box(SLOT, 16, SLOT, 2, 0, 0))
	_erase.add_theme_color_override("font_disabled_color", INK_SOFT)
	_erase.pressed.connect(treatment.clear_line)
	_line_box.add_child(_erase)


## Bölüm sekmesi: seçili olanın altı çizilidir.
static func _tab(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(76, 34)
	b.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = state.contains("pressed")
		var s := _box(Color.TRANSPARENT, 0, INK, 0, 0, 0)
		s.border_width_bottom = 2 if on else 0
		s.content_margin_bottom = 6
		b.add_theme_stylebox_override(state, s)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, INK_SOFT.darkened(0.1) if state == "font_color" else INK)
	return b


static func _choice(size: Vector2, color: Color, radius: int) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = state.contains("pressed")
		b.add_theme_stylebox_override(state, _box(color.lightened(0.08) if state == "hover" else color, radius,
				INK if on else Color.WHITE, 3 if on else 2, 0 if on else 3, 0))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, INK)
	b.add_theme_font_size_override("font_size", 19)
	return b


static func _gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c


func _slide(direction: int) -> void:
	var goal := (roundf(_shelf.scroll_horizontal / SLOT_STEP) + direction * PAGE) * SLOT_STEP
	create_tween().tween_property(_shelf, "scroll_horizontal", int(goal), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _update_arrows() -> void:
	var bar := _shelf.get_h_scroll_bar()
	_previous.disabled = bar.value <= 1.0
	# Gizli çubuğun boyu sekme değişince geç güncellenir; aletleri saymak kesin sonuç verir
	var few: bool = ON_SHELF[treatment.section].size() * SLOT_STEP - 10.0 <= _shelf.size.x + 2.0
	_next.disabled = few or bar.value >= bar.max_value - bar.page - 1.0


func _slot(entry: Array) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(SLOT_STEP - 10.0, SLOT_HEIGHT)
	b.mouse_filter = Control.MOUSE_FILTER_PASS        # Rafı parmakla kaydırmak için
	b.tooltip_text = entry[3]
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = state.contains("pressed")
		var box := _box(Color("fbf9f7") if on else (SLOT.lightened(0.18) if state == "hover" else SLOT), 56,
				Color.WHITE if on else SLOT.darkened(0.07), 2, 8 if on else 0, 0)
		box.expand_margin_bottom = -44
		b.add_theme_stylebox_override(state, box)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.clip_contents = true
	var whole: Texture2D = load("res://assets/icons/%s.png" % entry[2])
	var tip := AtlasTexture.new()
	tip.atlas = whole
	tip.region = Rect2(0, 100, 200, 273) if entry[2] in WHOLE else Rect2(20, 10, 160, 218)
	icon.set_meta("whole", whole)
	icon.set_meta("tip", whole if entry[2] == "yelpaze" else tip)
	icon.texture = whole
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# İnce aletler yuvayı boydan doldurur; yelpaze enine sığmalı
	var wide: bool = entry[0] == Treatment.Tool.FAN
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if wide else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4
	icon.offset_right = -4
	icon.offset_top = 18
	icon.offset_bottom = -62
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	var label := _label(entry[1], 18, INK_SOFT)
	label.name = "Name"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -34
	b.add_child(label)
	var id: int = entry[0]
	b.pressed.connect(func() -> void: treatment.select(Treatment.Tool.NONE if treatment.tool == id else id))
	_slots[id] = b
	return b


func _build_toolbar(root: Control) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	_bar = bar
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = -156
	bar.offset_right = -156
	bar.offset_bottom = -36
	root.add_child(bar)
	var group := PanelContainer.new()
	group.add_theme_stylebox_override("panel", _box(Color(0.93, 0.87, 0.81, 0.78), 22, Color(1, 1, 1, 0.75), 2, 6, 8))
	bar.add_child(group)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 12)
	group.add_child(icons)
	_undo_button = _icon(icons, "undo", "geri al (Ctrl+Z)", treatment.undo)
	_redo_button = _icon(icons, "redo", "yinele (Ctrl+Y)", treatment.redo)
	_icon(icons, "face", "genel plana dön", camera.reset_view)
	var single := PanelContainer.new()
	single.add_theme_stylebox_override("panel", _box(Color(0.93, 0.87, 0.81, 0.78), 22, Color(1, 1, 1, 0.75), 2, 6, 8))
	bar.add_child(single)
	_eye_button = _icon(single, "eye_closed", "gözleri aç / kapat",
			treatment.toggle_eyes)
	var last := PanelContainer.new()
	last.add_theme_stylebox_override("panel", _box(Color(0.93, 0.87, 0.81, 0.78), 22, Color(1, 1, 1, 0.75), 2, 6, 8))
	bar.add_child(last)
	_finish_button = IconButton.new()
	_finish_button.text = "bakımı bitir"
	_finish_button.custom_minimum_size.x = 156
	_finish_button.add_theme_font_size_override("font_size", 20)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_finish_button.add_theme_color_override(state, INK)
	_finish_button.pressed.connect(finish_requested.emit)
	last.add_child(_finish_button)


func _icon(parent: Control, icon_name: String, tip: String, action: Callable) -> IconButton:
	var b := IconButton.new()
	b.icon_name = icon_name
	b.tooltip_text = tip
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _build_pot(root: Control) -> void:
	_pot = TextureButton.new()
	_pot.texture_normal = load("res://assets/icons/kap.png")
	_pot.ignore_texture_size = true
	_pot.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_pot.focus_mode = Control.FOCUS_NONE
	_pot.tooltip_text = "spatulayı batır"
	_pot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_pot.offset_left = 56
	_pot.offset_right = 256
	_pot.offset_top = -256
	_pot.offset_bottom = -56
	_pot.pivot_offset = Vector2(100, 100)
	_pot.button_down.connect(func() -> void:
		treatment.dip()
		var tween := create_tween().set_trans(Tween.TRANS_BACK)
		tween.tween_property(_pot, "scale", Vector2.ONE * 0.94, 0.07)
		tween.tween_property(_pot, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT))
	root.add_child(_pot)
	_gel = TextureRect.new()
	_gel.texture = load("res://assets/icons/kap_jole.png")
	_gel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pot.add_child(_gel)


func _build_hint(root: Control) -> void:
	_hint = _label("", 24, INK)
	_hint.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.86), 24, Color.WHITE, 1, 10, 14))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_left = -156
	_hint.offset_right = -156
	_hint.offset_top = 48
	_hint.modulate.a = 0.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)


static func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func _box(color: Color, radius: int, border: Color, width: int, shadow: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.corner_detail = 12
	s.border_color = border
	s.set_border_width_all(width)
	s.shadow_color = Color(0.25, 0.2, 0.16, 0.16)
	s.shadow_size = shadow
	s.shadow_offset = Vector2(0, shadow * 0.35)
	s.set_content_margin_all(margin)
	return s


static func _theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Century Gothic", "Segoe UI", "sans-serif"])
	font.font_weight = 400
	var t := Theme.new()
	t.default_font = font
	return t
