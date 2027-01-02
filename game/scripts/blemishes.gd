class_name Blemishes
extends RefCounted
## Müşterinin sivilceleri: sıkılır, içi çıkar, silinir, kızarıklığı söner. 1 birim = 10 cm.

const MAX := 12
## Olabilecek yerler: x, y, yarıçap. Göz, dudak, kaş ve saç çizgisinden uzaktır.
const SPOTS: PackedVector3Array = [
	Vector3(0.40, -0.06, 0.030), Vector3(-0.14, 0.76, 0.027), Vector3(-0.43, -0.10, 0.033), Vector3(0.13, -0.55, 0.030),
	Vector3(0.22, 0.79, 0.024), Vector3(-0.34, -0.31, 0.025), Vector3(-0.10, -0.62, 0.024), Vector3(0.33, -0.30, 0.033),
	Vector3(0.05, 0.69, 0.022), Vector3(-0.30, 0.08, 0.023), Vector3(0.50, 0.10, 0.023), Vector3(-0.32, 0.72, 0.022),
]
const LARGE := 0.029              ## Bundan büyüğü iki kez sıkılır
const REACH := 0.075              ## Halka bu uzaklıktan sivilceye oturur
const SLIP := 0.11                ## Basarken bu kadar uzaklaşınca halka kayar
const QUICK := 0.75               ## En küçüğün ve en büyüğün sıkılma süresi (sn)
const SLOW := 1.35
const PLUGS := 46                 ## Burundaki küçük tıkalı gözenekler
const RING := 0.048               ## Halkanın içine düşen gözenekler birlikte sıkılır
const PLUG_TIME := 0.55
const SCAR := 0.20                ## Kendi hâline bırakılınca kalan pembelik

var at := PackedVector2Array()
var size := PackedFloat32Array()
var swell := PackedFloat32Array()     ## Kabarıklık, 0..1
var core := PackedFloat32Array()      ## İçinde kalan, 0..1
var thread := PackedFloat32Array()    ## Cilde çıkan, 0..1
var red := PackedFloat32Array()       ## Kızarıklık, 0..1
var held := -1                        ## Sıkılan sivilce
var force := 0.0                      ## Sıkmanın ilerleyişi, 0..1

## Burundaki küçük gözenekler: halka bastırılarak üstlerinde gezdirilir
var plug_at := PackedVector2Array()
var plug_size := PackedFloat32Array()
var plug_core := PackedFloat32Array()
var plug_thread := PackedFloat32Array()
var plug_red := PackedFloat32Array()
var on_nose := false                  ## Halka burunda basılı

var _plug_push := PackedFloat32Array()
var _squeeze := 0.0
var _squeeze_at := Vector2.ZERO
var _moving := true


## Yüze count sivilce yerleştirir; aynı seed aynı yerleri verir.
func appear(count: int, seed_ := 0) -> void:
	at = PackedVector2Array()
	size = PackedFloat32Array()
	swell = PackedFloat32Array()
	core = PackedFloat32Array()
	thread = PackedFloat32Array()
	red = PackedFloat32Array()
	for i in mini(count, MAX):
		var spot := SPOTS[(i + seed_ * 5) % SPOTS.size()]
		at.append(Vector2(spot.x, spot.y))
		size.append(spot.z)
		swell.append(1.0)
		core.append(1.0)
		thread.append(0.0)
		red.append(0.75)
	held = -1
	_fill_nose(seed_)
	_moving = true


## Gözenekler burnun biçimini izler: sırtta dar, kanatlarda geniş.
func _fill_nose(seed_: int) -> void:
	plug_at = PackedVector2Array()
	plug_size = PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 711 + seed_
	for k in 4000:
		if plug_at.size() >= PLUGS:
			break
		var y := lerpf(0.026, 0.31, pow(rng.randf(), 1.9))
		var wide := lerpf(0.142, 0.050, smoothstep(0.06, 0.20, y))
		var p := Vector2(rng.randf_range(-wide, wide), y)
		if absf(p.x) > 0.035 and y < 0.045:      # burun deliklerinin üstü
			continue
		var gap := lerpf(0.0200, 0.0400, smoothstep(0.12, 0.30, y))      # yukarı doğru seyrelir
		if Array(plug_at).all(func(q: Vector2) -> bool: return q.distance_to(p) > gap):
			plug_at.append(p)
			plug_size.append(rng.randf_range(0.0062, 0.0098))
	var n := plug_at.size()
	for list: String in ["plug_core", "plug_thread", "plug_red", "_plug_push"]:
		var fresh := PackedFloat32Array()
		fresh.resize(n)
		fresh.fill(1.0 if list == "plug_core" else 0.35 if list == "plug_red" else 0.0)
		set(list, fresh)


