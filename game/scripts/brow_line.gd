class_name BrowLine
extends Node3D
## Beyaz kalem: kaşın biçimini oyuncu çizer. Çizgi kapanırsa içi ağdadan korunur.

const Z := 5.38
const AREA := Wax.REGION
const GRID := Vector2i(Wax.GRID.x / 2, Wax.GRID.y / 2)
const CELL := AREA.size.x / GRID.x
const GAP := 0.0075               ## Uçlar bu kadar yaklaşınca çizgi kapanmış sayılır
const WIDTH := 0.0023
const WHITE := Color(1.0, 0.975, 0.94, 0.93)

var closed := 0                   ## Çizgiyle çevrilen hücre sayısı

var _strokes: Array[PackedVector2Array] = []
var _live := PackedVector2Array()
var _done := Strands.new()
var _now := Strands.new()
var _dirty := false


func _ready() -> void:
	position.z = Z
	for node: Strands in [_done, _now]:
		node.material.render_priority = 4
		node.material.set_shader_parameter("chalk", 1.0)
		add_child(node)


static func allows(p: Vector2) -> bool:
	return AREA.grow(-0.01).has_point(p)


func is_empty() -> bool:
	return _strokes.is_empty() and _live.is_empty()


func start(p: Vector2) -> void:
	_live = PackedVector2Array([p, p + Vector2(0.0008, 0.0)])
	_dirty = true


## Kalem ucu izler; el titremesi yumuşatılır.
func draw_to(p: Vector2) -> void:
	if _live.is_empty() or not allows(p):
		return
	var from := _live[-1]
	var steps := ceili(from.distance_to(p) / 0.02)
	for k in steps:
		var q := from.lerp(p, 0.65 * (k + 1) / steps)
		if q.distance_to(_live[-1]) > 0.0025:
			_live.append(q)
			_dirty = true


## Darbeyi bitirir; yeni bir alan çevrildiyse true.
func finish(p: Vector2) -> bool:
	if _live.is_empty():
		return false
	if allows(p) and p.distance_to(_live[-1]) > 0.001:
		_live.append(p)
	_strokes.append(_live)
	_live = PackedVector2Array()
	_rebuild()
	return true


func clear() -> void:
	_strokes.clear()
	_live = PackedVector2Array()
	_rebuild()


func advance(breath: float) -> void:
	position.y = breath
	if _dirty:
		_dirty = false
		if not _live.is_empty():
			_now.add(_live, WIDTH, WHITE, PackedVector2Array(), 0.0)
		_now.commit()


func snapshot() -> Array:
	return _strokes.duplicate()


func restore(state: Array) -> void:
	_live = PackedVector2Array()
	_strokes.assign(state)
	_rebuild()


func _rebuild() -> void:
	for stroke in _strokes:
		_done.add(stroke, WIDTH, WHITE, PackedVector2Array(), 0.0)
	_done.commit()
	_dirty = true


## Çizgiyle çevrilen yer: 255 serbest, 0 korunan. Ağda ızgarası boyutunda, kenarı yumuşak.
func free_area() -> PackedByteArray:
	var count := GRID.x * GRID.y
	var state := PackedByteArray()              # 0 bilinmiyor, 1 çizgi, 2 dışarısı
	state.resize(count)
	var r := GAP / CELL
	for stroke in _strokes:
		for i in stroke.size():
			var a := stroke[maxi(i - 1, 0)]
			var steps := maxi(1, ceili(a.distance_to(stroke[i]) / CELL))
			for k in steps:
				_stamp(state, a.lerp(stroke[i], float(k + 1) / steps), r, 1)
	# Dışarıdan içeri taşır; çizgiyi aşamayan yer kapalıdır
	var todo := PackedInt32Array()
	for x in GRID.x:
		todo.append_array([x, count - GRID.x + x])
	for y in GRID.y:
		todo.append_array([y * GRID.x, y * GRID.x + GRID.x - 1])
	while not todo.is_empty():
		var i := todo[-1]
		todo.resize(todo.size() - 1)
		if state[i] != 0:
			continue
		state[i] = 2
		var x := i % GRID.x
		if x > 0 and state[i - 1] == 0:
			todo.append(i - 1)
		if x < GRID.x - 1 and state[i + 1] == 0:
			todo.append(i + 1)
		if i >= GRID.x and state[i - GRID.x] == 0:
			todo.append(i - GRID.x)
		if i < count - GRID.x and state[i + GRID.x] == 0:
			todo.append(i + GRID.x)
	closed = state.count(0)
	var open_ := PackedByteArray()
	open_.resize(count)
	open_.fill(255)
	if closed > 0:
		for i in count:
			if state[i] != 0:
				continue
			open_[i] = 0
			# İç alanı çizginin ortasına kadar büyüt
			if state[i - 1] == 1 or state[i + 1] == 1 or state[i - GRID.x] == 1 or state[i + GRID.x] == 1:
				_stamp(open_, Vector2(AREA.position.x + (i % GRID.x + 0.5) * CELL, AREA.end.y - (i / GRID.x + 0.5) * CELL), r, 0)
	var image := Image.create_from_data(GRID.x, GRID.y, false, Image.FORMAT_L8, open_)
	image.resize(Wax.GRID.x, Wax.GRID.y, Image.INTERPOLATE_BILINEAR)
	return image.get_data()


static func _stamp(grid: PackedByteArray, p: Vector2, r: float, value: int) -> void:
	var c := Vector2((p.x - AREA.position.x) / CELL - 0.5, (AREA.end.y - p.y) / CELL - 0.5)
	for y in range(maxi(ceili(c.y - r), 0), mini(floori(c.y + r), GRID.y - 1) + 1):
		for x in range(maxi(ceili(c.x - r), 0), mini(floori(c.x + r), GRID.x - 1) + 1):
			if Vector2(x, y).distance_squared_to(c) <= r * r:
				grid[y * GRID.x + x] = value
