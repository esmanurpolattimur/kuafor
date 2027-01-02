class_name BrowThread
extends Node3D
## İple kaş alma: bükülü ip ciltte yuvarlanır, üstünden geçtiği sıradaki tüyleri kökünden alır.

const HALF := 0.075               ## Bükümün yarı boyu (birim)
const CATCH := 0.0095             ## İpin tuttuğu uzaklık
const TURNS := 5.0
const RADIUS := 0.0042
const COTTON := Color("f6f1e8")

var turn := 0.0                   ## Bükümün açısı; kaşın eğimine uyar
var _spin := 0.0
var _open := 0.0
var _shade := Strands.new()
var _lines := Strands.new()


func _init() -> void:
	for node: Strands in [_shade, _lines]:
		add_child(node)
		node.material.render_priority = 6
	_lines.material.render_priority = 7
	_lines.position.z = 0.01
	_shade.position = Vector3(0.004, -0.012, 0.0)
	position.z = Treatment.TOOL_Z - 0.6
	visible = false


func ends(p: Vector2) -> PackedVector2Array:
	var way := Vector2.from_angle(turn) * HALF
	return [p - way, p + way]


## a'dan b'ye giderken ipin üstünden geçtiği tüyler.
func under(a: Vector2, b: Vector2, brows: Brows, wax: Wax) -> PackedInt32Array:
	var found := PackedInt32Array()
	var steps := maxi(1, ceili(a.distance_to(b) / CATCH))
	for i in brows.total():
		var root := brows.roots[i]
		if brows.is_gone(i) or root.distance_to(b) > HALF + a.distance_to(b) + 0.02 or not wax.allows(root):
			continue
		for k in range(1, steps + 1):
			var e := ends(a.lerp(b, float(k) / steps))
			if Geometry2D.get_closest_point_to_segment(root, e[0], e[1]).distance_to(root) < CATCH:
				found.append(i)
				break
	return found


func advance(delta: float, at: Vector2, way: float, working: bool) -> void:
	if not visible:
		return
	position.x = at.x
	position.y = at.y
	var side := 1.0 if at.x >= 0.0 else -1.0
	turn = lerp_angle(turn, Brows.slope(at.x) * side, 1.0 - exp(-12.0 * delta))
	_spin += way * 90.0 if working else 0.0
	_open = lerpf(_open, sin(_spin * 0.35) if working else 0.0, 1.0 - exp(-10.0 * delta))
	var ax := Vector2.from_angle(turn)
	var up := ax.orthogonal()
	for s: float in [-1.0, 1.0]:
		var c := PackedVector2Array()
		for n in 41:
			var t := n / 40.0
			c.append(ax * lerpf(-HALF, HALF, t) + up * s * RADIUS * sin(t * TURNS * TAU + _spin))
		_put(c, 0.0024)
		# İki uçta ip ayrılır, parmaklara doğru açılır
		for end: float in [-1.0, 1.0]:
			var wide := 0.20 + 0.07 * _open * end
			_put([ax * HALF * end, ax * (HALF + 0.05) * end + up * s * 0.012, ax * 1.5 * end + up * s * wide * 1.9], 0.0020)
	_shade.commit()
	_lines.commit()


func _put(c: PackedVector2Array, width: float) -> void:
	_lines.add(c, width, COTTON, PackedVector2Array(), 0.0)
	_shade.add(c, width * 1.5, Color(0.25, 0.13, 0.09, 0.28), PackedVector2Array(), 0.0)