func count() -> int:
	return at.size()


## Tamamen boşalanlar
func popped() -> int:
	return Array(core).count(0.0)


## İçi boşalmış ve üstü silinmiş olanlar
func cleaned() -> int:
	var n := 0
	for i in count():
		n += int(core[i] <= 0.0 and thread[i] <= 0.0)
	return n


func plugs_out() -> int:
	return Array(plug_core).count(0.0)


## Yüzde ne sıkılacak ne silinecek bir şey kaldı.
func all_clear() -> bool:
	return cleaned() == count() and plugs_out() == plug_at.size() and Array(plug_thread).max() <= 0.0


func all_out() -> bool:
	return popped() == count() and plugs_out() == plug_at.size()


## Silinmeyi bekleyen var mı?
func is_messy() -> bool:
	return Array(thread).any(func(v: float) -> bool: return v > 0.0) or Array(plug_thread).any(func(v: float) -> bool: return v > 0.0)


## Halkanın altında dolu gözenek var mı?
func over_plugs(p: Vector2, reach := RING) -> bool:
	for i in plug_at.size():
		if plug_core[i] > 0.0 and plug_at[i].distance_to(p) < reach:
			return true
	return false


## Halkanın içindeki gözenekleri sıkar; bu karede boşalanların sayısını döndürür.
func press_nose(p: Vector2, delta: float) -> int:
	var out := 0
	_squeeze_at = p
	_moving = true
	for i in plug_at.size():
		if plug_core[i] <= 0.0:
			continue
		if plug_at[i].distance_to(p) < RING:
			# Her biri biraz başka sürede çıkar
			_plug_push[i] += delta / (PLUG_TIME * (0.7 + 0.6 * fmod(plug_at[i].x * 731.0 + 50.0, 1.0)))
		else:
			_plug_push[i] = maxf(_plug_push[i] - delta * 2.0, 0.0)
		plug_thread[i] = 0.6 * smoothstep(0.3, 1.0, _plug_push[i])
		if _plug_push[i] >= 1.0:
			plug_core[i] = 0.0
			plug_thread[i] = 1.0
			plug_red[i] = 1.0
			out += 1
	return out


## p'ye en yakın, hâlâ dolu sivilce; reach içinde yoksa -1.
func nearest(p: Vector2, reach := INF) -> int:
	var best := -1
	for i in count():
		var d := at[i].distance_to(p)
		if core[i] > 0.0 and d < reach:
			reach = d
			best = i
	return best


func grab(p: Vector2) -> bool:
	held = nearest(p, REACH)
	force = 0.0
	on_nose = held < 0 and over_plugs(p)
	return held >= 0 or on_nose


## Basılı tutulan sivilceyi sıkar; içi çıktığı anda true.
func press(delta: float) -> bool:
	if held < 0:
		return false
	_moving = true
	var i := held
	force += delta / remap(size[i], 0.022, 0.033, QUICK, SLOW)
	thread[i] = maxf(thread[i], 0.55 * smoothstep(0.45, 1.0, force))
	red[i] = minf(red[i] + delta * 0.25, 1.0)
	if force < 1.0:
		return false
	core[i] = 0.5 if size[i] > LARGE and core[i] > 0.5 else 0.0
	thread[i] = 1.0
	swell[i] = 0.70 if core[i] > 0.0 else 0.38
	red[i] = 1.0
	held = -1
	return true


## Erken bırakılırsa içi geri çekilir, yeri biraz kızarır.
func let_go() -> void:
	if held >= 0 and core[held] >= 1.0:
		thread[held] = 0.0
	held = -1
	if on_nose:
		on_nose = false
		for i in plug_at.size():
			_plug_push[i] = 0.0
			if plug_core[i] > 0.0:
				plug_thread[i] = 0.0
	_moving = true


