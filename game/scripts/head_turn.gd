class_name HeadTurn
extends Node3D
## Saç yapılırken modelin 360 derece dönmesi. Önden bakışta portre görünür; baş döner dönmez yerini
## on iki açıdan işlenmiş 3B baş alır. Yüzdeki makyaj, kaş ve kirpik önden çekilen kareden taşınır.

signal turned

const PIVOT := Vector3(0.0, 0.0, 0.20)      ## Boynun ortası
const LAYER := 4                  ## Öndeki karede yalnız yüz ve üstündekiler görünür
const SHOT := 1536
const FRAME := 3.5
const PUSH := 2.1                 ## Düğmeye basılıyken (radyan/sn)
const DRAG := 1.15                ## Bir birimlik sürüklemede (radyan)
const COAST := 5.0

var yaw := 0.0
var push := 0.0                   ## Düğme ve tuşlar: -1, 0, 1
var free := false                 ## Yalnız saç bölümünde döner

var _speed := 0.0
var _homing := false
var _held := false
var _head: MeshInstance3D
var _shown := false               ## Portrenin yerinde 3B baş var
var _material := ShaderMaterial.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _layers: Array[Node3D] = []
var _was: Array[bool] = []
var _wanted := 0                  ## Çekilecek kareye kalan süre (kare)
var _asked := false
var _warm := 90                   ## Ekran kartı başı önceden hazırlasın diye arkada küçücük çizilen kareler


func _init() -> void:
	_view.size = Vector2i(SHOT, SHOT)
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = FRAME
	_camera.position.z = 10.0
	_camera.cull_mask = 1 << (LAYER - 1)
	_view.add_child(_camera)
	add_child(_view)


## front: önden bakışta görünen, dönünce saklanan katmanlar. İlki yüzdür.
func attach(front: Array[Node3D], face: ShaderMaterial) -> void:
	_layers = front
	for node in front:
		for mesh: VisualInstance3D in [node] + node.find_children("*", "VisualInstance3D", true, false) if node is VisualInstance3D else node.find_children("*", "VisualInstance3D", true, false):
			mesh.set_layer_mask_value(LAYER, true)
	_head = (load("res://assets/models/bas.glb") as PackedScene).instantiate().find_children("*", "MeshInstance3D", true, false)[0].duplicate()
	_material.shader = preload("res://shaders/head.gdshader")
	_material.set_shader_parameter("views", load("res://assets/textures/bas_tur.png"))
	for name_ in ["bald", "hair_mask"]:
		_material.set_shader_parameter(name_, face.get_shader_parameter(name_))
	_head.material_override = _material
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.visible = false
	add_child(_head)


func is_turned() -> bool:
	return absf(yaw) > 0.004


func dye(color: Vector4) -> void:
	_material.set_shader_parameter("root_dye", color)


## Yüzde bir şey değişti: önden kare yeniden çekilir.
func refresh() -> void:
	_asked = true


func grab() -> void:
	_held = true
	_homing = false
	_speed = 0.0


func drag(units: float, seconds: float) -> void:
	if not free:
		return
	yaw = wrapf(yaw + units * DRAG, -PI, PI)
	_speed = lerpf(_speed, units * DRAG / maxf(seconds, 0.004), 0.5)


func let_go() -> void:
	_held = false


func home(at_once := false) -> void:
	_homing = true
	_speed = 0.0
	if at_once:
		yaw = 0.0
		_swap()


## Ekrandaki yön için noktayı başla birlikte çevirir.
func around(p: Vector3) -> Vector3:
	return Basis(Vector3.UP, yaw) * (p - PIVOT) + PIVOT


## ready_: saç açıldı, portrenin altında saçsız baş var.
func advance(delta: float, breath: float, ready_: bool) -> void:
	var was := yaw
	if push != 0.0 and free:
		_homing = false
		_speed = lerpf(_speed, push * PUSH, 1.0 - exp(-10.0 * delta))
	elif not _held:
		_speed *= exp(-COAST * delta)
	if _homing:
		yaw *= exp(-9.0 * delta)
		if absf(yaw) < 0.006:
			yaw = 0.0
			_homing = false
	elif not _held and absf(_speed) > 0.01:
		yaw = wrapf(yaw + _speed * delta, -PI, PI)
	_held = _held and free
	_capture(breath, ready_)
	_swap()
	if _warm > 0 and ready_ and not is_turned():
		_warm -= 1
		_head.visible = _warm > 0
		_head.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3(0.0, 0.3, -4.0))
		return
	_head.visible = _shown
	_head.transform = Transform3D(Basis(Vector3.UP, yaw), PIVOT - Basis(Vector3.UP, yaw) * PIVOT + Vector3(0, breath, 0))
	_material.set_shader_parameter("yaw", yaw)
	if was != yaw:
		turned.emit()


func _swap() -> void:
	var on := is_turned()
	if on == _shown:
		return
	_shown = on
	_head.visible = on
	if on:
		_was.clear()
		for node in _layers:
			_was.append(node.visible)
			node.visible = false
	else:
		for i in _layers.size():
			_layers[i].visible = _was[i]


## Önden görüntüyü bir kez çeker; baş dönükken çekilmez, önceki kare kalır.
func _capture(breath: float, ready_: bool) -> void:
	if _wanted > 0:
		_wanted -= 1
		if _wanted == 0:
			var image: Image = null if DisplayServer.get_name() == "headless" else _view.get_texture().get_image()
			if image and not image.is_empty():
				image.generate_mipmaps()
				_material.set_shader_parameter("front_now", ImageTexture.create_from_image(image))
				_material.set_shader_parameter("has_front", true)
	elif _asked and ready_ and not is_turned():
		_asked = false
		_wanted = 3
		_camera.position.y = breath
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
