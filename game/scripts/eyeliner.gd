class_name Eyeliner
extends MeshInstance3D
## Simli eyeliner: kirpik dibi boyunca kalınlığı elle verilen çizgi. Dış köşeden kuyruk uzatılabilir.
## Çizgi göz kapağıyla birlikte açılıp kapanır.

const STEPS := 56                 ## Bir gözdeki örnek
const INNER := -15.0              ## İç köşe, gözün ortasından mm
const CORNER := 15.0              ## Dış köşe; buradan sonrası kuyruk
const TAIL := 25.0
const LEAST := 0.0075             ## Kalemin ucu (birim)
const MOST := 0.042
const REACH := 0.060

var height := PackedFloat32Array()    ## Çizginin kalınlığı, 0 yok
var tint := PackedByteArray()         ## Örnekteki renk sırası

var _material := ShaderMaterial.new()
var _stale := false
var _saved := {}


func _init() -> void:
	height.resize(STEPS * 2)
	tint.resize(STEPS * 2)
	_material.shader = preload("res://shaders/glitter.gdshader")
	_material.render_priority = 2           # Cildin üstünde, kirpiklerin altında
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2, -2, -1), Vector3(4, 4, 2))
	mesh = ArrayMesh.new()


## Örneğin kirpik dibindeki yeri; kuyruk şakağa doğru kalkar.
static func base(i: int, lids: float) -> Vector2:
	var side := -1.0 if i < STEPS else 1.0
	var out := lerpf(INNER, TAIL, float(i % STEPS) / (STEPS - 1))
	var p := Lashes.lid_at(minf(out, CORNER), side, lids)
	if out > CORNER:
		var t := (out - CORNER) / 100.0
		p += Vector2(t * side, t * lerpf(0.62, 0.34, lids) + t * t * 2.5)
	return p


## Çizer; bir şey değiştiyse true.
func draw_along(a: Vector2, b: Vector2, color: int) -> bool:
	var changed := false
	var steps := maxi(1, ceili(a.distance_to(b) / 0.005))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		var first := 0 if p.x < 0.0 else STEPS
		for i in range(first, first + STEPS):
			var at := base(i, 1.0)
			var away := absf(p.x - at.x)
			if away > 0.011:
				continue
			var up := p.y - at.y
			if up < -0.020 or up > REACH:
				continue
			var want := clampf(up + LEAST * 0.5, LEAST, MOST) * (1.0 - 0.25 * away / 0.011)
			if want > height[i] + 0.0004:
				height[i] = want
				tint[i] = color
				changed = true
			elif height[i] > 0.0 and tint[i] != color:
				tint[i] = color
				changed = true
	return _touch(changed)


func erase(p: Vector2, radius: float) -> bool:
	var changed := false
	for i in height.size():
		if height[i] > 0.0 and base(i, 1.0).distance_to(p - Vector2(0, height[i] * 0.5)) < radius:
			height[i] = 0.0
			changed = true
	return _touch(changed)


func _touch(changed: bool) -> bool:
	if changed:
		_stale = true
		_saved = {}
	return changed


static func near(p: Vector2) -> bool:
	for i in STEPS * 2:
		var at := base(i, 1.0)
		if absf(p.x - at.x) < 0.02 and p.y > at.y - 0.035 and p.y < at.y + REACH:
			return true
	return false


## İki gözde çizilen oran (kuyruk sayılmaz).
func share() -> float:
	var n := 0
	var all := 0
	for i in height.size():
		if lerpf(INNER, TAIL, float(i % STEPS) / (STEPS - 1)) <= CORNER:
			all += 1
			n += int(height[i] > 0.0)
	return float(n) / all


func snapshot() -> Dictionary:
	if _saved.is_empty():
		_saved = {"height": height.duplicate(), "tint": tint.duplicate()}
	return _saved


func restore(state: Dictionary) -> void:
	if is_same(state, _saved):
		return
	height = state.height.duplicate()
	tint = state.tint.duplicate()
	_stale = true
	_saved = state


func advance(lids: float, breath: float, at: Vector2) -> void:
	position.y = breath
	_material.set_shader_parameter("lids", lids)
	_material.set_shader_parameter("sway", at * 2.2)
	if _stale:
		_stale = false
		_rebuild()


func _rebuild() -> void:
	var target := mesh as ArrayMesh
	target.clear_surfaces()
	var points := PackedVector3Array()
	var closed := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for eye in 2:
		for n in STEPS:
			var i := eye * STEPS + n
			# Elin titremesi komşularla yumuşar; boşluklar boş kalır
			var h := height[i]
			if h > 0.0:
				var sum := h * 2.0
				var w := 2.0
				for step: int in [-2, -1, 1, 2]:
					if n + step >= 0 and n + step < STEPS and height[i + step] > 0.0:
						sum += height[i + step]
						w += 1.0
				h = sum / w
			var out := float(n) / (STEPS - 1)
			h *= smoothstep(0.0, 0.10, out) * 0.7 + 0.3
			h *= 1.0 - 0.9 * smoothstep(0.80, 1.0, out)
			var color: Color = (Makeup.LINERS[tint[i]][1] as Color).srgb_to_linear()
			color.a = Makeup.LINERS[tint[i]][2]
			for s: float in [0.0, 1.0]:
				var up := Vector2(0, -0.004 + (h + 0.004) * s) if h > 0.0 else Vector2.ZERO
				var a := base(i, 0.0) + up * Vector2(1, 0.9)
				var b := base(i, 1.0) + up
				points.append(Vector3(a.x, a.y, 0.0))
				closed.append_array([b.x, b.y, h, 0.0])
				uvs.append(Vector2(s, n))
				colors.append(color)
			if n and height[i] > 0.0 and height[i - 1] > 0.0:
				var k := i * 2
				index.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	if index.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = closed
	arrays[Mesh.ARRAY_INDEX] = index
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
