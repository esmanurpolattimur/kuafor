class_name Compare
extends Control
## Önce/sonra karşılaştırması: çizgi sürüklenir, solda bakımın başı, sağda sonu görünür.
## Koyu noktalar o anda temizlenmemiş gözeneklerdir.

const SHOT := Vector2i(760, 860)
const VIEW_HEIGHT := 2.3          ## Karede görünen yükseklik (birim)
const VIEW_CENTER := Vector2(0.0, 0.17)
const DOT := Color(0.20, 0.11, 0.09, 0.72)

var split := 0.5:
	set(value):
		split = clampf(value, 0.0, 1.0)
		queue_redraw()

var _before: Texture2D
var _after: Texture2D
var _points := PackedVector2Array()
var _strays: Array[PackedVector2Array] = []   ## Bakımdan önceki taşan kaş tüyleri
var _left := PackedInt32Array()       ## Her gözenek için: 0 temizlendi, 1 duruyor, -1 maske sürülemeyen yerde


func _init() -> void:
	custom_minimum_size = Vector2(SHOT)
	mouse_default_cursor_shape = Control.CURSOR_HSIZE
	clip_contents = true


func show_photos(before: Texture2D, after: Texture2D, care: Treatment) -> void:
	_before = before
	_after = after
	_points = care.pores.points
	_left.resize(_points.size())
	for i in _points.size():
		_left[i] = 0 if care.pores.cleaned.has(i) else (1 if care.mask.reachable(_points[i]) else -1)
	_strays.clear()
	if care.brows.opened:
		for i in care.brows.total():
			var c := PackedVector2Array()
			for p in care.brows.curve(i, true):
				c.append(to_pixel(p))
			_strays.append(c)
	queue_redraw()


## Maskeyle ulaşılabilen gözenek sayısı
func total() -> int:
	return _points.size() - _left.count(-1)


static func to_pixel(p: Vector2) -> Vector2:
	return Vector2(SHOT) * 0.5 + Vector2(p.x - VIEW_CENTER.x, VIEW_CENTER.y - p.y) * (SHOT.y / VIEW_HEIGHT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		split = event.position.x / size.x
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		split = event.position.x / size.x
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()                # Etiketler elle çiziliyor


func _draw() -> void:
	if _before == null:
		return
	var x := split * size.x
	draw_texture_rect(_after, Rect2(Vector2.ZERO, size), false)
	draw_texture_rect_region(_before, Rect2(0, 0, x, size.y), Rect2(0, 0, x, size.y))
	for i in _points.size():
		if _left[i] < 0:
			continue
		var at := to_pixel(_points[i])
		if at.x < x or _left[i] == 1:
			draw_circle(at, 2.1, DOT, true, -1.0, true)
	for c in _strays:
		if c[6].x < x:
			draw_polyline(c, Color(Brows.HAIR, 0.8), 1.1, true)
	draw_line(Vector2(x, 0), Vector2(x, size.y), Color.WHITE, 3.0)
	var c := Vector2(x, size.y * 0.80)
	draw_circle(c, 25.0, Color(0, 0, 0, 0.14), true, -1.0, true)
	draw_circle(c, 23.0, Color.WHITE, true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([c + Vector2(6 * side, -7), c + Vector2(13 * side, 0), c + Vector2(6 * side, 7)]), Hud.INK, 2.4, true)
	_tag(tr("önce"), 18.0, x > 110.0)
	_tag(tr("sonra"), size.x - 106.0, x < size.x - 124.0)


func _tag(text: String, x: float, on: bool) -> void:
	if on:
		draw_style_box(Hud._box(Color(1, 1, 1, 0.86), 18, Color.WHITE, 0, 0, 0), Rect2(x, 18, 88, 38))
		draw_string(get_theme_default_font(), Vector2(x, 44), text, HORIZONTAL_ALIGNMENT_CENTER, 88, 20, Hud.INK)
