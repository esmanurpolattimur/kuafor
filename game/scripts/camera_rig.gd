class_name CameraRig
extends Camera3D
## Yüze hep karşıdan bakan dik izdüşüm kamerası.
## Tekerlek / iki parmak: imlece doğru yakınlaşma. Orta veya sağ tuş: kaydırma.

const MIN_ZOOM := 1.0
const MAX_ZOOM := 4.0
const WHEEL_STEP := 1.15
const SMOOTHING := 12.0

## Yakınlaştırma 1 iken görünen yükseklik (1 birim = 10 cm).
@export var base_height := 2.9
## Genel planın ortası; sağdaki panele yer açmak için yüz biraz solda durur.
@export var home := Vector2(0.42, 0.29)
## Kameranın görebileceği alan. Alt sınır, portrenin omuzdan kesildiği yeri gizler.
@export var bounds := Rect2(-2.6, -1.16, 5.9, 2.9)

var zoom := 1.0
var center := Vector2.ZERO

var _shown_zoom := 1.0
var _shown_center := Vector2.ZERO
var _panning := false
var _touches: Dictionary[int, Vector2] = {}


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	reset_view(true)


func _process(delta: float) -> void:
	var t := 1.0 - exp(-SMOOTHING * delta)
	_shown_zoom = lerpf(_shown_zoom, zoom, t)
	_shown_center = _shown_center.lerp(center, t)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.is_action_pressed("zoom_in"):
			zoom_at(event.position, WHEEL_STEP)
		elif event.is_action_pressed("zoom_out"):
			zoom_at(event.position, 1.0 / WHEEL_STEP)
		elif event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			_panning = event.pressed
	elif event is InputEventMouseMotion and _panning:
		pan_pixels(event.relative)
	elif event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_drag_touch(event)


## Ekrandaki bir noktanın yüz düzlemindeki karşılığı.
func screen_to_plane(pos: Vector2) -> Vector2:
	return _to_plane(pos, _shown_zoom, _shown_center)


func zoom_at(pos: Vector2, factor: float) -> void:
	var before := _to_plane(pos, zoom, center)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	center += before - _to_plane(pos, zoom, center)
	_clamp_center()


func pan_pixels(relative: Vector2) -> void:
	var units := base_height / zoom / _viewport_size().y
	center += Vector2(-relative.x, relative.y) * units
	_clamp_center()


## Bir bölgeye yakınlaşır; sağdaki panel için yer bırakır.
func focus(where: Vector2, factor: float) -> void:
	zoom = clampf(factor, MIN_ZOOM, MAX_ZOOM)
	center = where + Vector2(home.x / zoom, 0.0)
	_clamp_center()


func reset_view(instant := false) -> void:
	zoom = MIN_ZOOM
	center = home
	_clamp_center()
	if instant:
		_shown_zoom = zoom
		_shown_center = center
		_apply()


func _drag_touch(event: InputEventScreenDrag) -> void:
	if _touches.size() == 2 and _touches.has(event.index):
		var other := Vector2.ZERO
		for index: int in _touches:
			if index != event.index:
				other = _touches[index]
		var old_pos := _touches[event.index]
		var old_gap := maxf(old_pos.distance_to(other), 1.0)
		zoom_at((event.position + other) * 0.5, event.position.distance_to(other) / old_gap)
		pan_pixels((event.position - old_pos) * 0.5)
	_touches[event.index] = event.position


func _to_plane(pos: Vector2, at_zoom: float, at_center: Vector2) -> Vector2:
	var view := _viewport_size()
	var offset := (pos - view * 0.5) * (base_height / at_zoom / view.y)
	return at_center + Vector2(offset.x, -offset.y)


func _clamp_center() -> void:
	var view := _viewport_size()
	var half := Vector2(view.x / view.y, 1.0) * base_height / zoom * 0.5
	var mid := bounds.get_center()
	var room := (bounds.size * 0.5 - half).max(Vector2.ZERO)
	center = center.clamp(mid - room, mid + room)


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _apply() -> void:
	size = base_height / _shown_zoom
	position = Vector3(_shown_center.x, _shown_center.y, 10.0)
