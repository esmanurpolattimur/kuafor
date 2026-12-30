class_name Brows
extends Node3D
## Kaş alma: kaşın çizgisinden taşan tüyler önce taranır, sonra cımbızla tek tek çekilir.

const Z := 5.4
## Kaşın korunan biçimi: burundan uzaklık, üst ve alt kenar
const SHAPE := [[0.135, 0.603, 0.563], [0.19, 0.640, 0.586], [0.25, 0.665, 0.598], [0.31, 0.681, 0.622],
	[0.37, 0.686, 0.628], [0.43, 0.676, 0.629], [0.49, 0.643, 0.609], [0.555, 0.606, 0.592]]
const PER_SIDE := 17
const REACH := 0.040              ## Cımbızın tüyü yakaladığı uzaklık
const COMB_REACH := 0.075
const COMBED := 0.6               ## Bu kadar taranan tüy çekilebilir
const PULL_WITH := 0.070          ## Çıkma yönünde çekince kopma uzaklığı
const PULL_AGAINST := 0.130
const HAIR := Color("241a16")
const SPOTS := 12
const SPOT_TIME := 9.0            ## Çekilen yerdeki pembeliğin sönmesi (sn)

var roots := PackedVector2Array()
var opened := false               ## Aşamaya girilmeden taşan tüyler görünmez
var held := -1
var tip := Vector2.ZERO           ## Cımbızın ucu
var guide := false:               ## Beyaz şekil çizgisi
	set(value):
		guide = value
		_guide_goal = 1.0 if value else 0.0

var _from := Vector2.ZERO             ## Tüyün tutulduğu yer
var _flat := PackedFloat32Array()     ## Taranmamış açı
var _up := PackedFloat32Array()       ## Taranmış açı
var _length := PackedFloat32Array()
var _combed := PackedFloat32Array()
var _gone := PackedByteArray()
var _spots: Array[Vector4] = []       ## xy: yer, z: tazelik
var _loose: Array[Dictionary] = []    ## Çekilmiş, cımbızda duran ya da düşen tüyler
var _hairs := Strands.new()
var _line := Strands.new()
var _guide_goal := 0.0
var _guide_shown := 0.0
var _fade := 0.0
var _dirty := true


func _ready() -> void:
	position.z = Z
	add_child(_line)
	add_child(_hairs)
	_hairs.position.z = 0.01
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for side: float in [-1.0, 1.0]:
		for i in PER_SIDE:
			var x: float
			var y: float
			if i < 3:                                   # İki kaşın arası
				x = rng.randf_range(0.035, 0.115)
				y = rng.randf_range(0.565, 0.625)
			elif i < 13:                                # Kaşın altı
				x = lerpf(0.17, 0.52, (i - 3 + rng.randf_range(0.1, 0.9)) / 10.0)
				y = edges(x).y - rng.randf_range(0.014, 0.046)
			else:                                       # Üstü
				x = lerpf(0.18, 0.46, (i - 13 + rng.randf_range(0.2, 0.8)) / 4.0)
				y = edges(x).x + rng.randf_range(0.010, 0.026)
			roots.append(Vector2(x * side, y))
			var slope := atan2(edges(x + 0.03).x - edges(x - 0.03).x, 0.06)
			_flat.append(slope + rng.randf_range(-0.25, 0.05))
			_up.append(slope + rng.randf_range(0.55, 1.05))
			_length.append(rng.randf_range(0.042, 0.070))
			_combed.append(0.0)
			_gone.append(0)
	# Şekil çizgisi: kaşın çevresinde ince beyaz kalem izi
	for side: float in [-1.0, 1.0]:
		var loop := PackedVector2Array()
		for i in 81:
			var a := PI * i / 40.0                       # Uçları yuvarlanan kapalı eğri
			var x := lerpf(0.128, 0.570, 0.5 - 0.5 * cos(a))
			var e := edges(x)
			var bulge := pow(absf(sin(a)), 0.45) * signf(sin(a))
			loop.append(Vector2(x * side, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.006) * bulge))
		loop[80] = loop[0]
		_line.add(loop, 0.0016, Color(1.0, 0.98, 0.95, 0.85), PackedVector2Array(), 0.0)
	_line.commit()


## Kaşın o hizadaki üst (x) ve alt (y) kenarı.
static func edges(x: float) -> Vector2:
	x = clampf(absf(x), SHAPE[0][0], SHAPE[-1][0])
	for i in SHAPE.size() - 1:
		if x <= SHAPE[i + 1][0]:
			var k: float = (x - SHAPE[i][0]) / (SHAPE[i + 1][0] - SHAPE[i][0])
			var a: Array = SHAPE[maxi(i - 1, 0)]
			var d: Array = SHAPE[mini(i + 2, SHAPE.size() - 1)]
			return Vector2(cubic_interpolate(SHAPE[i][1], SHAPE[i + 1][1], a[1], d[1], k),
					cubic_interpolate(SHAPE[i][2], SHAPE[i + 1][2], a[2], d[2], k))
	return Vector2(SHAPE[-1][1], SHAPE[-1][2])


static func in_shape(p: Vector2) -> bool:
	var e := edges(p.x)
	return absf(p.x) > SHAPE[0][0] and absf(p.x) < SHAPE[-1][0] and p.y < e.x and p.y > e.y


func total() -> int:
	return roots.size()


func plucked() -> int:
	return _gone.count(1)


func is_gone(i: int) -> bool:
	return _gone[i] == 1


## Tüy ağda bandıyla çıktı.
func wax_off(i: int) -> void:
	_gone[i] = 1
	_mark(roots[i])
	_dirty = true


func open() -> void:
	opened = true
	_dirty = true


