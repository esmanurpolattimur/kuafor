class_name Strands
extends MeshInstance3D
## İnce, ucu sivrilen eğrileri tek ağ olarak çizer.

const MARGIN := 0.0012            ## Yumuşak kenar için iki yana eklenen pay

var material := ShaderMaterial.new()

var _points := PackedVector3Array()
var _closed := PackedFloat32Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()


func _init() -> void:
	material.shader = preload("res://shaders/strand.gdshader")
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2, -2, -1), Vector3(4, 4, 2))
	mesh = ArrayMesh.new()


## width: kökteki yarıçap. closed: göz kapalıyken aynı eğri; boşsa eğri kapakla oynamaz.
func add(points: PackedVector2Array, width: float, color: Color, closed := PackedVector2Array(), taper := 0.88) -> void:
	var n := points.size()
	var first := _points.size()
	color = color.srgb_to_linear()
	var shut := closed if not closed.is_empty() else points
	for i in n:
		var w := width * (1.0 - taper * i / (n - 1))
		var side := _across(points, i) * (w + MARGIN)
		var side_shut := _across(shut, i) * (w + MARGIN)
		var edge := (w + MARGIN) / w
		for s: float in [-1.0, 1.0]:
			var a := points[i] + side * s
			var b := shut[i] + side_shut * s
			_points.append(Vector3(a.x, a.y, 0.0))
			_closed.append_array([b.x, b.y, 0.0, 0.0])
			_uvs.append(Vector2(edge * s, float(i) / (n - 1)))
			_colors.append(color)
		if i:
			var k := first + i * 2
			_index.append_array([k - 2, k - 1, k, k - 1, k + 1, k])


func commit() -> void:
	var target := mesh as ArrayMesh
	target.clear_surfaces()
	if not _points.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_CUSTOM0] = _closed
		arrays[Mesh.ARRAY_INDEX] = _index
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_points = PackedVector3Array()
	_closed = PackedFloat32Array()
	_uvs = PackedVector2Array()
	_colors = PackedColorArray()
	_index = PackedInt32Array()


static func _across(points: PackedVector2Array, i: int) -> Vector2:
	var way := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
	return way.orthogonal().normalized()
