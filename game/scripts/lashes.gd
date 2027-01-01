class_name Lashes
extends Node3D
## İpek kirpik: her gözde sıralı yerlere demet demet yapıştırılır, kurutulur ve taranır.

const Z := 5.6
const EYE := Vector2(0.329, 0.38)
const PER_EYE := 15
const LENGTHS: PackedInt32Array = [8, 10, 12, 14]     ## mm
const HAIRS := 5                  ## Bir demetteki kirpik
const REACH := 0.045
const GLUE_DIP := 8               ## Bir batırmayla yapışan demet
const DRY_TIME := 1.2             ## Tam hızda yelpazeyle (sn)
const COMB_REACH := 0.075
const INK := Color("17110f")
## Kapak çizgisi (mm): dışa doğru -18..18, 3 mm aralıkla; face.gdshader ile aynı
const LID_OPEN: PackedFloat32Array = [-0.65, -0.65, -0.65, 1.33, 2.61, 3.22, 3.53, 3.44, 2.92, 2.12, 0.74, -0.35, -0.35]
const LID_SHUT: PackedFloat32Array = [-2.15, -2.15, -2.15, -3.3, -3.7, -4.11, -4.36, -4.44, -4.36, -3.86, -2.92, -1.45, -1.45]

var glue := 0
var pads: Array[bool] = [false, false]      ## Sol ve sağ göz (ekranda)

var _size := PackedInt32Array()             ## LENGTHS sırası, -1 boş
var _wet := PackedFloat32Array()
var _messy := PackedFloat32Array()          ## Taranmamış demetin eğikliği
var _pad_shown := Vector2.ZERO
var _set: Array[Strands] = []               ## Her demet ayrı ağ: takınca yalnız o yenilenir
var _hand := Strands.new()
var _dirty := true                          ## Hepsi yeniden kurulsun
var _changed: Dictionary[int, bool] = {}    ## Yeniden kurulacak demetler
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	position.z = Z
	for slot in PER_EYE * 2:
		var one := Strands.new()
		one.sorting_offset = slot * 0.0001         # Üst üste binen demetlerin sırası sabit kalsın
		if slot > 0:
			one.material = _set[0].material
			one.material_override = one.material
		_set.append(one)
		add_child(one)
	add_child(_hand)
	_hand.position.z = 0.02
	_rng.seed = 7
	_size.resize(PER_EYE * 2)
	_size.fill(-1)
	_wet.resize(PER_EYE * 2)
	_messy.resize(PER_EYE * 2)


static func eye_of(p: Vector2) -> int:
	return 0 if p.x < 0.0 else 1


func count() -> int:
	return _size.size() - _size.count(-1)


func is_wet() -> bool:
	return Array(_wet).any(func(v: float) -> bool: return v > 0.0)


func is_tidy() -> bool:
	return Array(_messy).all(func(v: float) -> bool: return v == 0.0)


func has_pads() -> bool:
	return pads[0] or pads[1]


## Kirpik dibi; lids 0 açık, 1 kapalı.
static func root_at(slot: int, lids: float) -> Vector2:
	return lid_at(lerpf(-10.0, 13.5, float(slot % PER_EYE) / (PER_EYE - 1)), -1.0 if slot < PER_EYE else 1.0, lids)


## Kapak kenarında bir nokta; out: göz ortasından dışa doğru uzaklık (mm).
static func lid_at(out: float, side: float, lids: float) -> Vector2:
	var k := clampf((out + 18.0) / 3.0, 0.0, 11.999)
	var i := int(k)
	var y := lerpf(lerpf(LID_OPEN[i], LID_OPEN[i + 1], k - i), lerpf(LID_SHUT[i], LID_SHUT[i + 1], k - i), lids)
	return Vector2((EYE.x + out / 100.0) * side, EYE.y + y / 100.0)


## Kapalı göze göre en yakın yer; reach içinde yoksa -1.
func nearest(p: Vector2, reach := REACH) -> int:
	var best := reach
	var found := -1
	for slot in _size.size():
		var d := root_at(slot, 1.0).distance_to(p - Vector2(0, 0.006))
		if d < best:
			best = d
			found = slot
	return found


func on_eye(p: Vector2) -> bool:
	return absf(absf(p.x) - EYE.x) < 0.21 and p.y > 0.17 and p.y < 0.45


func toggle_pad(eye: int) -> void:
	pads[eye] = not pads[eye]


func can_place(slot: int, size: int) -> bool:
	return slot >= 0 and glue > 0 and pads[eye_of(root_at(slot, 1.0))] and _size[slot] != size


func place(slot: int, size: int) -> void:
	_size[slot] = size
	_wet[slot] = 1.0
	_messy[slot] = _rng.randf_range(0.14, 0.30) * (1.0 if _rng.randf() < 0.5 else -1.0)
	glue -= 1
	_changed[slot] = true


func blow(p: Vector2, radius: float, amount: float) -> void:
	for slot in _size.size():
		if _wet[slot] > 0.0:
			var near := smoothstep(radius, radius * 0.4, root_at(slot, 1.0).distance_to(p))
			if near > 0.0:
				var before := ceili(_wet[slot] * 8.0)
				_wet[slot] = maxf(_wet[slot] - amount * near / DRY_TIME, 0.0)
				if ceili(_wet[slot] * 8.0) != before:
					_changed[slot] = true     # Parlaklık basamak basamak söner


