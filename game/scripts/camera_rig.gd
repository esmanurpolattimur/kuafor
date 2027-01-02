class_name CameraRig
extends Camera3D
## Yüze hep karşıdan bakan dik izdüşüm kamerası.
## Tekerlek / iki parmak: imlece doğru yakınlaşma. Orta veya sağ tuş: kaydırma.

const MIN_ZOOM := 1.0
const FAR_ZOOM := 0.87            ## Topuz ve saç uçları kareye sığsın
const TALL_ZOOM := 0.76           ## Dik ekranda dönen saç yanlardan taşmasın
const MAX_ZOOM := 4.0
const WHEEL_STEP := 1.15
const SMOOTHING := 12.0

const FACE := Vector2(0.0, 0.29)
const TALL := 2.9                 ## Genel planda görünen en az yükseklik
const HEAD := Vector2(1.80, 2.15)       ## Dik ekranda panelin üstünde kalan yere sığması gereken baş
const BROWS := 1.34               ## Dik ekranda yakın planda görünen en az en: iki kaş

## Yakınlaştırma 1 iken görünen yükseklik (1 birim = 10 cm).
var base_height := TALL
## Panele yer açmak için görüntünün kayması: yatayda yüz biraz solda, dikeyde yukarıda durur.
var lean := Vector2(0.42, 0.0)
## Genel planın ortası
var home := FACE + lean
## Elde alet yokken tek parmak görüntüyü kaydırır
var free_hand := true
## Kameranın görebileceği alan. Alt sınır, portrenin omuzdan kesildiği yeri gizler.
@export var bounds := Rect2(-2.6, -1.16, 5.9, 2.9)

var nearest_out := MIN_ZOOM        ## En uzak görünüş
var zoom := 1.0
var center := Vector2.ZERO

var _shown_zoom := 1.0
var _shown_center := Vector2.ZERO
var _panning := false
var _touches: Dictionary[int, Vector2] = {}


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	get_window().size_changed.connect(_fit)
	_fit()
	reset_view(true)


## Ekran döndüğünde genel plan yeniden hesaplanır.
func _fit() -> void:
	Layout.fit(get_window())
	var tall := TALL
	var shift := Vector2(0.42, 0.0)
	if Layout.portrait:
		var view := _viewport_size()
		var open := 1.0 - Layout.SHEET / view.y
		tall = maxf(HEAD.x * view.y / view.x, HEAD.y / open)
		shift = Vector2(0.0, -0.5 * tall * (1.0 - open))
	if is_equal_approx(tall, base_height) and shift.is_equal_approx(lean):
		return
	base_height = tall
	lean = shift
	home = FACE + lean
	reset_view(true)


## Parmaklar arayüzün üstüne kaysa da izlenir.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_drag_touch(event)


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
	elif event is InputEventScreenTouch and event.pressed:
		_touches[event.index] = event.position


## Ekrandaki bir noktanın yüz düzlemindeki karşılığı.
func screen_to_plane(pos: Vector2) -> Vector2:
	return _to_plane(pos, _shown_zoom, _shown_center)


func zoom_at(pos: Vector2, factor: float) -> void:
	var before := _to_plane(pos, zoom, center)
	zoom = clampf(zoom * factor, nearest_out, MAX_ZOOM)
	center += before - _to_plane(pos, zoom, center)
	_clamp_center()


func pan_pixels(relative: Vector2) -> void:
	var units := base_height / zoom / _viewport_size().y
	center += Vector2(-relative.x, relative.y) * units
	_clamp_center()


## Bir bölgeye yakınlaşır; sağdaki panel için yer bırakır. wide: dik ekranda görünmesi gereken en.
func focus(where: Vector2, factor: float, wide := BROWS) -> void:
	if Layout.portrait:
		var view := _viewport_size()
		factor = minf(factor, base_height * view.x / view.y / wide)
	zoom = clampf(factor, nearest_out, MAX_ZOOM)
	center = where + lean / zoom
	_clamp_center()


## Saç bölümünde kamera biraz uzaklaşabilir.
func step_back(on: bool) -> void:
	nearest_out = (FAR_ZOOM if lean.y == 0.0 else TALL_ZOOM) if on else MIN_ZOOM


func reset_view(instant := false) -> void:
	zoom = nearest_out
	center = FACE + lean / zoom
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
	elif _touches.size() == 1 and free_hand:
		pan_pixels(event.relative)
	_touches[event.index] = event.position


func _to_plane(pos: Vector2, at_zoom: float, at_center: Vector2) -> Vector2:
	var view := _viewport_size()
	var offset := (pos - view * 0.5) * (base_height / at_zoom / view.y)
	return at_center + Vector2(offset.x, -offset.y)


func _clamp_center() -> void:
	var view := _viewport_size()
	var half := Vector2(view.x / view.y, 1.0) * base_height / zoom * 0.5
	# Panelin arkasında kalan yer sınırdan sayılmaz
	var area := bounds.grow_side(SIDE_TOP, -2.0 * minf(lean.y, 0.0) / zoom)
	var mid := area.get_center()
	var room := (area.size * 0.5 - half).max(Vector2.ZERO)
	center = center.clamp(mid - room, mid + room)


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _apply() -> void:
	size = base_height / _shown_zoom
	position = Vector3(_shown_center.x, _shown_center.y, 10.0)
