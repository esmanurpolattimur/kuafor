class_name Mirror
extends Control
## Panelin altındaki yuvarlak ayna. Yakın planda çalışırken de yüzün tamamını canlı gösterir;
## tıklayınca büyür, yeniden tıklayınca yerine döner.

const SMALL := 150.0
const LARGE := 392.0
const GLASS := 0.857              ## Camın çerçeve görüntüsündeki payı
const INTERVAL := 1.0 / 30.0      ## Yansıma saniyede en çok 30 kez çizilir
const VIEW_HEIGHT := 2.36
const VIEW_CENTER := Vector2(0.0, 0.24)
const WIDE_HEIGHT := 3.1
const WIDE_CENTER := Vector2(0.0, 0.41)

var spot: Control                 ## Paneldeki yeri
var large := false
var small := SMALL
var wide := false                 ## Saç açıkken bütün saç görünür
var hangs := false                ## Üst köşede asılı: aşağı doğru büyür

var _shown := 0.0                 ## 0 küçük, 1 büyük
var _wait := 0.0
var _far := 0.0
var _camera: Camera3D
var _view: SubViewport
var _glass: TextureRect
var _frame: TextureRect
var _shadow := StyleBoxFlat.new()


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_HEIGHT
	camera.position = Vector3(VIEW_CENTER.x, VIEW_CENTER.y, 10.0)
	_view.add_child(camera)
	_camera = camera
	add_child(_view)
	_glass = _layer(_view.get_texture())
	_glass.material = ShaderMaterial.new()
	(_glass.material as ShaderMaterial).shader = preload("res://shaders/mirror.gdshader")
	_frame = _layer(load("res://assets/icons/ayna.png"))
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shadow.bg_color = Color.TRANSPARENT
	_shadow.draw_center = false
	_shadow.shadow_color = Color(0.25, 0.2, 0.16, 0.22)
	_place()


func _process(delta: float) -> void:
	var goal := 1.0 if large else 0.0
	_shown = move_toward(_shown, goal, delta * 5.0)
	_place()
	_far = move_toward(_far, 1.0 if wide else 0.0, delta * 2.5)
	var k := smoothstep(0.0, 1.0, _far)
	_camera.size = lerpf(VIEW_HEIGHT, WIDE_HEIGHT, k)
	var middle := VIEW_CENTER.lerp(WIDE_CENTER, k)
	_camera.position = Vector3(middle.x, middle.y, 10.0)
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		_wait = INTERVAL
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Yalnızca yuvarlağın içi tıklanır; köşeler alttaki karta kalır.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) < size.x * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		large = not large
		accept_event()


func _draw() -> void:
	_shadow.set_corner_radius_all(int(size.x * 0.5))
	_shadow.shadow_size = int(size.x * 0.05)
	_shadow.shadow_offset = Vector2(0, size.x * 0.02)
	draw_style_box(_shadow, Rect2(Vector2.ZERO, size).grow(-size.x * 0.03))


func _layer(texture: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


## Aynayı paneldeki yerine oturtur; büyürken alt kenarı sabit kalır.
func _place() -> void:
	var side := lerpf(small, LARGE, smoothstep(0.0, 1.0, _shown))
	var home := spot.get_global_rect()
	var at := home.position if hangs else Vector2(home.get_center().x - side * 0.5, home.end.y - side)
	if global_position != at or size.x != side:
		size = Vector2(side, side)
		global_position = at
		_frame.size = size
		_glass.size = size * GLASS
		_glass.position = size * (1.0 - GLASS) * 0.5
		queue_redraw()
	# Görüntü ekrandaki gerçek piksel sayısında çizilir
	var pixels := maxi(int(lerpf(small, LARGE, ceilf(_shown)) * GLASS * get_viewport().get_screen_transform().get_scale().x), 64)
	# Ana görüntüyle aynı kenar yumuşatma: ekran kartı malzemeleri ikinci kez derlemesin
	if _view.msaa_3d != get_viewport().msaa_3d:
		_view.msaa_3d = get_viewport().msaa_3d
	if _view.size.x != pixels:
		_view.size = Vector2i(pixels, pixels)
		_wait = 0.0
