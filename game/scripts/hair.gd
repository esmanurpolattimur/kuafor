class_name Hair
extends Node3D
## Canlı saç: tarama, düzleştirme, dalga, bukle, topuz, boy ve boya. Yüz bakımında saç tokalı durur;
## saç sekmesinde tokalar açılır. Yollar blender/sac_yollari.py ile kurulur, telleri hair.gdshader çizer.

const LOCKS := 560
const K := 40                     ## Kılavuz yoldaki nokta
const SEGMENTS := 8               ## Bir tutamın ayrı ayrı şekillenen parçası
const REACH := 0.20               ## Aletlerin etkilediği yarıçap
const COMB_REACH := 0.26
const DYE_REACH := 0.22
const DYE_RATE := 7.0             ## Bir birimlik yolda
const GROW_TIME := 0.9            ## Bir boydan öbürüne (sn)
const GATHER_REACH := 0.34
const STRIDE := 0.045             ## Uzun yol bu boyda parçalara bölünür: sonuç kare hızına bağlı olmasın
const SHAPE_RATE := 3.2           ## Tam ısıda bir parçanın saniyelik değişimi
const GATHER_TIME := 0.55
const HELD := 0.90                ## Bu kadarı toplanınca lastik takılır
const OPEN_TIME := 0.85

const MODELS := {Treatment.Tool.HAIRBRUSH: "Firca", Treatment.Tool.STRAIGHTEN: "Duz", Treatment.Tool.WAVE: "Dalga",
	Treatment.Tool.CURL: "Bukle", Treatment.Tool.BUN: "Toka",
	Treatment.Tool.DYE: "Boya", Treatment.Tool.LENGTH: "Makas"}
const LENGTHS: PackedStringArray = ["kısa", "orta", "uzun"]
## ad, renk; ilki doğal rengidir
const DYES := [["kestane", Color("4c2f20")], ["siyah", Color("1c1919")], ["koyu kahve", Color("35231a")], ["karamel", Color("8a5a34")],
	["bal köpüğü", Color("b98a55")], ["sarı", Color("dcbb80")], ["platin", Color("e9ddc9")], ["bakır", Color("ad5527")],
	["kızıl", Color("8c2a1a")], ["bordo", Color("561420")], ["pembe", Color("dd7fa2")], ["lila", Color("a68ad0")],
	["mavi", Color("2c5fae")], ["yeşil", Color("2f7a57")]]

enum Look { STRAIGHT, WAVE, CURL }

var wave := PackedFloat32Array()      ## Parça başına, 0..1
var curl := PackedFloat32Array()
var frizz := PackedFloat32Array()
var gathered := PackedFloat32Array()  ## Tutam başına topuz, 0..1
var color := PackedFloat32Array()     ## Parça başına üç sayı: doğrusal rengin karekökü
var length := 1                       ## Seçili boy
var turn: HeadTurn
var is_open := false
var tied := false                     ## Topuzun lastiği takılı
var styled := false                   ## Saçta bir iş yapıldı; sonuç karesinde açık görünür

var _goal := PackedFloat32Array()
var _way := PackedVector3Array()      ## Açık yolların bütün noktaları
var _cuts: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _down3 := PackedVector3Array()    ## Parçaların yeri: seçili boyda, baş önden bakarken
var _up3 := PackedVector3Array()
var _down := PackedVector2Array()     ## Aynısı, başın o anki dönüşüyle ekranda
var _up := PackedVector2Array()
var _behind := PackedByteArray()      ## Yüzün ya da başın arkasında kalıyor
var _seen_yaw := INF
var _length := 1.0
var _dyes: ImageTexture
var _dye_stale := true
var _average := Vector4.ZERO
var _roots := Vector4.ZERO            ## Dipteki üç parçanın ortalaması
var _paths: ImageTexture
var _style: ImageTexture
var _material := ShaderMaterial.new()
var _strands := MultiMeshInstance3D.new()
var _face: ShaderMaterial
var _band: Node3D
var _stale := true
var _saved := {}
var _loose := 0.0                     ## Tokadan çıkış, 0..1
var _cover := 0.0                     ## Portrenin saçsız kareye geçişi
var _band_size := 0.0
var _wind := 0.0
var _blowing := false
var _at := Vector2.ZERO
var _time := 0.0
var _tint: BaseMaterial3D             ## Boya fırçasının ucu
var _lean := 1.0                      ## Aletin sapı başın dışına bakar: 1 sağa, -1 sola
var _turn := 0.0


