class_name MaskLayer
extends RefCounted
## Yüze sürülen maskenin durumu: kalınlık ve kuruluk ızgarası.
## Kalınlığın 0,5 eş yükselti çizgisi maskenin kenarıdır; gölgelendirici aradaki değerleri yumuşatır.

const N := 192
const SIZE := 2.2
const TOP_LEFT := Vector2(-1.1, 1.22)
const CELL := SIZE / N
const SOFT := 0.05
const EDGE := 0.5
const DRY_ENOUGH := 0.85

## Yüzün maske sürülebilen yarı genişliği (yükseklik -> genişlik).
const FACE_Y: PackedFloat32Array = [-0.80, -0.72, -0.5, -0.3, 0.0, 0.35, 0.6, 0.78, 0.88, 0.93]
const FACE_W: PackedFloat32Array = [0.0, 0.26, 0.48, 0.58, 0.64, 0.64, 0.57, 0.46, 0.28, 0.0]

enum Kind { CHARCOAL, JELLY, CLAY }

var kind := Kind.CHARCOAL
var texture: ImageTexture
var tint_texture: ImageTexture    ## Jölenin hücre başına rengi; alfa ışıltı
var thick := PackedFloat32Array()
var dry := PackedFloat32Array()
var allow := PackedFloat32Array()
var version := 0

var _inner := PackedFloat32Array()
var _inner_version := -1
var _bytes := PackedByteArray()
var _dirty := true
var _tint := PackedByteArray()
var _tint_dirty := false


func _init() -> void:
	thick.resize(N * N)
	dry.resize(N * N)
	allow.resize(N * N)
	_bytes.resize(N * N * 2)
	for y in N:
		for x in N:
			allow[y * N + x] = _allowed(cell_to_plane(x, y))
	_tint.resize(N * N * 4)
	texture = ImageTexture.create_from_image(_image())
	tint_texture = ImageTexture.create_from_image(_tint_image())


static func cell_to_plane(x: int, y: int) -> Vector2:
	return TOP_LEFT + Vector2(x + 0.5, -(y + 0.5)) * CELL


static func plane_to_cell(p: Vector2) -> Vector2:
	return Vector2(p.x - TOP_LEFT.x, TOP_LEFT.y - p.y) / CELL - Vector2(0.5, 0.5)


## a'dan b'ye kesintisiz bir darbe sürer. Bir şey değiştiyse true döner.
func stroke(a: Vector2, b: Vector2, radius: float) -> bool:
	var box := _cells(Rect2(a, Vector2.ZERO).expand(b).grow(radius + SOFT))
	var ab := b - a
	var inv := 1.0 / maxf(ab.length_squared(), 1e-9)
	var changed := false
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var limit := allow[i]
			if limit <= 0.0:
				continue
			var px := TOP_LEFT.x + (x + 0.5) * CELL - a.x
			var py := TOP_LEFT.y - (y + 0.5) * CELL - a.y
			var t := clampf((px * ab.x + py * ab.y) * inv, 0.0, 1.0)
			var dx := px - ab.x * t
			var dy := py - ab.y * t
			var v := minf((radius + SOFT - sqrt(dx * dx + dy * dy)) / (2.0 * SOFT), limit)
			if v <= 0.0:
				continue
			if v > thick[i]:
				thick[i] = minf(v, 1.0)
				_bytes[i * 2] = int(thick[i] * 255.0)
				changed = true
			if v >= EDGE and dry[i] > 0.0:
				dry[i] = 0.0
				_bytes[i * 2 + 1] = 0
				changed = true
	if changed:
		version += 1
		_dirty = true
	return changed


## Jöle darbesi: kalınlığın yanında geçtiği yeri boyar.
func stroke_tinted(a: Vector2, b: Vector2, radius: float, tint: Color) -> bool:
	# Kenar yumuşatması dışarıdaki hücreleri de okur; boya maskeden biraz taşar
	var reach := radius + SOFT + CELL * 3.0
	var box := _cells(Rect2(a, Vector2.ZERO).expand(b).grow(reach))
	var ab := b - a
	var inv := 1.0 / maxf(ab.length_squared(), 1e-9)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var d := cell_to_plane(x, y) - a
			var gap := (d - ab * clampf(d.dot(ab) * inv, 0.0, 1.0)).length()
			if gap >= reach:
				continue
			var i := y * N + x
			var k := 1.0 if thick[i] < 0.05 else smoothstep(radius, radius * 0.6, gap)
			if k <= 0.0:
				continue
			for c in 4:
				_tint[i * 4 + c] = int(roundf(lerpf(_tint[i * 4 + c], tint[c] * 255.0, k)))
	_tint_dirty = true
	return stroke(a, b, radius)


