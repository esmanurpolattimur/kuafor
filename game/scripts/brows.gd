class_name Brows
extends Node3D
## Kaş: her tel ayrı ayrı taranır, cımbızla alınır, makasla kısaltılır.

const Z := 5.4
## Kaşın doğal biçimi: burundan uzaklık, üst ve alt kenar
const SHAPE := [[0.135, 0.603, 0.563], [0.19, 0.640, 0.586], [0.25, 0.665, 0.598], [0.31, 0.681, 0.622],
	[0.37, 0.686, 0.628], [0.43, 0.676, 0.629], [0.49, 0.643, 0.609], [0.555, 0.606, 0.592]]
const FULL := 640                 ## Bir kaşın teli
const LOOSE := 52                 ## Bir kaşın çevresindeki dağınık tüy
const REACH := 0.030              ## Cımbızın teli yakaladığı uzaklık
const COMB_REACH := 0.070
const LEAN := 1.15                ## Tarakla telin doğal yönünden en çok sapması (radyan)
const PULL_WITH := 0.070          ## Çıkma yönünde çekince kopma uzaklığı
const PULL_AGAINST := 0.130
const STUB := 0.12                ## Makasın bıraktığı en kısa pay
const LONG := 1.30                ## Ortalamanın bu katından uzun tel kısaltılmalı
const HAIR := Color("241a16")
const SPOTS := 24
const SPOT_TIME := 9.0            ## Çekilen yerdeki pembeliğin sönmesi (sn)
const ROWS := 11

var roots := PackedVector2Array()
var stray := PackedByteArray()    ## Kaşın doğal biçiminin dışındaki tüyler
var held := -1
var tip := Vector2.ZERO           ## Cımbızın ucu

var _rest := PackedFloat32Array()     ## Çıkış açısı
var _angle := PackedFloat32Array()    ## Taranmış açı
var _curl := PackedFloat32Array()
var _length := PackedFloat32Array()
var _width := PackedFloat32Array()
var _shade := PackedFloat32Array()
var _alpha := PackedFloat32Array()
var _own := PackedFloat32Array()      ## Tele özgü küçük sapma, -1..1
var _kept := PackedFloat32Array()     ## Kesimden sonra kalan pay
var _gone := PackedByteArray()
var _long := PackedByteArray()
var _aimed: Array[int] = []           ## Aletin ucundaki, parlayan teller
var _from := Vector2.ZERO             ## Telin tutulduğu yer
var _spots: Array[Vector4] = []       ## xy: yer, z: tazelik
var _falling: Array[Dictionary] = []  ## Çekilmiş ya da kesilmiş parçalar
var _mesh := MultiMesh.new()
var _hairs := MultiMeshInstance3D.new()
var _shadow := MultiMeshInstance3D.new()
var _moving := Strands.new()
var _dirty := true


func _ready() -> void:
	position.z = Z
	_grow()
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_colors = true
	_mesh.use_custom_data = true
	_mesh.mesh = _ribbon()
	_mesh.instance_count = total()
	for i in total():
		_mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(roots[i].x, roots[i].y, 0.0)))
		_push(i)
	for node: MultiMeshInstance3D in [_shadow, _hairs]:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/brow_hair.gdshader")
		material.set_shader_parameter("shadow", node == _shadow)
		material.render_priority = 1 if node == _shadow else 3     # Yüz de saydam çizilir; sıra elle verilir
		node.multimesh = _mesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
		add_child(node)
	_moving.position.z = 0.01
	_moving.material.render_priority = 3
	add_child(_moving)


## Maskenin altında kalan tüy görünmez.
func follow_mask(texture: Texture2D) -> void:
	for node: MultiMeshInstance3D in [_shadow, _hairs]:
		(node.material_override as ShaderMaterial).set_shader_parameter("mask_map", texture)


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


## Kaşın sağ yandaki eğimi (radyan).
static func slope(x: float) -> float:
	x = clampf(absf(x), SHAPE[0][0] + 0.03, SHAPE[-1][0] - 0.03)
	var a := edges(x - 0.03)
	var b := edges(x + 0.03)
	return atan2((b.x + b.y - a.x - a.y) * 0.5, 0.06)


# ------------------------------------------------------------ sayılar

func total() -> int:
	return roots.size()


func plucked() -> int:
	return _gone.count(1)


func strays_total() -> int:
	return stray.count(1)


func strays_gone() -> int:
	var n := 0
	for i in total():
		n += int(stray[i] == 1 and _gone[i] == 1)
	return n


func is_clean() -> bool:
	return strays_gone() == strays_total()


## Makasla kısaltılan tel sayısı.
func trimmed() -> int:
	var n := 0
	for i in total():
		n += int(_gone[i] == 0 and _kept[i] < 1.0)
	return n


func is_gone(i: int) -> bool:
	return _gone[i] == 1


# ------------------------------------------------------------ işlemler

## Tüy ağda bandıyla çıktı.
func wax_off(i: int) -> void:
	_gone[i] = 1
	_mark(roots[i])
	_push(i)


## İp tüyü kökünden aldı; tüy ipin gittiği yöne savrulur.
func thread_off(i: int, way: Vector2) -> void:
	var c := curve(i)
	var shape := PackedVector2Array()
	for q in c:
		shape.append(q - c[6])
	_falling.append({"shape": shape, "at": c[6] + way.normalized() * 0.006, "speed": way.normalized() * 0.25 + Vector2(randf_range(-0.1, 0.1), 0.25),
			"life": 1.0, "falling": true, "width": _width[i]})
	_gone[i] = 1
	_mark(roots[i])
	_push(i)
	_dirty = true


## Fırçanın bir darbesi: teller darbenin yönüne yatar. Bir tel oynadıysa true.
func comb(a: Vector2, b: Vector2) -> bool:
	var way := b - a
	if way.length() < 0.0005:
		return false
	var heading := way.angle()
	var changed := false
	for i in total():
		if _gone[i] == 1 or absf(roots[i].x - b.x) > 0.25:
			continue
		var middle := roots[i] + Vector2.from_angle(_angle[i]) * _length[i] * _kept[i] * 0.5
		var near := Geometry2D.get_closest_point_to_segment(middle, a, b).distance_to(middle)
		if near >= COMB_REACH:
			continue
		var goal := _rest[i] + clampf(angle_difference(_rest[i], heading), -LEAN, LEAN) + _own[i] * 0.13
		var turn := angle_difference(_angle[i], goal)
		if absf(turn) < 0.01:
			continue
		_angle[i] += turn * minf(way.length() * (11.0 + 3.0 * _own[i]) * (1.0 - 0.5 * near / COMB_REACH), 0.9)
		_push(i)
		changed = true
	return changed


## En yakın tel; erişimde yoksa -1.
func nearest(p: Vector2) -> int:
	var best := REACH
	var found := -1
	for i in total():
		if _gone[i] == 1 or p.distance_squared_to(roots[i]) > 0.0225:
			continue
		var c := curve(i)
		for n in 6:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, c[n], c[n + 1]))
			if d < best:
				best = d
				found = i
	return found


## Cımbızı kapatır; tel tutulduysa true.
func grab(p: Vector2) -> bool:
	tip = p
	aim([])
	held = nearest(p)
	_from = p
	if held >= 0:
		_push(held)
	_dirty = true
	return held >= 0


## Tutulan teli çeker; koptuysa true.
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
	_falling.append({"shape": shape, "at": p, "speed": Vector2.ZERO, "life": 1.0, "falling": false, "width": _width[held]})
	held = -1
	_dirty = true
	return true


func let_go() -> void:
	var was := held
	held = -1
	if was >= 0:
		_push(was)
	for hair in _falling:
		hair.falling = true
	_dirty = true


## Makasın ağzına gelen teller ve kesilecekleri pay.
func crossing(a: Vector2, b: Vector2) -> Dictionary[int, float]:
	var found: Dictionary[int, float] = {}
	for i in total():
		if _gone[i] == 1 or Geometry2D.get_closest_point_to_segment(roots[i], a, b).distance_squared_to(roots[i]) > 0.0196:
			continue
		var c := curve(i)
		for n in 6:
			var hit: Variant = Geometry2D.segment_intersects_segment(c[n], c[n + 1], a, b)
			if hit != null:
				var share := _kept[i] * (n + c[n].distance_to(hit) / maxf(c[n].distance_to(c[n + 1]), 0.00001)) / 6.0
				if share < _kept[i] * 0.97 and _kept[i] > STUB:
					found[i] = maxf(share, STUB)
				break
	return found


