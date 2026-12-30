class_name Moisture
extends RefCounted
## Yedirilen serumun ciltte bıraktığı kısa süreli nem. Maskeyle aynı alanı kaplayan kaba bir ızgara.

const N := 96
const CELL := MaskLayer.SIZE / N
const FADE_TIME := 14.0           ## Tam nemin kuruması (sn)
const TICK := 0.1

var texture: ImageTexture

var _wet := PackedFloat32Array()
var _bytes := PackedByteArray()
var _any := false
var _dirty := false
var _wait := 0.0


func _init() -> void:
	_wet.resize(N * N)
	_bytes.resize(N * N)
	texture = ImageTexture.create_from_image(_image())


func is_dry() -> bool:
	return not _any


func at(p: Vector2) -> float:
	var c := ((p - MaskLayer.TOP_LEFT) * Vector2(1, -1) / CELL).floor()
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return 0.0
	return _wet[int(c.y) * N + int(c.x)]


## Rulonun değdiği şeridi nemlendirir. axis: taşın ekseni, half: yarı boy ve yarı en.
func spread(p: Vector2, axis: Vector2, half: Vector2, amount: float) -> void:
	var c := (p - MaskLayer.TOP_LEFT) * Vector2(1, -1) / CELL
	var reach := ceili((half.x + half.y) / CELL) + 1
	for y in range(maxi(int(c.y) - reach, 0), mini(int(c.y) + reach + 1, N)):
		for x in range(maxi(int(c.x) - reach, 0), mini(int(c.x) + reach + 1, N)):
			var d := MaskLayer.TOP_LEFT + Vector2(x + 0.5, -y - 0.5) * CELL - p
			var along := maxf(absf(d.dot(axis)) - half.x, 0.0)
			var gap := Vector2(along, d.cross(axis)).length() / half.y
			var v := amount * smoothstep(1.5, 0.5, gap)
			var i := y * N + x
			if v > _wet[i]:
				_wet[i] = v
				_bytes[i] = int(v * 255.0)
				_any = true
				_dirty = true


func advance(delta: float) -> void:
	if _any:
		_wait += delta
		if _wait >= TICK:
			var loss := _wait / FADE_TIME
			_wait = 0.0
			_any = false
			for i in N * N:
				if _wet[i] > 0.0:
					_wet[i] = maxf(_wet[i] - loss, 0.0)
					_bytes[i] = int(_wet[i] * 255.0)
					_any = true
			_dirty = true
	if _dirty:
		texture.update(_image())
		_dirty = false


func snapshot() -> PackedFloat32Array:
	return _wet.duplicate()


func restore(state: PackedFloat32Array) -> void:
	_wet = state.duplicate()
	_any = false
	for i in N * N:
		_bytes[i] = int(_wet[i] * 255.0)
		_any = _any or _wet[i] > 0.0
	_dirty = true


func _image() -> Image:
	return Image.create_from_data(N, N, false, Image.FORMAT_R8, _bytes)
