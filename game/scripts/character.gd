class_name Character
extends Node3D
## Bakım yapılan karakter: göz kapakları, göz kırpma ve hafif nefes hareketi.

signal eyes_changed(closed: bool)

const CLOSE_TIME := 0.09
const OPEN_TIME := 0.16
const TOGGLE_TIME := 0.45
const BLINK_GAP := Vector2(2.4, 5.5)
const DOUBLE_BLINK_CHANCE := 0.18
const BREATH_PERIOD := 4.2
const BREATH_RISE := 0.006

@export var face_material: ShaderMaterial

var eyes_closed := false
var lids := 0.0:
	set(value):
		lids = clampf(value, 0.0, 1.0)
		if _material:
			_material.set_shader_parameter("lids", lids)

var face: MeshInstance3D
var _material: ShaderMaterial
var _tween: Tween
var _next_blink := 2.0
var _time := 0.0


func _ready() -> void:
	face = $Model.find_children("*", "MeshInstance3D", true, false)[0]
	face.material_override = face_material
	_material = face_material
	lids = 0.0


func _process(delta: float) -> void:
	_time += delta
	face.position.y = sin(_time * TAU / BREATH_PERIOD) * BREATH_RISE
	if eyes_closed:
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		blink()
		_next_blink = 0.32 if randf() < DOUBLE_BLINK_CHANCE else randf_range(BLINK_GAP.x, BLINK_GAP.y)


func blink() -> void:
	if eyes_closed:
		return
	_restart_tween()
	_tween.tween_property(self, "lids", 1.0, CLOSE_TIME).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "lids", 0.0, OPEN_TIME).set_ease(Tween.EASE_OUT)


## Kendiliğinden kırpmayı durdurur (ekran görüntüsü için).
func hold_blink() -> void:
	_next_blink = INF


func set_eyes_closed(closed: bool) -> void:
	if closed == eyes_closed:
		return
	eyes_closed = closed
	_next_blink = randf_range(BLINK_GAP.x, BLINK_GAP.y)
	_restart_tween()
	_tween.tween_property(self, "lids", 1.0 if closed else 0.0, TOGGLE_TIME).set_ease(Tween.EASE_IN_OUT)
	eyes_changed.emit(closed)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