## Makas kapanır; kesilen tel sayısını döndürür.
func snip(a: Vector2, b: Vector2) -> int:
	var found := crossing(a, b)
	for i in found:
		var c := curve(i)
		var from := found[i] / _kept[i] * 6.0
		var piece := PackedVector2Array()
		for n in 7:
			var s := lerpf(from, 6.0, n / 6.0)
			var k := mini(int(s), 5)
			piece.append(c[k].lerp(c[k + 1], s - k) - c[6])
		_falling.append({"shape": piece, "at": c[6], "speed": Vector2(randf_range(-0.10, 0.10), randf_range(0.05, 0.22)),
				"life": 1.0, "falling": true, "width": _width[i] * 0.8})
		_kept[i] = found[i]
		_push(i)
	_dirty = _dirty or not found.is_empty()
	return found.size()


## Aletin ucundaki telleri parlatır; oyuncu neye dokunacağını görür.
func aim(list: Array) -> void:
	if list == _aimed:
		return
	var old := _aimed
	_aimed = []
	_aimed.assign(list)
	for i in old:
		_push(i)
	for i in _aimed:
		_push(i)


func advance(delta: float, material: ShaderMaterial, tool_tip: Vector2, breath: float) -> void:
	position.y = breath
	tip = tool_tip
	for i in range(_falling.size() - 1, -1, -1):
		var hair := _falling[i]
		_dirty = true
		if hair.falling:
			hair.speed += Vector2(sin(hair.life * 14.0) * 0.6, -2.6) * delta
			hair.at += hair.speed * delta
			hair.life -= delta * 1.6
			if hair.life <= 0.0:
				_falling.remove_at(i)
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
		_draw_moving()


func snapshot() -> Dictionary:
	return {"angle": _angle.duplicate(), "kept": _kept.duplicate(), "gone": _gone.duplicate()}


func restore(state: Dictionary) -> void:
	var angle := _angle
	var kept := _kept
	var gone := _gone
	var was := held
	_angle = state.angle.duplicate()
	_kept = state.kept.duplicate()
	_gone = state.gone.duplicate()
	held = -1
	_falling.clear()
	_aimed.clear()
	for i in total():
		if i == was or angle[i] != _angle[i] or kept[i] != _kept[i] or gone[i] != _gone[i]:
			_push(i)
	_dirty = true


## Telin o anki eğrisi; gölgelendiricideki hesabın aynısı.
func curve(i: int) -> PackedVector2Array:
	var p := roots[i]
	var out := PackedVector2Array([p])
	var step := _length[i] / 6.0
	var angle := _angle[i]
	var full := PackedVector2Array([p])
	for n in 6:
		p += Vector2.from_angle(angle) * step
		angle -= _curl[i]
		full.append(p)
	if _kept[i] >= 1.0:
		return full
	for n in range(1, 7):
		var s := _kept[i] * n
		var k := mini(int(s), 5)
		out.append(full[k].lerp(full[k + 1], s - k))
	return out


# ------------------------------------------------------------ iç işler

## Telleri yerleştirir: burun yanında dik çıkar, gövdede dışa yatar, üst sıra aşağı kıvrılıp alttakilerle birleşir.
func _grow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for side: float in [-1.0, 1.0]:
		for i in FULL:
			var t := (i + rng.randf()) / FULL
			var x := lerpf(SHAPE[0][0] + 0.004, SHAPE[-1][0] - 0.012, t)
			# Baş kısmı seyrek başlar
			if t < 0.10 and rng.randf() > 0.35 + 6.0 * t:
				x = rng.randf_range(0.20, 0.50)
				t = (x - SHAPE[0][0]) / (SHAPE[-1][0] - SHAPE[0][0])
			var e := edges(x)
			var off := clampf(rng.randfn(-0.08, 0.50), -1.0, 1.0)
			var y := (e.x + e.y) * 0.5 + off * (e.x - e.y) * 0.5 * 0.92
			var angle := slope(x) + lerpf(1.22, -0.06, smoothstep(0.0, 0.50, t)) - off * 0.38 + rng.randfn(0.0, 0.13)
			var length := rng.randf_range(0.054, 0.086) * lerpf(1.0, 0.68, t)
			var is_long := t < 0.85 and rng.randf() < 0.13
			if is_long:
				length *= rng.randf_range(1.35, 1.65)
			_plant(Vector2(x, y), side, angle, length, rng.randf_range(0.00072, 0.00118), rng.randf_range(0.86, 1.0), rng, false)
			_long.append(int(is_long))
		for i in LOOSE:
			var x: float
			var y: float
			var angle: float
			if i < 7:                                   # İki kaşın arası
				x = rng.randf_range(0.015, 0.118)
				y = rng.randf_range(0.560, 0.640)
				angle = rng.randf_range(0.7, 1.7)
			elif i < 36:                                # Kaşın altı: uzaklaştıkça seyrelir
				x = lerpf(0.155, 0.545, (i - 7 + rng.randf()) / 29.0)
				y = edges(x).y - 0.006 - 0.060 * pow(rng.randf(), 1.5)
				angle = slope(x) + rng.randf_range(-0.10, 0.75)
			else:                                       # Üstü
				x = lerpf(0.16, 0.53, (i - 36 + rng.randf()) / 16.0)
				y = edges(x).x + 0.005 + 0.030 * pow(rng.randf(), 1.5)
				angle = slope(x) + rng.randf_range(-0.45, 0.35)
			_plant(Vector2(x, y), side, angle, rng.randf_range(0.034, 0.060), rng.randf_range(0.00046, 0.00076),
					rng.randf_range(0.55, 0.85), rng, true)
			_long.append(0)


func _plant(root: Vector2, side: float, angle: float, length: float, width: float, alpha: float, rng: RandomNumberGenerator, out: bool) -> void:
	roots.append(Vector2(root.x * side, root.y))
	stray.append(int(out))
	_rest.append(angle if side > 0.0 else PI - angle)
	_angle.append(_rest[-1])
	_curl.append(rng.randf_range(0.06, 0.15) * side)
	_length.append(length)
	_width.append(width)
	_shade.append(pow(rng.randf(), 1.6))
	_alpha.append(alpha)
	_own.append(rng.randf_range(-1.0, 1.0))
	_kept.append(1.0)
	_gone.append(0)


func _push(i: int) -> void:
	var shown := 0.0 if _gone[i] == 1 or i == held else _alpha[i]
	_mesh.set_instance_custom_data(i, Color(_angle[i], _length[i], _curl[i], _width[i]))
	_mesh.set_instance_color(i, Color(_shade[i], _kept[i], shown, 1.0 if i in _aimed else 0.0))


## Bir telin düz şeridi; biçimini gölgelendirici verir.
static func _ribbon() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for k in ROWS:
		for s: float in [-1.0, 1.0]:
			points.append(Vector3(s * 0.01, k * 0.01, 0.0))
			uvs.append(Vector2(s, float(k) / (ROWS - 1)))
		if k:
			var n := k * 2
			index.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _mark(at: Vector2) -> void:
	_spots.append(Vector4(at.x, at.y, 1.0, 0.0))
	if _spots.size() > SPOTS:
		_spots.pop_front()


func _send_spots(material: ShaderMaterial) -> void:
	var data := PackedVector4Array(_spots)
	material.set_shader_parameter("spot_count", _spots.size())
	data.resize(SPOTS)
	material.set_shader_parameter("spots", data)


func _draw_moving() -> void:
	_dirty = false
	if held >= 0:
		# Kök ciltte, uç cımbızda: tel gerilir, dibi hafifçe kalkar
		var c := curve(held)
		var root := roots[held] + (tip - roots[held]).limit_length(0.012)
		var bend := root + (c[2] - c[0])
		for n in 7:
			var s := n / 6.0
			c[n] = root.lerp(bend, s).lerp(bend.lerp(tip, s), s)
		_moving.add(c, _width[held] * 1.2, Color(HAIR, 0.95))
	for hair in _falling:
		var c := PackedVector2Array()
		for q: Vector2 in hair.shape:
			c.append(hair.at + q)
		_moving.add(c, hair.width * 1.2, Color(HAIR, clampf(hair.life * 1.5, 0.0, 0.95)))
	_moving.commit()
