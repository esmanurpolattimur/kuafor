class_name Inspection
extends CanvasLayer
## Kopan maskenin tepside büyüteçle incelendiği ekran.
## Mercek işaretçiyi izler; merceğin dışına dokununca ya da Esc ile kapanır.

signal opened
signal closed

const TRAY := Vector2(1200, 800)
const TRAY_CENTER := Vector2(0, -56)     ## Ekran ortasına göre
const REACH := Vector2(70, 70)           ## Merceğin ortası tepsi kenarına en çok bu kadar yaklaşır
const LENS := 420.0                      ## Çerçeve görüntüsünün kenarı, piksel
const GLASS := 0.279 / 0.35              ## Camın çerçeve görüntüsündeki payı
const MAX_BEADS := 96
const BEAD_SCALE := 2.1                  ## Tıkaçlar mercekte seçilsin diye irileştirilir
const COUNT_TIME := 1.1

@export var treatment: Treatment

var piece: PeeledPiece
var lens_at := TRAY * 0.5                ## Tepsi pikseli olarak hedef
var shown_count := 0

var _open := false                       ## Girdi alıyor mu
var _shown_at := TRAY * 0.5
var _magnify := 3.0
var _ppu := 700.0
var _tween: Tween
var _root: Control
var _stage: Control
var _tray: ColorRect
var _lens: Control
var _glass: ColorRect
var _count: Label
var _exit: Label


func _ready() -> void:
	layer = 10
	_build()
	visible = false
	set_process(false)
	treatment.peeled.connect(open)