## Hava üfler. Kenara yakın yerler önce kurur.
func blow(center: Vector2, radius: float, amount: float) -> void:
	_update_inner()
	var box := _cells(Rect2(center, Vector2.ZERO).grow(radius))
	var r2 := radius * radius
	for y in range(box.position.y, box.end.y):
		var py := TOP_LEFT.y - (y + 0.5) * CELL - center.y
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			if thick[i] < 0.2 or dry[i] >= 1.0:
				continue
			var px := TOP_LEFT.x + (x + 0.5) * CELL - center.x
			var d2 := (px * px + py * py) / r2
			if d2 < 1.0:
				dry[i] = minf(dry[i] + amount * (1.0 - d2 * 0.6) / (0.9 + 1.9 * _inner[i]), 1.0)
				_bytes[i * 2 + 1] = int(dry[i] * 255.0)
				_dirty = true


func covered_cells() -> int:
	var n := 0
	for v in thick:
		if v >= EDGE:
			n += 1
	return n


## Maskenin kurumuş kısmı (0..1). Maske yoksa 0.
func dry_fraction() -> float:
	var all := 0
	var ready := 0
	for i in thick.size():
		if thick[i] >= EDGE:
			all += 1
			if dry[i] >= DRY_ENOUGH:
				ready += 1
	return float(ready) / all if all else 0.0


## Bu noktaya ürün sürülebilir mi (göz, dudak, burun deliği, kaş ve yüz dışı hariç)?
func allows(p: Vector2) -> bool:
	return _allowed(p) >= 0.5


func thickness_at(p: Vector2) -> float:
	var c := plane_to_cell(p).round()
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return 0.0
	return thick[int(c.y) * N + int(c.x)]


## Bu noktaya maske kalınlığı kenar eşiğini aşacak kadar sürülebilir mi?
func reachable(p: Vector2) -> bool:
	var c := plane_to_cell(p).round()
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and allow[int(c.y) * N + int(c.x)] >= EDGE


## p'ye en yakın kenar noktası; reach içinde yoksa INF vektörü.
func nearest_edge(p: Vector2, reach: float) -> Vector2:
	var best := Vector2.INF
	var best_d := reach * reach
	var box := _cells(Rect2(p, Vector2.ZERO).grow(reach))
	for y in range(maxi(box.position.y, 1), mini(box.end.y, N - 1)):
		for x in range(maxi(box.position.x, 1), mini(box.end.x, N - 1)):
			var i := y * N + x
			if thick[i] < EDGE:
				continue
			if thick[i - 1] >= EDGE and thick[i + 1] >= EDGE and thick[i - N] >= EDGE and thick[i + N] >= EDGE:
				continue
			var q := cell_to_plane(x, y)
			var d := q.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = q
	return best


## Kat çizgisinin çekilen tarafında kalan maske oranı.
func lifted_fraction(line_point: Vector2, direction: Vector2) -> float:
	var all := 0
	var up := 0
	for y in range(0, N, 2):
		for x in range(0, N, 2):
			if thick[y * N + x] >= EDGE:
				all += 1
				if (cell_to_plane(x, y) - line_point).dot(direction) < 0.0:
					up += 1
	return float(up) / all if all else 0.0


func center() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for y in range(0, N, 2):
		for x in range(0, N, 2):
			if thick[y * N + x] >= EDGE:
				sum += cell_to_plane(x, y)
				n += 1
	return sum / n if n else Vector2.ZERO


## Maskeyi çevreleyen dikdörtgen, yüz düzleminde.
func bounds() -> Rect2:
	var low := Vector2.INF
	var high := -Vector2.INF
	for y in N:
		for x in N:
			if thick[y * N + x] >= EDGE:
				var p := cell_to_plane(x, y)
				low = low.min(p)
				high = high.max(p)
	return Rect2(low, high - low).grow(CELL) if low.x <= high.x else Rect2()


## Maskenin o anki hâlinin bağımsız kopyası.
func copy_texture() -> ImageTexture:
	return ImageTexture.create_from_image(_image())


func copy_tint() -> ImageTexture:
	return ImageTexture.create_from_image(_tint_image())


## Süngerin bir dokunuşu: kalınlığı azaltır. Kuru kil daha zor çıkar ve silindikçe yeniden ıslanır;
## kurumuş kömür ve jöle silinmez, soyulur. Bir şey değiştiyse true döner.
func wipe(p: Vector2, radius: float, amount: float) -> bool:
	var box := _cells(Rect2(p, Vector2.ZERO).grow(radius))
	var changed := false
	for y in range(box.position.y, box.end.y):
		var py := TOP_LEFT.y - (y + 0.5) * CELL - p.y
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			if thick[i] <= 0.0 or (kind != Kind.CLAY and dry[i] > 0.5):
				continue
			var px := TOP_LEFT.x + (x + 0.5) * CELL - p.x
			var cut := amount * smoothstep(1.0, 0.6, sqrt(px * px + py * py) / radius)
			if cut <= 0.0:
				continue
			# Eşiğin altındaki ince film çabuk gider
			thick[i] -= cut * (2.0 if thick[i] < EDGE else 1.0 - 0.45 * dry[i])
			if thick[i] < 0.03:
				thick[i] = 0.0
			dry[i] = maxf(dry[i] - cut * 1.6, 0.0)
			_bytes[i * 2] = int(thick[i] * 255.0)
			_bytes[i * 2 + 1] = int(dry[i] * 255.0)
			changed = true
	if changed:
		version += 1
		_dirty = true
	return changed