## Fırçanın bir darbesi. Bir tüy oynadıysa true.
func comb(a: Vector2, b: Vector2) -> bool:
	var way := maxf(a.distance_to(b), 0.004)
	var changed := false
	for i in total():
		if _gone[i] == 1 or _combed[i] >= 1.0:
			continue
		if Geometry2D.get_closest_point_to_segment(_middle(i), a, b).distance_to(_middle(i)) < COMB_REACH:
			_combed[i] = minf(_combed[i] + way * 7.0, 1.0)
			changed = true
	_dirty = _dirty or changed
	return changed


## Cımbızı kapatır. Boş metin: tüy tutuldu; değilse oyuncuya söylenecek söz.
func grab(p: Vector2) -> String:
	tip = p
	var best := REACH
	var found := -1
	for i in total():
		if _gone[i] == 1:
			continue
		var c := curve(i)
		var d := INF                                    # Tüyün en yakın noktası
		for n in 6:
			d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, c[n], c[n + 1])))
		if d < best:
			best = d
			found = i
	if found < 0:
		if plucked() == total():
			return "kaşlar tertemiz"
		return "kaşın kendi şekli bozulmasın" if in_shape(p) else "çizginin dışındaki bir tüyü tut"
	if _combed[found] < COMBED:
		return "önce kaşı fırçayla tara"
	held = found
	_from = p
	_dirty = true
	return ""


## Tutulan tüyü çeker; koptuysa true.
func pull(p: Vector2) -> bool:
	if held < 0:
		return false
	var away := p - _from
	var c := curve(held)
	var need := (PULL_WITH if away.normalized().dot((c[6] - c[0]).normalized()) > 0.25 else PULL_AGAINST)     # Nereden tutulursa tutulsun aynı çekiş
	if away.length() < need:
		return false
	_gone[held] = 1
	_mark(roots[held])
	var shape := PackedVector2Array()
	for q in c:
		shape.append((q - c[6]).rotated(0.4))
	_loose.append({"shape": shape, "at": p, "speed": Vector2.ZERO, "life": 1.0, "falling": false})
	held = -1
	_dirty = true
	return true


func let_go() -> void:
	held = -1
	for hair in _loose:
		hair.falling = true
	_dirty = true


func advance(delta: float, material: ShaderMaterial, tool_tip: Vector2, breath: float) -> void:
	position.y = breath
	tip = tool_tip
	_fade = move_toward(_fade, 1.0 if opened else 0.0, delta * 2.0)
	_guide_shown = move_toward(_guide_shown, _guide_goal, delta * 3.0)
	_hairs.material.set_shader_parameter("fade", _fade)
	_line.material.set_shader_parameter("fade", _guide_shown)
	_hairs.visible = _fade > 0.0
	_line.visible = _guide_shown > 0.0
	for i in range(_loose.size() - 1, -1, -1):
		var hair := _loose[i]
		_dirty = true
		if hair.falling:
			hair.speed += Vector2(sin(hair.life * 14.0) * 0.6, -2.6) * delta
			hair.at += hair.speed * delta
			hair.life -= delta * 1.6
			if hair.life <= 0.0:
				_loose.remove_at(i)
		else:
			hair.at = tip
	if not _spots.is_empty():
		for i in range(_spots.size() - 1, -1, -1):
			_spots[i].z -= delta / SPOT_TIME
			if _spots[i].z <= 0.0:
				_spots.remove_at(i)
		_send_spots(material)
	if held >= 0:
		_dirty = true
	if _dirty:
		_draw_hairs()


func snapshot() -> Dictionary:
	return {"combed": _combed.duplicate(), "gone": _gone.duplicate()}


func restore(state: Dictionary) -> void:
	_combed = state.combed.duplicate()
	_gone = state.gone.duplicate()
	held = -1
	_loose.clear()
	_dirty = true


## Tüyün eğrisi; first true ise hiç dokunulmamış hâli.
func curve(i: int, first := false) -> PackedVector2Array:
	var side := signf(roots[i].x)
	var k := 0.0 if first else smoothstep(0.0, 1.0, _combed[i])
	var angle := lerpf(_flat[i], _up[i], k)
	var step := _length[i] * lerpf(0.80, 1.0, k) / 6.0
	var p := roots[i]
	var out := PackedVector2Array([p])
	for n in 6:
		p += Vector2(cos(angle) * side, sin(angle)) * step
		angle -= 0.10
		out.append(p)
	return out


func _middle(i: int) -> Vector2:
	return curve(i)[3]


func _mark(at: Vector2) -> void:
	_spots.append(Vector4(at.x, at.y, 1.0, 0.0))
	if _spots.size() > SPOTS:
		_spots.pop_front()


func _send_spots(material: ShaderMaterial) -> void:
	var data := PackedVector4Array(_spots)
	material.set_shader_parameter("spot_count", _spots.size())
	data.resize(SPOTS)
	material.set_shader_parameter("spots", data)


func _draw_hairs() -> void:
	_dirty = false
	for i in total():
		if _gone[i] == 1:
			continue
		var c := curve(i)
		if i == held:
			# Kök ciltte, uç cımbızda: tüy gerilir, dibi hafifçe kalkar
			var root := roots[i] + (tip - roots[i]).limit_length(0.012)
			var bend := root + (c[2] - c[0])
			for n in 7:
				var s := n / 6.0
				c[n] = root.lerp(bend, s).lerp(bend.lerp(tip, s), s)
		_hairs.add(c, 0.00105, Color(HAIR, lerpf(0.62, 0.95, _combed[i])))
	for hair in _loose:
		var c := PackedVector2Array()
		for q: Vector2 in hair.shape:
			c.append(hair.at + q)
		_hairs.add(c, 0.00105, Color(HAIR, clampf(hair.life * 1.5, 0.0, 0.95)))
	_hairs.commit()