func open(what: PeeledPiece) -> void:
	piece = what
	# Parça tepsiye sığar; küçük parçalar da olduğundan aşırı büyütülmez
	_ppu = minf(minf(960.0 / piece.bounds.size.x, 560.0 / piece.bounds.size.y), 760.0)
	_magnify = clampf(2100.0 / _ppu, 2.8, 5.5)
	for material: ShaderMaterial in [_tray.material, _glass.material]:
		material.set_shader_parameter("mask_map", piece.texture)
		material.set_shader_parameter("tint_map", piece.tint)
		material.set_shader_parameter("jelly", piece.kind == MaskLayer.Kind.JELLY)
		material.set_shader_parameter("piece_from", piece.bounds.get_center())
		material.set_shader_parameter("ppu", _ppu)
	_tray.material.set_shader_parameter("pore_map", piece.pore_map)
	_glass.material.set_shader_parameter("magnify", _magnify)
	lens_at = TRAY * 0.5
	_shown_at = lens_at
	_place_lens()
	_set_count(0)
	visible = true
	set_process(true)

	_root.modulate.a = 0.0
	_stage.position.y = 260.0
	_lens.modulate.a = 0.0
	_lens.scale = Vector2.ONE * 0.8
	_exit.modulate.a = 0.0
	_restart_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, 0.3)
	_tween.parallel().tween_property(_stage, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: _open = true)
	_tween.tween_property(_lens, "modulate:a", 1.0, 0.18)
	_tween.parallel().tween_property(_lens, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_count, 0, piece.pore_ids.size(), COUNT_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_property(_exit, "modulate:a", 1.0, 0.3)
	opened.emit()


func close() -> void:
	if not _open:
		return
	_open = false
	_restart_tween()
	_tween.tween_property(_root, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void:
		visible = false
		set_process(false)
		piece = null
		closed.emit())


func is_open() -> bool:
	return _open


## Tepsideki pikselin yüz düzlemindeki karşılığı (gölgelendiricideki face_point ile aynı).
func face_point(px: Vector2) -> Vector2:
	return piece.bounds.get_center() - (px - TRAY * 0.5) / _ppu


func tray_point(face: Vector2) -> Vector2:
	return TRAY * 0.5 - (face - piece.bounds.get_center()) * _ppu


func _process(delta: float) -> void:
	_shown_at = _shown_at.lerp(lens_at, 1.0 - exp(-22.0 * delta))
	_place_lens()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_gui_input(event: InputEvent) -> void:
	_root.accept_event()   # Tekerlek de dahil hiçbir olay arkadaki yüze geçmesin
	if not _open:
		return
	if event is InputEventMouseMotion:
		lens_at = _to_tray(event.position).clamp(REACH, TRAY - REACH)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _to_tray(event.position).distance_to(lens_at) > LENS * 0.5:
			close()


func _to_tray(screen: Vector2) -> Vector2:
	return (screen - _tray.global_position) / _tray.get_global_transform().get_scale().x


func _place_lens() -> void:
	_lens.position = _tray.position + _shown_at - _lens.size * 0.5
	_glass.material.set_shader_parameter("lens_at", _shown_at)
	if piece == null:
		return
	# Yalnızca merceğin altındaki tıkaçlar çizilir
	var middle := face_point(_shown_at)
	var reach := LENS * 0.5 * GLASS / _magnify / _ppu * 1.25 + 0.02
	var beads := PackedVector4Array()
	for id in piece.pore_ids:
		var p := treatment.pores.points[id]
		if p.distance_to(middle) < reach and beads.size() < MAX_BEADS:
			beads.append(Vector4(p.x, p.y, treatment.pores.sizes[id] * BEAD_SCALE, id * 2.4))
	_glass.material.set_shader_parameter("bead_count", beads.size())
	beads.resize(MAX_BEADS)
	_glass.material.set_shader_parameter("beads", beads)


func _set_count(n: int) -> void:
	shown_count = n
	if piece.pore_ids.is_empty():
		_count.text = "bu bölge zaten temiz"
	else:
		_count.text = "1 gözenek temizlendi" if n == 1 else tr("%d gözenek temizlendi") % n


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = Hud._theme()
	_root.gui_input.connect(_on_gui_input)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.06, 0.055, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	_stage = Control.new()
	_stage.size = Vector2.ZERO
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)
	# Sahne, pencere oranı ne olursa olsun ekranın ortasında durur
	var middle := Control.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(middle)
	var center := func() -> void:
		middle.position = _root.size * 0.5
		var k := minf(1.0, _root.size.x / (TRAY.x + 24.0))
		middle.scale = Vector2(k, k)
		for line: Label in [_count, _exit]:          # Küçülen tepside yazı okunur kalsın
			if line:
				line.scale = Vector2.ONE * minf(1.5, 1.0 / k)
	_root.resized.connect(center)
	center.call()

	var tray_texture: Texture2D = load("res://assets/icons/tepsi.png")
	_tray = _rect("res://shaders/tray.gdshader", TRAY, tray_texture)
	_tray.position = TRAY_CENTER - TRAY * 0.5
	middle.add_child(_tray)

	_lens = Control.new()
	_lens.size = Vector2.ONE * LENS
	_lens.pivot_offset = _lens.size * 0.5
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_lens)
	var glass_size := Vector2.ONE * LENS * GLASS
	_glass = _rect("res://shaders/lens.gdshader", glass_size, tray_texture)
	_glass.position = (_lens.size - glass_size) * 0.5
	_glass.material.set_shader_parameter("radius", glass_size.x * 0.5)
	_lens.add_child(_glass)
	var frame := TextureRect.new()
	frame.texture = load("res://assets/icons/buyutec.png")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.size = _lens.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.add_child(frame)

	_count = _line(38, Color(0.97, 0.95, 0.93), 376)
	middle.add_child(_count)
	_exit = _line(21, Color(0.97, 0.95, 0.93, 0.72), 434)
	_exit.text = "kapatmak için merceğin dışına dokun"
	middle.add_child(_exit)
	center.call()


func _rect(shader: String, size: Vector2, tray_texture: Texture2D) -> ColorRect:
	var rect := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.set_shader_parameter("tray", tray_texture)
	material.set_shader_parameter("tray_size", TRAY)
	rect.material = material
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _line(size: int, color: Color, y: float) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(1000, 50)
	label.position = Vector2(-500, y)
	label.pivot_offset = Vector2(500, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
