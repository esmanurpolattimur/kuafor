class_name IconButton
extends Button
## Çizgisel simgesini kendisi çizen küçük düğme.

const LINE := 2.6

var icon_name := "":
	set(value):
		icon_name = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(58, 52)
	focus_mode = Control.FOCUS_NONE
	flat = true
	for state in ["normal", "disabled", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(14)
		s.bg_color = Color(1, 1, 1, {"hover": 0.45, "pressed": 0.75}.get(state, 0.0))
		add_theme_stylebox_override(state, s)


func _draw() -> void:
	var c := size * 0.5
	var ink := Color(0.23, 0.21, 0.20, 0.28 if disabled else 1.0)
	match icon_name:
		"undo":
			_arrow(c, 1.0, ink)
		"redo":
			_arrow(c, -1.0, ink)
		"left", "right":
			var side := -1.0 if icon_name == "left" else 1.0
			draw_polyline(PackedVector2Array([c + Vector2(-4 * side, -9), c + Vector2(5 * side, 0), c + Vector2(-4 * side, 9)]), ink, LINE, true)
		"turn_left", "turn_right":
			# Başın çevresinde dönen ok
			var side := -1.0 if icon_name == "turn_left" else 1.0
			draw_arc(c + Vector2(0, -4), 5.5, 0.0, TAU, 24, ink, LINE, true)
			var arc := PackedVector2Array()
			for i in 17:
				var a := lerpf(PI * 1.12, 0.12, i / 16.0)
				arc.append(c + Vector2(cos(a) * 13.0 * side, sin(a) * 7.0 + 3.0))
			draw_polyline(arc, ink, LINE, true)
			var tip := arc[16]
			draw_polyline(PackedVector2Array([tip + Vector2(-6.0 * side, -0.5), tip, tip + Vector2(1.5 * side, 6.0)]), ink, LINE, true)
		"dots":
			for x in [-9.0, 0.0, 9.0]:
				draw_circle(c + Vector2(x, 0), 2.6, ink, true, -1.0, true)
		"check":
			draw_circle(c, 14.0, ink, true, -1.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-1.5, 5), c + Vector2(6.5, -5)]), Color.WHITE, LINE, true)
		"dash":
			draw_arc(c, 13.0, 0, TAU, 40, Color(ink, 0.35), 2.0, true)
		"face":
			draw_polyline(_ellipse(c, Vector2(10, 13), 0, TAU), ink, LINE, true)
			for x in [-4.0, 4.0]:
				draw_circle(c + Vector2(x, -3), 1.7, ink, true, -1.0, true)
			draw_polyline(_ellipse(c + Vector2(0, 2), Vector2(4.5, 4), 0.3, PI - 0.3), ink, 2.0, true)
		"eye":
			draw_polyline(_ellipse(c + Vector2(0, 7), Vector2(15, 14), PI + 0.45, TAU - 0.45), ink, LINE, true)
			draw_polyline(_ellipse(c - Vector2(0, 7), Vector2(15, 14), 0.45, PI - 0.45), ink, LINE, true)
			draw_circle(c, 4.2, ink, true, -1.0, true)
		"eye_closed":
			draw_polyline(_ellipse(c - Vector2(0, 9), Vector2(15, 14), 0.45, PI - 0.45), ink, LINE, true)
			for a: float in [0.75, 1.2, PI - 1.2, PI - 0.75]:
				var p := c - Vector2(0, 9) + Vector2(cos(a) * 15, sin(a) * 14)
				draw_line(p, p + Vector2(cos(a) * 5, sin(a) * 6), ink, 2.2, true)


func _arrow(c: Vector2, flip: float, ink: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in _ellipse(Vector2(2, 2), Vector2(8, 7), -PI / 2, PI / 2):
		pts.append(c + p * Vector2(flip, 1))
	pts.insert(0, c + Vector2(-10 * flip, -5))
	pts.append(c + Vector2(-5 * flip, 9))
	draw_polyline(pts, ink, LINE, true)
	draw_polyline(PackedVector2Array([c + Vector2(-5 * flip, -10), c + Vector2(-10 * flip, -5), c + Vector2(-5 * flip, 0)]), ink, LINE, true)


static func _ellipse(c: Vector2, r: Vector2, from: float, to: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 33:
		var a := lerpf(from, to, i / 32.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts
