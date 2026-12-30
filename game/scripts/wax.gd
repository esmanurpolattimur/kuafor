class_name Wax
extends Node3D
## Ağda: çubukla sürülen tabaka, üstüne bastırılan bez bant ve bandın hızla çekilmesi.
## Kaşın korunan biçimine ağda bulaşmaz.

const COAT_Z := 5.5
const STRIP_Z := 5.65
const REGION := Rect2(-0.64, 0.47, 1.28, 0.32)      ## Ağda sürülebilen alan (yüz düzlemi)
const GRID := Vector2i(448, 112)
const TEXEL := REGION.size.x / GRID.x
const RADIUS := 0.034
const COATED := 0.30              ## Bu kalınlıkta ağda tüyü tutar
const LENGTH := 0.40
const WIDTH := 0.13
const RUB := 1.5                  ## Bandı tam yapıştırmak için 1 birim sürtmenin payı
const FAST := 0.45                ## Bundan yavaş çekince (birim/sn) bazı tüyler kalır
const DETACH := 0.90
const FLUSH_TIME := 11.0          ## Pembeliğin sönmesi (sn)
const FLUSHES := 4
const MARGIN := 0.05
const EDGE := 0.045               ## Bant, kenarından taşan ağdayı da bu kadar toplar
const CRUMBS := 60                ## Bundan az nokta kaldıysa artık sayılır, silinir

var brows: Brows
var laid := false                 ## Bant yüzde
var pressed := 0.0                ## Yapışma, 0..1
var lift := 0.0                   ## Kalkan uzunluk
var detached := false             ## Kopan bant elde
var ghost := false                ## Bant aleti seçili, henüz konmadı
var missed := 0                   ## Son çekişte yavaşlıktan kalan tüy

var _coat := PackedByteArray()
var _allowed := PackedByteArray()      ## Sürülebilir kalınlık payı
var _texture: ImageTexture
var _dirty := false
var _center := Vector2.ZERO
var _angle := 0.0                 ## Bandın ekseni, tutulan uçtan öbür uca
var _start := Vector2.INF         ## Çekişin başladığı yer
var _start_lift := 0.0
var _pointer := Vector2.ZERO
var _time := 0.0                  ## Bu çekişte geçen süre
var _done := 0.0                  ## Tüyleri işlenen uzunluk
var _caught: Array[int] = []
var _fall := 0.0
var _falling := false
var _speed := Vector2.ZERO
var _flush: Array[Dictionary] = []
var _coat_mesh := MeshInstance3D.new()
var _strip := MeshInstance3D.new()
var _hairs := Strands.new()
var _coat_material := ShaderMaterial.new()
var _strip_material := ShaderMaterial.new()


func _ready() -> void:
	_coat.resize(GRID.x * GRID.y)
	_allowed.resize(GRID.x * GRID.y)
	for x in GRID.x:
		var px := absf(REGION.position.x + (x + 0.5) * TEXEL)
		var e := Brows.edges(px)
		for y in GRID.y:
			var py := REGION.end.y - (y + 0.5) * TEXEL
			# Kaşın korunan biçimine uzaklık; ağda kenarda kademeli incelir
			var out := maxf(maxf(py - e.x, e.y - py), maxf(Brows.SHAPE[0][0] - 0.006 - px, px - Brows.SHAPE[-1][0] - 0.010))
			_allowed[y * GRID.x + x] = int(255.0 * smoothstep(0.0, 0.008, out))
	_texture = ImageTexture.create_from_image(_image())
	var plane := QuadMesh.new()
	plane.size = REGION.size
	plane.center_offset = Vector3(REGION.get_center().x, REGION.get_center().y, 0.0)
	_coat_mesh.mesh = plane
	_coat_material.shader = preload("res://shaders/wax.gdshader")
	_coat_mesh.material_override = _coat_material
	_coat_mesh.position.z = COAT_Z
	var cloth := QuadMesh.new()
	cloth.size = Vector2(2.0 * LENGTH + 2.0 * MARGIN, WIDTH + 2.0 * MARGIN)
	cloth.center_offset = Vector3(LENGTH, 0.0, 0.0)
	_strip.mesh = cloth
	_strip_material.shader = preload("res://shaders/strip.gdshader")
	_strip_material.set_shader_parameter("size", Vector2(LENGTH, WIDTH))
	_strip.material_override = _strip_material
	for node: GeometryInstance3D in [_coat_mesh, _strip]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	for material: ShaderMaterial in [_coat_material, _strip_material]:
		material.set_shader_parameter("coat", _texture)
		material.set_shader_parameter("region", Vector4(REGION.position.x, REGION.end.y, REGION.size.x, REGION.size.y))
	# Saydam yüzeylerin sırası: kaş tüyleri, ağda, bant, bandın arkasındaki tüyler
	_coat_material.render_priority = 1
	_strip_material.render_priority = 2
	_hairs.material.render_priority = 3
	_hairs.position.z = 0.02
	_strip.add_child(_hairs)
	_coat_mesh.visible = false
	_strip.visible = false


# ------------------------------------------------------------ ağda tabakası

func allows(p: Vector2) -> bool:
	var i := _index(p)
	return i >= 0 and _allowed[i] > 0


func coat_at(p: Vector2) -> float:
	var i := _index(p)
	return _coat[i] / 255.0 if i >= 0 else 0.0


func is_clean() -> bool:
	return not laid and _coat.count(0) == _coat.size()


## Çubuğun bir darbesi; cilde ağda bulaştıysa true.
func stroke(a: Vector2, b: Vector2) -> bool:
	var low := _cell(Vector2(minf(a.x, b.x) - RADIUS, maxf(a.y, b.y) + RADIUS))
	var high := _cell(Vector2(maxf(a.x, b.x) + RADIUS, minf(a.y, b.y) - RADIUS))
	var way := b - a
	var long := maxf(way.length_squared(), 0.000001)
	var changed := false
	for y in range(maxi(low.y, 0), mini(high.y + 1, GRID.y)):
		for x in range(maxi(low.x, 0), mini(high.x + 1, GRID.x)):
			var i := y * GRID.x + x
			if _allowed[i] == 0:
				continue
			var p := Vector2(REGION.position.x + (x + 0.5) * TEXEL, REGION.end.y - (y + 0.5) * TEXEL)
			var d := p.distance_to(a + way * clampf((p - a).dot(way) / long, 0.0, 1.0)) / RADIUS
			if d < 1.0:
				var h := int(255.0 * 0.85 * sqrt(1.0 - d * d) * _allowed[i] / 255.0)
				if h > _coat[i]:
					_coat[i] = h
					changed = true
	_dirty = _dirty or changed
	return changed


# ------------------------------------------------------------ bant

## Bandın o yerdeki doğrultusu: kaşın eğimini izler.
static func angle_at(p: Vector2) -> float:
	if absf(p.x) < 0.14:
		return 0.0
	var a := Brows.edges(absf(p.x) - 0.13)
	var b := Brows.edges(absf(p.x) + 0.13)
	return atan2((b.x + b.y - a.x - a.y) * 0.5, 0.26) * signf(p.x)


## Bandı koyar; altında ağda yoksa false.
func lay(p: Vector2) -> bool:
	var angle := angle_at(p)
	var axis := Vector2.from_angle(angle)
	var found := false
	for u in range(-40, 41):
		for v in range(-13, 14):
			found = found or coat_at(p + axis * u * 0.005 + axis.orthogonal() * v * 0.005) >= COATED
	if not found:
		return false
	laid = true
	_center = p
	_angle = angle
	pressed = 0.0
	lift = 0.0
	_done = 0.0
	_caught.clear()
	_falling = false
	return true


func on_strip(p: Vector2) -> bool:
	var q := (p - _center).rotated(-_angle)
	return laid and absf(q.x) < LENGTH * 0.5 + 0.03 and absf(q.y) < WIDTH * 0.5 + 0.03


## Kalkan uç da tutulabilir.
func on_flap(p: Vector2) -> bool:
	return laid and lift > 0.0 and p.distance_to(_tip()) < 0.13


## Bandı bastırır; tam yapıştığı anda true.
func rub(a: Vector2, b: Vector2) -> bool:
	if pressed >= 1.0 or not on_strip(b):
		return false
	pressed = minf(pressed + a.distance_to(b) * RUB, 1.0)
	return pressed >= 1.0


func grab(p: Vector2) -> void:
	_start = p
	_pointer = p
	_start_lift = lift
	_time = 0.0
	missed = 0


func pull(p: Vector2) -> void:
	_pointer = p
	if detached or _start == Vector2.INF:
		return
	var way := p - _start
	if lift <= 0.0 and absf(way.dot(Vector2.from_angle(_angle))) > 0.02 and way.dot(Vector2.from_angle(_angle)) < 0.0:
		_angle = wrapf(_angle + PI, -PI, PI)      # Hangi yöne çekiliyorsa karşı uçtan kalkar
	lift = clampf(maxf(lift, _start_lift + way.dot(Vector2.from_angle(_angle)) * 0.5), 0.0, LENGTH)


## Bandı bırakır. Koptuysa düşer; kopmadıysa kalktığı yerde bekler.
func let_go() -> void:
	_start = Vector2.INF
	if detached:
		detached = false
		_falling = true
		_fall = 1.0
		_speed = Vector2.ZERO


## Aşama biterken: kalan ağda ve bant temizlenir.
func clear() -> void:
	_coat.fill(0)
	_dirty = true
	laid = false
	detached = false
	_falling = false
	lift = 0.0
	pressed = 0.0
	_caught.clear()
	_start = Vector2.INF


## Çekilen banttan bu karede çıkan tüy sayısını döndürür; bant koptuysa detached açılır.
func advance(delta: float, face: ShaderMaterial, pointer: Vector2, breath: float) -> int:
	position.y = breath
	var taken := 0
	if laid and _start != Vector2.INF and lift > _start_lift:
		_time += delta
		taken = _lift_hairs()
		if lift >= LENGTH * DETACH:
			lift = LENGTH
			taken += _lift_hairs()
			_detach()
	if _falling:
		_speed.y -= 5.5 * delta
		_fall -= delta * 1.7
		_strip.position += Vector3(_speed.x, _speed.y, 0.0) * delta
		_strip.rotation.z += delta * 0.8
		_falling = _fall > 0.0
	elif detached:
		var t := 1.0 - exp(-9.0 * delta)
		_strip.rotation.z = lerp_angle(_strip.rotation.z, PI / 2.0 + 0.12, t)
		_hold(_pointer)
	elif laid:
		_strip.position = Vector3(_origin().x, _origin().y, STRIP_Z)
		_strip.rotation.z = _angle
	elif ghost:
		_strip.rotation.z = lerp_angle(_strip.rotation.z, angle_at(pointer), 1.0 - exp(-14.0 * delta))
		var o := pointer - Vector2.from_angle(_strip.rotation.z) * LENGTH * 0.5
		_strip.position = Vector3(o.x, o.y, STRIP_Z)
	_strip.visible = laid or detached or _falling or ghost
	_send()
	_advance_flush(delta, face)
	if _dirty:
		_dirty = false
		_texture.update(_image())
		_coat_mesh.visible = _coat.count(0) < _coat.size()
	return taken


func snapshot() -> Dictionary:
	return {"coat": _coat.duplicate(), "laid": laid, "pressed": pressed, "lift": lift, "center": _center, "angle": _angle,
			"done": _done, "caught": _caught.duplicate()}


func restore(state: Dictionary) -> void:
	_coat = state.coat.duplicate()
	laid = state.laid
	pressed = state.pressed
	lift = state.lift
	_center = state.center
	_angle = state.angle
	_done = state.done
	_caught.assign(state.caught)
	detached = false
	_falling = false
	_start = Vector2.INF
	_dirty = true


# ------------------------------------------------------------ iç işler

func _origin() -> Vector2:
	return _center - Vector2.from_angle(_angle) * LENGTH * 0.5


func _tip() -> Vector2:
	return _origin() + Vector2.from_angle(_angle) * 2.0 * lift


## Kat çizgisinin geçtiği tüyler bandın arkasında kalır.
func _lift_hairs() -> int:
	var axis := Vector2.from_angle(_angle)
	var slow := (lift - _start_lift) * 2.0 / maxf(_time, 0.0001) < FAST
	var taken := 0
	for i in brows.total():
		var q := (brows.roots[i] - _origin()).rotated(-_angle)
		if q.x <= _done or q.x > lift or absf(q.y) > WIDTH * 0.5 or brows.is_gone(i) or coat_at(brows.roots[i]) < COATED:
			continue
		if slow and i % 3 == 0:
			missed += 1
			continue
		brows.wax_off(i)
		_caught.append(i)
		taken += 1
	_done = maxf(_done, lift)
	return taken


func _detach() -> void:
	laid = false
	detached = true
	# Bandın altındaki ağda bantla gider; bandın dokusu elde kalan parça için saklanır
	_strip_material.set_shader_parameter("coat", ImageTexture.create_from_image(_image()))
	var left := 0
	for y in GRID.y:
		for x in GRID.x:
			var i := y * GRID.x + x
			if _coat[i] == 0:
				continue
			var q := (Vector2(REGION.position.x + (x + 0.5) * TEXEL, REGION.end.y - (y + 0.5) * TEXEL) - _center).rotated(-_angle)
			if absf(q.x) < LENGTH * 0.5 + EDGE and absf(q.y) < WIDTH * 0.5 + EDGE * 0.5:
				_coat[i] = 0
			elif _coat[i] >= COATED * 255.0:
				left += 1
	if left < CRUMBS:
		_coat.fill(0)
	_dirty = true
	_flush.append({"at": _center, "angle": _angle, "life": 1.0})
	if _flush.size() > FLUSHES:
		_flush.pop_front()


## Kopan bandın ucunu işaretçide tutar.
func _hold(p: Vector2) -> void:
	var o := p - Vector2.from_angle(_strip.rotation.z) * 2.0 * LENGTH
	_strip.position = Vector3(o.x, o.y, STRIP_Z)


func _send() -> void:
	var axis := Vector2.from_angle(_angle)
	var o := _origin()
	var folded := LENGTH if detached or _falling else lift
	var stuck := laid or detached or _falling
	if laid:
		_strip_material.set_shader_parameter("coat", _texture)
	_strip_material.set_shader_parameter("from", Vector4(o.x, o.y, axis.x, axis.y))
	_strip_material.set_shader_parameter("lift", folded if stuck else 0.0)
	_strip_material.set_shader_parameter("pressed", pressed if stuck else 0.0)
	_strip_material.set_shader_parameter("laid", 1.0 if stuck else 0.0)
	_strip_material.set_shader_parameter("fade", clampf(_fall * 2.0, 0.0, 1.0) if _falling else (1.0 if stuck else 0.88))
	_coat_material.set_shader_parameter("strip", Vector4(o.x, o.y, axis.x, axis.y))
	_coat_material.set_shader_parameter("strip_size", Vector3(LENGTH, WIDTH, lift if laid else 0.0))
	_hairs.visible = stuck and not _caught.is_empty()
	_hairs.material.set_shader_parameter("fade", clampf(_fall * 2.0, 0.0, 1.0) if _falling else 1.0)
	if _hairs.visible:
		for i in _caught:
			var root := (brows.roots[i] - o).rotated(-_angle)
			var curve := brows.curve(i)
			var points := PackedVector2Array()
			for q in curve:
				var local := root + (q - curve[0]).rotated(-_angle)
				points.append(Vector2(2.0 * folded - local.x, local.y))     # Arka yüz: katın karşısına yansır
			_hairs.add(points, 0.00115, Color(Brows.HAIR, 0.95))
		_hairs.commit()


func _advance_flush(delta: float, face: ShaderMaterial) -> void:
	if _flush.is_empty():
		return
	var data := PackedVector4Array()
	for i in range(_flush.size() - 1, -1, -1):
		_flush[i].life -= delta / FLUSH_TIME
		if _flush[i].life <= 0.0:
			_flush.remove_at(i)
		else:
			data.append(Vector4(_flush[i].at.x, _flush[i].at.y, _flush[i].angle, _flush[i].life))
	face.set_shader_parameter("flush_count", data.size())
	data.resize(FLUSHES)
	face.set_shader_parameter("flushes", data)


func _image() -> Image:
	return Image.create_from_data(GRID.x, GRID.y, false, Image.FORMAT_R8, _coat)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - REGION.position.x) / TEXEL), floori((REGION.end.y - p.y) / TEXEL))


func _index(p: Vector2) -> int:
	var c := _cell(p)
	return c.y * GRID.x + c.x if c.x >= 0 and c.y >= 0 and c.x < GRID.x and c.y < GRID.y else -1