func comb(a: Vector2, b: Vector2) -> bool:
	var way := maxf(a.distance_to(b), 0.004)
	var changed := false
	for slot in _size.size():
		if _messy[slot] == 0.0:
			continue
		var at := root_at(slot, 1.0) - Vector2(0, 0.02)
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < COMB_REACH:
			_messy[slot] = move_toward(_messy[slot], 0.0, way * 2.2)
			_changed[slot] = true
			changed = true
	return changed


## Aşama biterken: pedler çıkar, tutkal kurumuş sayılır.
func wrap_up() -> void:
	pads = [false, false]
	_wet.fill(0.0)
	_dirty = true


func advance(delta: float, face: ShaderMaterial, lids: float, breath: float, hand: Vector2, holding: bool, size: int) -> void:
	position.y = breath
	var goal := Vector2(1.0 if pads[0] else 0.0, 1.0 if pads[1] else 0.0)
	if _pad_shown != goal:
		_pad_shown = _pad_shown.move_toward(goal, delta * 5.0)
		face.set_shader_parameter("pads", _pad_shown)
	_set[0].material.set_shader_parameter("lids", lids)
	if _dirty:
		_dirty = false
		for slot in _size.size():
			_changed[slot] = true
	for slot in _changed:
		if _size[slot] >= 0:
			_fan(_set[slot], slot, _size[slot], _messy[slot], 1.0)
			if _wet[slot] > 0.0:
				_glint(slot)
		_set[slot].commit()
	_changed.clear()
	_hand.visible = holding
	if holding:
		# Cımbızın ucundaki demet ve yapışacağı yerin gölgesi
		var slot := nearest(hand)
		if can_place(slot, size):
			_fan(_hand, slot, size, 0.0, 0.38)
		_fan(_hand, PER_EYE + 6, size, 0.0, 1.0 if glue > 0 else 0.55, hand - root_at(PER_EYE + 6, 1.0))
		_hand.material.set_shader_parameter("lids", 1.0)
		_hand.commit()


func snapshot() -> Dictionary:
	return {"size": _size.duplicate(), "wet": _wet.duplicate(), "messy": _messy.duplicate(), "pads": pads.duplicate(), "glue": glue}


func restore(state: Dictionary) -> void:
	_size = state.size.duplicate()
	_wet = state.wet.duplicate()
	_messy = state.messy.duplicate()
	pads.assign(state.pads)
	glue = state.glue
	_dirty = true


## Bir demet: ortak kökten yelpaze gibi açılan kirpikler, açık ve kapalı biçimleriyle.
func _fan(target: Strands, slot: int, size: int, messy: float, alpha: float, shift := Vector2.ZERO) -> void:
	var side := -1.0 if slot < PER_EYE else 1.0
	var t := float(slot % PER_EYE) / (PER_EYE - 1)
	var up := root_at(slot, 0.0) + shift
	var down := root_at(slot, 1.0) + shift
	var reach := LENGTHS[size] / 100.0 * 0.58
	for h in HAIRS:
		var k := (h - (HAIRS - 1) * 0.5) / (HAIRS - 1)
		var lean := (t - 0.40) * 1.45 + k * 0.42 + messy
		var long := reach * (1.0 - 0.22 * k * k * 4.0 * 0.5 - 0.05 * fmod(slot * 0.37 + h * 0.61, 1.0))
		var opened := PackedVector2Array()
		var shut := PackedVector2Array()
		for n in 8:
			var s := n / 7.0
			var spread := k * 0.004
			opened.append(up + Vector2((sin(lean) * pow(s, 0.9) + spread) * side * 1.0, 0.0) * Vector2(long, 1.0)
					+ Vector2(spread * side, long * 1.18 * cos(lean * 0.75) * (pow(s, 1.25) - 0.16 * sin(PI * s))))
			shut.append(down + Vector2(spread * side + sin(lean) * s * side * long,
					-long * cos(lean * 0.8) * (0.92 * pow(s, 0.85) - 0.24 * s * s * s)))
		target.add(opened, 0.00125, Color(INK, 0.96 * alpha), shut)


## Yaş tutkalın kökteki ince parlaklığı.
func _glint(slot: int) -> void:
	var up := root_at(slot, 0.0)
	var down := root_at(slot, 1.0)
	var half := Vector2(0.0045, 0.0)
	_dab(_set[slot], up, down, half, Color(0.10, 0.09, 0.10, 0.9 * _wet[slot]), 0.0022)
	_dab(_set[slot], up + Vector2(0, 0.001), down + Vector2(0, 0.001), half * 0.5, Color(0.92, 0.95, 1.0, 0.85 * _wet[slot]), 0.0007)


func _dab(target: Strands, up: Vector2, down: Vector2, half: Vector2, color: Color, width: float) -> void:
	target.add(PackedVector2Array([up - half, up, up + half]), width, color, PackedVector2Array([down - half, down, down + half]), 0.0)
