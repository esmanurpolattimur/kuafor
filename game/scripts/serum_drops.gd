class_name SerumDrops
extends RefCounted
## Ciltte duran serum damlaları. Yerler yüz düzleminde, 1 birim = 10 cm.

const MAX := 32
const SMALL := 0.026              ## Tek dokunuşun yarıçapı
const LARGE := 0.072              ## Uzun basınca varılan yarıçap
const GROW_TIME := 1.1
const MERGED_MAX := 0.11
const TOUCH := 0.85               ## Yarıçaplar toplamının bu kadarı yakınlıkta birleşir

var at := PackedVector2Array()
var size := PackedFloat32Array()

var _shown := PackedFloat32Array()    ## Ekrandaki yarıçap; hedefe yaylanarak varır
var _speed := PackedFloat32Array()
var _moving := true


func count() -> int:
	return at.size()


func add(p: Vector2) -> void:
	at.append(p)
	size.append(SMALL)
	_shown.append(SMALL * 0.3)
	_speed.append(0.0)
	_moving = true


## Basılı tutulan son damlayı büyütür.
func grow(delta: float) -> void:
	size[-1] = minf(size[-1] + (LARGE - SMALL) / GROW_TIME * delta, LARGE)
	_moving = true


## Son damla bırakılınca değdiği damlalarla birleşir; hacim korunur.
func settle() -> void:
	var i := count() - 1
	var j := 0
	while j < i:
		if at[i].distance_to(at[j]) < (size[i] + size[j]) * TOUCH:
			var a := pow(size[i], 3.0)
			var b := pow(size[j], 3.0)
			at[i] = (at[i] * a + at[j] * b) / (a + b)
			size[i] = minf(pow(a + b, 1.0 / 3.0), MERGED_MAX)
			_shown[i] = maxf(_shown[i], _shown[j])
			_remove(j)
			i -= 1
			j = 0
		else:
			j += 1
	_moving = true


## Rulonun değdiği damlaları emer; emilen toplam yarıçapı döndürür.
func absorb(p: Vector2, axis: Vector2, half: Vector2) -> float:
	var taken := 0.0
	for i in count():
		if size[i] <= 0.0:
			continue
		var d := at[i] - p
		var gap := Vector2(maxf(absf(d.dot(axis)) - half.x, 0.0), d.cross(axis)).length()
		if gap < half.y + size[i] * 0.5:
			taken += size[i]
			size[i] = 0.0          # Ekranda sönünce advance siler
			_moving = true
	return taken


## Üstüne maske sürülen damlalar silinir.
func wipe_under(mask: MaskLayer) -> void:
	for i in range(count() - 1, -1, -1):
		if mask.thickness_at(at[i]) >= MaskLayer.EDGE:
			_remove(i)


func advance(delta: float, material: ShaderMaterial) -> void:
	if not _moving:
		return
	_moving = false
	var h := minf(delta, 0.03)
	for i in range(count() - 1, -1, -1):
		if size[i] <= 0.0 and _shown[i] < 0.004:
			_remove(i)
	var data := PackedVector4Array()
	for i in count():
		if size[i] <= 0.0:
			_shown[i] = maxf(_shown[i] - (_shown[i] * 9.0 + 0.02) * h, 0.001)
			_moving = true
		else:
			_speed[i] += ((size[i] - _shown[i]) * 420.0 - _speed[i] * 17.0) * h
			_shown[i] = maxf(_shown[i] + _speed[i] * h, 0.001)
		if absf(size[i] - _shown[i]) > 0.0001 or absf(_speed[i]) > 0.001:
			_moving = true
		data.append(Vector4(at[i].x, at[i].y, _shown[i], fmod(at[i].x * 37.0 + at[i].y * 91.0, TAU)))
	material.set_shader_parameter("drop_count", count())
	data.resize(MAX)
	material.set_shader_parameter("drops", data)


func snapshot() -> Dictionary:
	var state := {"at": PackedVector2Array(), "size": PackedFloat32Array()}
	for i in count():
		if size[i] > 0.0:       # Emilmekte olanlar kaydedilmez
			state.at.append(at[i])
			state.size.append(size[i])
	return state


func restore(state: Dictionary) -> void:
	at = state.at.duplicate()
	size = state.size.duplicate()
	_shown = size.duplicate()
	_speed.resize(size.size())
	_speed.fill(0.0)
	_moving = true


func _remove(i: int) -> void:
	at.remove_at(i)
	size.remove_at(i)
	_shown.remove_at(i)
	_speed.remove_at(i)
	_moving = true