## Çıkanı siler; bir şey silindiyse true.
func wipe(a: Vector2, b: Vector2, radius: float) -> bool:
	var changed := false
	for i in count():
		if thread[i] > 0.0 and i != held and Geometry2D.get_closest_point_to_segment(at[i], a, b).distance_to(at[i]) < radius + size[i]:
			thread[i] = 0.0
			changed = true
	for i in plug_at.size():
		if plug_thread[i] > 0.0 and plug_core[i] <= 0.0 and Geometry2D.get_closest_point_to_segment(plug_at[i], a, b).distance_to(plug_at[i]) < radius + plug_size[i]:
			plug_thread[i] = 0.0
			changed = true
	_moving = _moving or changed
	return changed


## Yedirilen serum boşalmış sivilcenin kızarıklığını alır.
func calm(p: Vector2, radius: float, amount: float) -> void:
	for i in count():
		if core[i] <= 0.0 and thread[i] <= 0.0 and at[i].distance_to(p) < radius:
			red[i] = maxf(red[i] - amount, 0.0)
			swell[i] = maxf(swell[i] - amount, 0.0)
			_moving = true
	for i in plug_at.size():
		if plug_core[i] <= 0.0 and plug_thread[i] <= 0.0 and plug_at[i].distance_to(p) < radius:
			plug_red[i] = maxf(plug_red[i] - amount, 0.0)
			_moving = true


func advance(delta: float, material: ShaderMaterial) -> void:
	for i in count():
		if core[i] <= 0.0 and thread[i] <= 0.0 and (red[i] > SCAR or swell[i] > 0.0):
			red[i] = maxf(red[i] - delta * 0.05, minf(red[i], SCAR))
			swell[i] = maxf(swell[i] - delta * 0.05, 0.0)
			_moving = true
	for i in plug_at.size():
		if plug_core[i] <= 0.0 and plug_thread[i] <= 0.0 and plug_red[i] > 0.0:
			plug_red[i] = maxf(plug_red[i] - delta * 0.08, 0.0)
			_moving = true
	if held >= 0:
		_squeeze_at = at[held]
	var goal := 0.35 + 0.65 * force if held >= 0 else 0.8 if on_nose else 0.0
	if _squeeze != goal:
		_squeeze = move_toward(_squeeze, goal, delta * 6.0)
		_moving = true
	if not _moving:
		return
	_moving = false
	var place := PackedVector4Array()
	var look := PackedVector4Array()
	for i in count():
		place.append(Vector4(at[i].x, at[i].y, size[i], fmod(absf(at[i].x * 53.0 + at[i].y * 97.0), TAU)))
		look.append(Vector4(swell[i], core[i], thread[i], red[i]))
	place.resize(MAX)
	look.resize(MAX)
	material.set_shader_parameter("blemish_count", count())
	material.set_shader_parameter("blemishes", place)
	material.set_shader_parameter("blemish_look", look)
	var spots := PackedVector4Array()
	var state := PackedVector4Array()
	for i in plug_at.size():
		spots.append(Vector4(plug_at[i].x, plug_at[i].y, plug_size[i], fmod(absf(plug_at[i].x * 173.0 + plug_at[i].y * 311.0), TAU)))
		state.append(Vector4(0.22 + 0.34 * plug_core[i], plug_core[i], plug_thread[i], plug_red[i] * 0.6))
	spots.resize(PLUGS)
	state.resize(PLUGS)
	material.set_shader_parameter("plug_count", plug_at.size())
	material.set_shader_parameter("plugs", spots)
	material.set_shader_parameter("plug_look", state)
	material.set_shader_parameter("squeeze", Vector3(_squeeze_at.x, _squeeze_at.y, _squeeze))


func snapshot() -> Dictionary:
	return {"swell": swell.duplicate(), "core": core.duplicate(), "thread": thread.duplicate(), "red": red.duplicate(),
			"plug_core": plug_core.duplicate(), "plug_thread": plug_thread.duplicate(), "plug_red": plug_red.duplicate()}


func restore(state: Dictionary) -> void:
	swell = state.swell.duplicate()
	core = state.core.duplicate()
	thread = state.thread.duplicate()
	red = state.red.duplicate()
	plug_core = state.plug_core.duplicate()
	plug_thread = state.plug_thread.duplicate()
	plug_red = state.plug_red.duplicate()
	_plug_push.fill(0.0)
	on_nose = false
	held = -1
	_moving = true