func dryness_at(p: Vector2) -> float:
	var c := plane_to_cell(p).round()
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return 0.0
	return dry[int(c.y) * N + int(c.x)]


func is_empty() -> bool:
	return covered_cells() == 0


func clear() -> void:
	thick.fill(0.0)
	dry.fill(0.0)
	_bytes.fill(0)
	version += 1
	_dirty = true


func snapshot() -> Dictionary:
	return {"thick": thick.duplicate(), "dry": dry.duplicate(), "tint": _tint.duplicate(), "kind": kind}


func restore(state: Dictionary) -> void:
	thick = state.thick.duplicate()
	dry = state.dry.duplicate()
	_tint = state.tint.duplicate()
	kind = state.kind
	_tint_dirty = true
	for i in N * N:
		_bytes[i * 2] = int(thick[i] * 255.0)
		_bytes[i * 2 + 1] = int(dry[i] * 255.0)
	version += 1
	_dirty = true


## Değişiklik varsa ekran kartına gönderir; karede en fazla bir kez çağrılır.
func upload() -> void:
	if _dirty:
		texture.update(_image())
		_dirty = false
	if _tint_dirty:
		tint_texture.update(_tint_image())
		_tint_dirty = false


func _image() -> Image:
	return Image.create_from_data(N, N, false, Image.FORMAT_RG8, _bytes)


func _tint_image() -> Image:
	return Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _tint)


func _cells(area: Rect2) -> Rect2i:
	var a := plane_to_cell(Vector2(area.position.x, area.end.y)).floor()
	var b := plane_to_cell(Vector2(area.end.x, area.position.y)).ceil() + Vector2.ONE
	return Rect2i(Vector2i(a), Vector2i(b - a)).intersection(Rect2i(0, 0, N, N))


## Her hücrenin kenara uzaklığı, en derin yer 1 olacak şekilde.
func _update_inner() -> void:
	if _inner_version == version:
		return
	_inner_version = version
	_inner.resize(N * N)
	for i in N * N:
		_inner[i] = 1e6 if thick[i] >= EDGE else 0.0
	for y in range(1, N - 1):
		for x in range(1, N - 1):
			var i := y * N + x
			if _inner[i] > 0.0:
				_inner[i] = minf(_inner[i], minf(minf(_inner[i - 1], _inner[i - N]) + 1.0,
						minf(_inner[i - N - 1], _inner[i - N + 1]) + 1.414))
	var deepest := 1.0
	for y in range(N - 2, 0, -1):
		for x in range(N - 2, 0, -1):
			var i := y * N + x
			if _inner[i] > 0.0:
				_inner[i] = minf(_inner[i], minf(minf(_inner[i + 1], _inner[i + N]) + 1.0,
						minf(_inner[i + N + 1], _inner[i + N - 1]) + 1.414))
				deepest = maxf(deepest, _inner[i])
	for i in N * N:
		_inner[i] /= deepest


## 1: serbest, 0: korunan. Kenarı 0,5'ten geçen yumuşak geçiş.
static func _allowed(p: Vector2) -> float:
	var side := absf(p.x)
	var d := _face_half_width(p.y) - side
	d = minf(d, _outside_ellipse(Vector2(side, p.y), Vector2(0.330, 0.372), Vector2(0.205, 0.105)))   # göz
	d = minf(d, _outside_ellipse(p, Vector2(0.0, -0.312), Vector2(0.300, 0.140)))                      # dudak
	d = minf(d, _outside_ellipse(Vector2(side, p.y), Vector2(0.076, -0.006), Vector2(0.050, 0.030)))   # burun deliği
	d = minf(d, _outside_ellipse(Vector2(side, p.y).rotated(-0.12), Vector2(0.405, 0.585), Vector2(0.235, 0.055)))  # kaş
	return clampf(0.5 + d / (2.0 * SOFT) * 1.6, 0.0, 1.0)


static func _outside_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	return (((p - c) / r).length() - 1.0) * minf(r.x, r.y)


static func _face_half_width(y: float) -> float:
	if y <= FACE_Y[0] or y >= FACE_Y[-1]:
		return -SOFT
	for i in FACE_Y.size() - 1:
		if y <= FACE_Y[i + 1]:
			return lerpf(FACE_W[i], FACE_W[i + 1], smoothstep(FACE_Y[i], FACE_Y[i + 1], y))
	return -SOFT