func _ready() -> void:
	_read_paths()
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for list: PackedFloat32Array in [wave, curl, frizz]:
		list.resize(LOCKS * SEGMENTS)
	color.resize(LOCKS * SEGMENTS * 3)
	_fill_color(DYES[0][1])
	gathered.resize(LOCKS)
	_goal.resize(LOCKS)
	for i in LOCKS:
		var own := rng.randf()
		for s in SEGMENTS:
			wave[i * SEGMENTS + s] = clampf(0.26 + 0.20 * own + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
			frizz[i * SEGMENTS + s] = clampf(0.58 + 0.20 * own, 0.0, 1.0)
	_style = ImageTexture.create_from_image(_style_image())
	_dyes = ImageTexture.create_from_image(_dye_image())
	_grow(rng)
	_band = $Lastik
	for node: Node3D in get_children().filter(func(c: Node) -> bool: return c != _strands):
		node.visible = false
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var material: BaseMaterial3D = mesh.get_active_material(0)
			material.roughness = maxf(material.roughness, Treatment.MIN_ROUGHNESS)
			if mesh.name.begins_with("Renk"):
				_tint = material.duplicate()
				mesh.material_override = _tint


func attach(face: ShaderMaterial) -> void:
	_face = face
	face.set_shader_parameter("hair_open", 0.0)


func _read_paths() -> void:
	# Doku olarak içe aktarılmaz: tarayıcı ekran kartından geri okurken eksi değerleri kırpıyor
	var image := Image.create_from_data(K, LOCKS * 2, false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes("res://assets/models/sac_yol.bin"))
	_paths = ImageTexture.create_from_image(image)
	for i in LOCKS:
		for x in K:
			var a := image.get_pixel(x, i)
			_way.append(Vector3(a.r, a.g, a.b))
		_cuts[0].append(image.get_pixel(3, i).a)
		_cuts[1].append(image.get_pixel(2, i).a)
		_cuts[2].append(1.0)
		for s in SEGMENTS:
			var b := image.get_pixel(roundi((s + 0.5) / SEGMENTS * (K - 1)), i + LOCKS)
			_up3.append(Vector3(b.r, b.g, b.b))
	_down.resize(LOCKS * SEGMENTS)
	_up.resize(LOCKS * SEGMENTS)
	_behind.resize(LOCKS * SEGMENTS)
	_measure()


## Seçili boyda her parçanın ortası.
func _measure() -> void:
	_down3.resize(LOCKS * SEGMENTS)
	for i in LOCKS:
		for s in SEGMENTS:
			var f := (s + 0.5) / SEGMENTS * _cuts[length][i] * (K - 1)
			var k := mini(int(f), K - 2)
			_down3[i * SEGMENTS + s] = _way[i * K + k].lerp(_way[i * K + k + 1], f - k)
	_seen_yaw = INF


## Baş döndüyse parçaların ekrandaki yerini yeniler.
func _look_again() -> void:
	var yaw := turn.yaw if turn else 0.0
	if yaw == _seen_yaw:
		return
	_seen_yaw = yaw
	var c := cos(yaw)
	var d := sin(yaw)
	var z0 := HeadTurn.PIVOT.z
	for n in _down3.size():
		var p := _down3[n]
		var q := _up3[n]
		_down[n] = Vector2(p.x * c + (p.z - z0) * d, p.y)
		_up[n] = Vector2(q.x * c + (q.z - z0) * d, q.y)
		_behind[n] = int((p.z - z0) * c - p.x * d < 0.0)


func _grow(rng: RandomNumberGenerator) -> void:
	# Telefonda ve tarayıcıda daha az ama daha kalın tel
	var light := Layout.on_the_go() or Layout.on_web()
	var per := 12 if light else 27
	var rows := 40 if light else 52
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.mesh = ribbon(rows)
	mesh.instance_count = LOCKS * per
	# Bütün teller tek seferde yüklenir
	var data := PackedFloat32Array()
	for i in LOCKS:
		for k in per:
			var own := [float(i), rng.randf() * TAU, sqrt(rng.randf()), rng.randf()]
			data.append_array([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0])
			data.append_array([1.0 - 0.30 * pow(rng.randf(), 1.7), rng.randf_range(0.0018, 0.0036) * (1.5 if light else 1.0), pow(rng.randf(), 1.5), 1.0])
			data.append_array(own)
	mesh.buffer = data
	_material.shader = preload("res://shaders/hair.gdshader")
	_material.set_shader_parameter("paths", _paths)
	_material.set_shader_parameter("style", _style)
	_material.set_shader_parameter("dye", _dyes)
	_material.set_shader_parameter("locks", LOCKS)
	_strands.multimesh = mesh
	_strands.material_override = _material
	_strands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strands.custom_aabb = AABB(Vector3(-2, -2, -6), Vector3(4, 4, 12))
	_strands.visible = false
	add_child(_strands)


static func ribbon(rows: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for k in rows:
		for s: float in [-1.0, 1.0]:
			points.append(Vector3(s * 0.01, k * 0.01, 0.0))
			uvs.append(Vector2(s, float(k) / (rows - 1)))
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


# ------------------------------------------------------------ işlemler: bir şey değiştiyse true

## Parçanın ekranda durduğu yer.
func spot(i: int, s: int) -> Vector2:
	return _down[i * SEGMENTS + s].lerp(_up[i * SEGMENTS + s], gathered[i])


## Aletin altında saç var mı?
func touches(p: Vector2, reach := REACH) -> bool:
	_look_again()
	for i in LOCKS:
		for s in SEGMENTS:
			var at := spot(i, s)
			if absf(at.x) < 0.5 and at.y < 0.6 and _behind[i * SEGMENTS + s]:
				continue                          # Yüzün ve boynun arkasında kalan saç görünmez
			if at.distance_squared_to(p) < reach * reach:
				return true
	return false


func _pieces(a: Vector2, b: Vector2) -> int:
	return clampi(ceili(a.distance_to(b) / STRIDE), 1, 16)


## Sıcak hava: geçtiği parçaları istenen biçime yaklaştırır.
func shape(a: Vector2, b: Vector2, look: Look, seconds: float) -> bool:
	var pieces := _pieces(a, b)
	if pieces > 1:
		var any := false
		for k in pieces:
			any = shape(a.lerp(b, float(k) / pieces), a.lerp(b, (k + 1.0) / pieces), look, seconds / pieces) or any
		return any
	_at = b
	_blowing = true
	_look_again()
	var goal_wave := 1.0 if look == Look.WAVE else 0.0
	var goal_curl := 1.0 if look == Look.CURL else 0.0
	# Hızlı geçiş de iz bırakır: yol, zaman yerine sayılır
	var amount := SHAPE_RATE * maxf(seconds, a.distance_to(b) * 0.35)
	var changed := false
	for i in LOCKS:
		for s in SEGMENTS:
			var n := i * SEGMENTS + s
			var at := _down[n]
			var d := Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if d >= REACH:
				continue
			var k := amount * (1.0 - 0.6 * d / REACH)
			var was := wave[n] + curl[n] * 2.0 + frizz[n]
			wave[n] = move_toward(wave[n], goal_wave, k)
			curl[n] = move_toward(curl[n], goal_curl, k)
			frizz[n] = move_toward(frizz[n], 0.0 if look == Look.STRAIGHT else 0.12, k)
			changed = changed or not is_equal_approx(was, wave[n] + curl[n] * 2.0 + frizz[n])
	return _touch(changed)


## Fırça: kabaran telleri yatırır, bukleyi yumuşak dalgaya açar.
func comb(a: Vector2, b: Vector2) -> bool:
	var pieces := _pieces(a, b)
	if pieces > 1:
		var any := false
		for k in pieces:
			any = comb(a.lerp(b, float(k) / pieces), a.lerp(b, (k + 1.0) / pieces)) or any
		return any
	_look_again()
	var way := a.distance_to(b)
	var changed := false
	for i in LOCKS:
		for s in SEGMENTS:
			var n := i * SEGMENTS + s
			var at := spot(i, s)
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_squared_to(at) >= COMB_REACH * COMB_REACH:
				continue
			if frizz[n] > 0.25:
				frizz[n] = maxf(frizz[n] - way * 1.6, 0.25)
				changed = true
			if curl[n] > 0.0 and gathered[i] < 0.5:
				var cut := minf(way * 0.35, curl[n])
				curl[n] -= cut
				wave[n] = minf(wave[n] + cut, 1.0)
				changed = true
	return _touch(changed)


## Yukarı sürükleyince saçı tepede toplar, aşağı sürükleyince çözer.
func dye(a: Vector2, b: Vector2, index: int) -> bool:
	var pieces := _pieces(a, b)
	if pieces > 1:
		var any := false
		for k in pieces:
			any = dye(a.lerp(b, float(k) / pieces), a.lerp(b, (k + 1.0) / pieces), index) or any
		return any
	_look_again()
	var goal := _root_of(DYES[index][1])
	var amount := DYE_RATE * maxf(a.distance_to(b), 0.02)
	var changed := false
	for i in LOCKS:
		for s in SEGMENTS:
			var at := spot(i, s)
			var d := Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if d >= DYE_REACH:
				continue
			var n := (i * SEGMENTS + s) * 3
			var k := minf(amount * (1.0 - d / DYE_REACH), 1.0)
			for c in 3:
				if absf(color[n + c] - goal[c]) > 0.002:
					color[n + c] = lerpf(color[n + c], goal[c], k)
					changed = true
	_dye_stale = _dye_stale or changed
	return _touch(changed)


func dye_all(index: int) -> bool:
	if color_index() == index and is_zero_approx(_spread_of(index)):
		return false
	_fill_color(DYES[index][1])
	return _touch(true)


## Saçı keser ya da uzatır.
func set_length(index: int) -> bool:
	if index == length:
		return false
	length = index
	_measure()
	return _touch(true)


func _fill_color(c: Color) -> void:
	var root := _root_of(c)
	for n in color.size():
		color[n] = root[n % 3]
	_dye_stale = true


static func _root_of(c: Color) -> Vector3:
	c = c.srgb_to_linear()
	return Vector3(sqrt(c.r), sqrt(c.g), sqrt(c.b))


func _spread_of(index: int) -> float:
	var root := _root_of(DYES[index][1])
	var sum := 0.0
	for n in color.size():
		sum += absf(color[n] - root[n % 3])
	return sum / color.size()


## Saçın en çok hangi renkte olduğu.
func color_index() -> int:
	var best := 0
	var least := INF
	for i in DYES.size():
		var away := _spread_of(i)
		if away < least:
			least = away
			best = i
	return best


## Yukarı sürükleyince saçı tepede toplar, aşağı sürükleyince çözer.
func gather(a: Vector2, b: Vector2) -> bool:
	_look_again()
	var way := b - a
	if absf(way.y) < 0.002:
		return false
	var goal := 1.0 if way.y > 0.0 else 0.0
	var changed := false
	for i in LOCKS:
		if _goal[i] == goal:
			continue
		for s in SEGMENTS:
			var at := spot(i, s)
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_squared_to(at) < GATHER_REACH * GATHER_REACH:
				_goal[i] = goal
				changed = true
				break
	if changed and goal == 0.0:
		tied = false
	return _touch(changed)


## Elde tutulan aleti gösterir.
func hold(tool: Treatment.Tool) -> void:
	for id: int in MODELS:
		get_node(MODELS[id]).visible = id == tool


func show_dye(index: int) -> void:
	_tint.albedo_color = DYES[index][1]


func place(at: Vector3, tilt: float, tool: Treatment.Tool, working: bool, delta: float) -> void:
	if not MODELS.has(tool):
		return
	var node: Node3D = get_node(MODELS[tool])
	node.position = at
	if tool == Treatment.Tool.BUN:
		node.visible = not tied
		node.rotation = Vector3(0.5, 0.0, tilt)
		return
	if tool == Treatment.Tool.LENGTH:
		node.scale = Vector3.ONE * 1.5
		node.rotation.z = PI / 4.0 + tilt
		return
	_lean = lerpf(_lean, 1.0 if at.x >= 0.0 else -1.0, 1.0 - exp(-9.0 * delta))
	if working and tool in [Treatment.Tool.WAVE, Treatment.Tool.CURL]:
		_turn = wrapf(_turn + delta * 5.0, -PI, PI)        # Silindir tutamı kendine sarar
	node.basis = Basis(Vector3.BACK, _lean * PI / 4.0 + tilt * 0.35) * Basis(Vector3.UP, _turn if tool in [Treatment.Tool.WAVE, Treatment.Tool.CURL] else 0.0)


## Yeterince saç toplandıysa kalanları da alıp lastiği takar.
func tie() -> bool:
	if tied or bun_share() < HELD:
		return false
	_goal.fill(1.0)
	tied = true
	return _touch(true)


func _touch(changed: bool) -> bool:
	if changed:
		_stale = true
		_saved = {}
		styled = true
	return changed


# ------------------------------------------------------------ durum

func bun_share() -> float:
	var sum := 0.0
	for v in _goal:
		sum += v
	return sum / LOCKS


## Saçın en çok hangi biçimde olduğu; -1 kendi hâli.
func look() -> int:
	var sums := [0, 0, 0]
	for n in wave.size():
		if curl[n] > 0.6:
			sums[Look.CURL] += 1
		elif wave[n] > 0.60 and frizz[n] < 0.5:
			sums[Look.WAVE] += 1
		elif wave[n] < 0.12 and curl[n] < 0.12 and frizz[n] < 0.15:
			sums[Look.STRAIGHT] += 1
	var best: int = sums.find(sums.max())
	return best if sums[best] > wave.size() * 0.33 else -1


func snapshot() -> Dictionary:
	if _saved.is_empty():
		_saved = {"wave": wave.duplicate(), "curl": curl.duplicate(), "frizz": frizz.duplicate(), "goal": _goal.duplicate(), "color": color.duplicate(), "length": length, "tied": tied, "styled": styled}
	return _saved


func restore(state: Dictionary) -> void:
	if is_same(state, _saved):
		return
	wave = state.wave.duplicate()
	curl = state.curl.duplicate()
	frizz = state.frizz.duplicate()
	_goal = state.goal.duplicate()
	tied = state.tied
	color = state.color.duplicate()
	_dye_stale = true
	if length != state.length:
		length = state.length
		_measure()
	styled = state.styled
	_stale = true
	_saved = state


# ------------------------------------------------------------ görünüm

## Portrenin yerinde saçsız baş var.
func is_bare() -> bool:
	return _cover >= 1.0

## Tokaları açar ya da saçı yeniden tokalar. at_once: beklemeden (fotoğraf için).
func set_open(on: bool, at_once := false) -> void:
	is_open = on
	if at_once:
		_cover = 1.0 if on else 0.0
		_loose = _cover
		_show()


func advance(delta: float, breath: float) -> void:
	_time += delta
	# Açılırken önce saçsız kareye geçilir, sonra saç dökülür; kapanırken tersi
	if is_open:
		_cover = move_toward(_cover, 1.0, delta / 0.22)
		if _cover >= 1.0:
			_loose = move_toward(_loose, 1.0, delta / OPEN_TIME)
	else:
		_loose = move_toward(_loose, 0.0, delta / (OPEN_TIME * 0.6))
		if _loose <= 0.0:
			_cover = move_toward(_cover, 0.0, delta / 0.22)
	_show()
	if _dye_stale:
		_dye_stale = false
		_dyes.update(_dye_image())
		_face.set_shader_parameter("hair_dye", _average)
		_face.set_shader_parameter("root_dye", _roots)
		if turn:
			turn.dye(_roots)
	if _cover <= 0.0:
		_length = length
		return
	_length = move_toward(_length, length, delta / GROW_TIME)
	_material.set_shader_parameter("cut_to", _length)
	for i in LOCKS:
		if gathered[i] != _goal[i]:
			gathered[i] = move_toward(gathered[i], _goal[i], delta / GATHER_TIME)
			_stale = true
	if _stale:
		_stale = false
		_style.update(_style_image())
	_wind = lerpf(_wind, 1.0 if _blowing else 0.0, 1.0 - exp(-9.0 * delta))
	_blowing = false
	_material.set_shader_parameter("wind", Vector4(_at.x, _at.y, _wind, _time))
	_material.set_shader_parameter("breath", breath)
	if turn:
		_material.set_shader_parameter("turn", Vector2(cos(turn.yaw), sin(turn.yaw)))
		_material.set_shader_parameter("solid", turn.is_turned())
	_band_size = move_toward(_band_size, 1.0 if tied else 0.0, delta * 4.0)
	if _band:
		_band.visible = _band_size > 0.0 and _strands.visible
		var solid := turn != null and turn.is_turned()
		_band.position = (turn.around(Vector3(0.0, 1.44, 0.18)) if solid else Vector3(0.0, 1.44, 2.62)) + Vector3(0, breath, 0)
		_band.rotation.y = turn.yaw if turn else 0.0
		_band.scale = Vector3(2.0, 1.5, 2.0) * lerpf(1.3, 1.0, _band_size)


func _show() -> void:
	_strands.visible = _cover > 0.0
	_material.set_shader_parameter("loose", smoothstep(0.0, 1.0, _loose))
	if _face:
		_face.set_shader_parameter("hair_open", _cover)


func _dye_image() -> Image:
	var data := PackedByteArray()
	data.resize(color.size())
	var sum := Vector3.ZERO
	var low := Vector3.ZERO
	var natural := _root_of(DYES[0][1])
	var dyed := 0
	var dyed_low := 0
	for n in range(0, color.size(), 3):
		var c := Vector3(color[n], color[n + 1], color[n + 2])
		sum += c * c
		var new := int(c.distance_squared_to(natural) > 0.0004)
		dyed += new
		if n / 3 % SEGMENTS < 3:
			low += c * c
			dyed_low += new
		for k in 3:
			data[n + k] = int(c[k] * 255.0 + 0.5)
	sum *= 3.0 / color.size()
	_average = Vector4(sum.x, sum.y, sum.z, smoothstep(0.0, 0.10, dyed * 3.0 / color.size()))
	low /= LOCKS * 3.0
	_roots = Vector4(low.x, low.y, low.z, smoothstep(0.05, 0.40, dyed_low / (LOCKS * 3.0)))
	return Image.create_from_data(SEGMENTS, LOCKS, false, Image.FORMAT_RGB8, data)


func _style_image() -> Image:
	var data := PackedByteArray()
	data.resize(LOCKS * SEGMENTS * 4)
	for i in LOCKS:
		var bun := int(gathered[i] * 255.0)
		for s in SEGMENTS:
			var n := i * SEGMENTS + s
			data[n * 4] = int(wave[n] * 255.0)
			data[n * 4 + 1] = int(curl[n] * 255.0)
			data[n * 4 + 2] = int(frizz[n] * 255.0)
			data[n * 4 + 3] = bun
	return Image.create_from_data(SEGMENTS, LOCKS, false, Image.FORMAT_RGBA8, data)
