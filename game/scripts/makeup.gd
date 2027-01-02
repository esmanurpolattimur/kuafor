class_name Makeup
extends Node3D
## Makyaj: fondöten, kontür, allık, aydınlatıcı, far, eyeliner, maskara, ruj ve parlatıcı.
## Sıvı ürün önce nokta nokta durur; fırça ya da sünger onu alıp cilde yedirir.
## Renkler MaskLayer ile aynı ızgarada tutulur, face.gdshader yüze işler.

const N := MaskLayer.N
const CELL := MaskLayer.CELL
const DOT_RADIUS := 0.019
const DOT_GAP := 0.078            ## Sürüklerken iki nokta arası
const BUFF_RADIUS := 0.105
const PUFF_RADIUS := 0.100
const SHADOW_RADIUS := 0.042
const BLEND_RADIUS := 0.055
const LIP_RADIUS := 0.030
const GLOSS_RADIUS := 0.034
const SWAB_RADIUS := 0.026
const CONTOUR_RADIUS := 0.042
const GLOW_RADIUS := 0.070
const BASE_REACH := 24.0          ## Alınan 1 birim fondötenin örttüğü alan
const BLUSH_REACH := 7.0
const COVERAGE: PackedFloat32Array = [0.40, 0.64, 0.88]
const COVERAGE_NAMES := ["hafif", "orta", "tam"]
const FINISH: PackedFloat32Array = [0.0, 0.35, 0.95]
const FINISH_NAMES := ["mat", "doğal", "ışıltılı"]
const MANY_DOTS := 60
const LASHES_PER_EYE := 26
const INK := Color("17110f")

const BASES := [["açık soğuk", Color("e8c6b4")], ["açık sıcak", Color("ebc7a2")], ["orta soğuk", Color("d5a68f")],
	["orta nötr", Color("d6a886")], ["orta sıcak", Color("d3a274")], ["koyu sıcak", Color("b07c53")]]
const BLUSHES := [["gül", Color("d9566b")], ["şeftali", Color("ee7d5e")], ["mercan", Color("e5503f")],
	["erik", Color("a2405f")], ["pembe", Color("ee7f9c")], ["tarçın", Color("b65a3d")]]
const SHADOWS := [["ela", Color("9a6138")], ["koyu kahve", Color("4a2c1f")], ["bakır", Color("b05c33")],
	["gül kurusu", Color("a8646a")], ["altın", Color("c99a4e"), 0.9], ["füme", Color("4a4549")],
	["inci", Color("ead9cb"), 1.0], ["şampanya", Color("d9b48f"), 0.9], ["pudra pembesi", Color("dd9aa6")], ["fuşya", Color("c02a78")],
	["kızıl", Color("9e2f26")], ["turuncu", Color("dc6a2c")], ["hardal", Color("c8922a")],
	["zeytin", Color("6d6a35")], ["zümrüt", Color("1f7a5a"), 0.7], ["turkuaz", Color("2c9aa6"), 0.6], ["gece mavisi", Color("25386f")],
	["lavanta", Color("9a84c4")], ["mor", Color("5d2f86"), 0.5], ["gümüş", Color("b4b6bd"), 1.0]]
const CONTOURS := [["soğuk kahve", Color("7d5a4b")], ["nötr kahve", Color("7c5339")], ["karamel", Color("94613a")], ["kakao", Color("573726")]]
const GLOWS := [["şampanya", Color("f6dcb4")], ["inci", Color("f5ecea")], ["pembe altın", Color("f4bfae")], ["bal", Color("eebb73")]]
## ad, renk, simin yoğunluğu
const LINERS := [["yıldızlı siyah", Color("15121a"), 0.9], ["altın sim", Color("c08a2e"), 1.0], ["gümüş sim", Color("9a9ca6"), 1.0],
	["pembe altın sim", Color("c27a6a"), 1.0], ["bakır sim", Color("964a24"), 1.0], ["mor sim", Color("552a8c"), 1.0],
	["zümrüt sim", Color("0f6a4c"), 1.0], ["gece mavisi sim", Color("1a2f74"), 1.0]]
const LIPSTICKS := [["kiraz", Color("b3162b")], ["gül kurusu", Color("b2545c")], ["mercan", Color("de5240")],
	["böğürtlen", Color("6d1f3c")], ["ten rengi", Color("b9745f")], ["pembe", Color("d9487c")]]
const GLOSSES := [["saydam", Color("f3e4df")], ["bal", Color("d88a3f")], ["şeftali", Color("ee8d72")],
	["gül", Color("d65a72")], ["kiraz", Color("b81f35")], ["erik", Color("7e3350")]]

const MODELS := {
	Treatment.Tool.DOTS: "Aplikator", Treatment.Tool.BLUSH: "Aplikator", Treatment.Tool.GLOSS: "Aplikator",
	Treatment.Tool.BUFF: "Yayma", Treatment.Tool.PUFF: "Damla", Treatment.Tool.SHADOW: "Far",
	Treatment.Tool.BLEND: "Gecis", Treatment.Tool.MASCARA: "Maskara", Treatment.Tool.LIPSTICK: "Ruj",
	Treatment.Tool.SWAB: "Cubuk", Treatment.Tool.CONTOUR: "Kontur", Treatment.Tool.HIGHLIGHT: "Aydinlatici", Treatment.Tool.LINER: "Eyeliner",
}
const PALETTES := {
	Treatment.Tool.DOTS: BASES, Treatment.Tool.BLUSH: BLUSHES, Treatment.Tool.SHADOW: SHADOWS,
	Treatment.Tool.LIPSTICK: LIPSTICKS, Treatment.Tool.GLOSS: GLOSSES,
	Treatment.Tool.CONTOUR: CONTOURS, Treatment.Tool.HIGHLIGHT: GLOWS, Treatment.Tool.LINER: LINERS,
	Treatment.Tool.DYE: Hair.DYES,
}

var coverage := 1
var finish := 1
var picked: Dictionary[int, int] = {Treatment.Tool.DOTS: 3, Treatment.Tool.BLUSH: 0, Treatment.Tool.SHADOW: 0,
	Treatment.Tool.LIPSTICK: 0, Treatment.Tool.GLOSS: 0, Treatment.Tool.CONTOUR: 1, Treatment.Tool.HIGHLIGHT: 0, Treatment.Tool.LINER: 0, Treatment.Tool.DYE: 8}
var used: Dictionary[int, int] = {}          ## Alet -> yüzde son kullanılan renk

var _base := PackedFloat32Array()            ## Yedirilmiş fondöten: renk, örtme
var _dots := PackedFloat32Array()            ## Yedirilmemiş sıvı: renk, kalınlık
var _tint := PackedFloat32Array()            ## Allık, far ve ruj: renk, yoğunluk
var _glow := PackedFloat32Array()            ## Işıltı: renk, yoğunluk (aydınlatıcı ve simli farlar)
var _shade := PackedFloat32Array()           ## Kontürün sürüldüğü yer
var liner := Eyeliner.new()
var _lips := PackedFloat32Array()            ## Dudakta parlatıcı ve ruj dokusu
var _rouge := PackedByteArray()              ## Nokta allık mı
var _coats := PackedFloat32Array()           ## Her kirpikteki maskara, 0..1
var _face := PackedFloat32Array()
var _lid := PackedFloat32Array()
var _lip := PackedFloat32Array()             ## 1 dudak, 0 dışarısı
var _spill := PackedFloat32Array()           ## Rujun taşabildiği yer
var _maps: Array[ImageTexture] = []
var _stale: Array[bool] = [true, true, true, true, true]
var _lash_stale := true
var _saved := {}
var _load := Vector2.ZERO                    ## Fırçadaki ürün: fondöten, allık
var _load_color := [Color.WHITE, Color.WHITE]
var _dotted := Vector2.INF                   ## Son bırakılan nokta
var _strands := Strands.new()
var _heads: Dictionary[String, BaseMaterial3D] = {}
var _clean: Dictionary[String, Color] = {}
var _soil := Color.WHITE
var _material: ShaderMaterial


func _ready() -> void:
	for layer: PackedFloat32Array in [_base, _dots, _tint, _glow]:
		layer.resize(N * N * 4)
	_shade.resize(N * N)
	_lips.resize(N * N * 2)
	_rouge.resize(N * N)
	_coats.resize(LASHES_PER_EYE * 2)
	_measure()
	for i in 3:
		_maps.append(ImageTexture.create_from_image(Image.create_empty(N, N, false, Image.FORMAT_RGBA8)))
	_maps.append(ImageTexture.create_from_image(Image.create_empty(N, N, false, Image.FORMAT_RG8)))
	_maps.append(ImageTexture.create_from_image(Image.create_empty(N, N, false, Image.FORMAT_RGBA8)))
	add_child(_strands)
	_strands.position.z = Lashes.Z - 0.02
	_strands.material.render_priority = 3
	add_child(liner)
	liner.position.z = Lashes.Z - 0.04
	for node: Node3D in _tools():
		node.visible = false
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var material: BaseMaterial3D = mesh.get_active_material(0)
			material.roughness = maxf(material.roughness, Treatment.MIN_ROUGHNESS)
		var head := node.find_child("Renk*", true, false) as MeshInstance3D
		if head:
			_heads[node.name] = head.get_active_material(0).duplicate()
			head.material_override = _heads[node.name]
			_clean[node.name] = _heads[node.name].albedo_color


func attach(material: ShaderMaterial) -> void:
	_material = material
	for i in 5:
		material.set_shader_parameter(["base_map", "dots_map", "color_map", "gloss_map", "glow_map"][i], _maps[i])
	material.set_shader_parameter("painted", false)


static func owns(tool: Treatment.Tool) -> bool:
	return MODELS.has(tool)


func _tools() -> Array:
	return get_children().filter(func(c: Node) -> bool: return not c is Strands and not c is Eyeliner)


func color_of(tool: int) -> Color:
	return PALETTES[tool][picked[tool]][1]


func pick(tool: int, index: int) -> void:
	picked[tool] = index
	_paint_head(tool)


## Elde tutulan aleti gösterir.
func hold(tool: Treatment.Tool) -> void:
	for node: Node3D in _tools():
		node.visible = owns(tool) and node.name == MODELS[tool]
	_load = Vector2.ZERO
	_soil = Color.WHITE
	_paint_head(tool)


func place(at: Vector3, tilt: float, tool: Treatment.Tool) -> void:
	if not owns(tool):
		return
	var node: Node3D = get_node(MODELS[tool])
	node.position = at
	node.rotation = Vector3(0.0, tilt * 0.8, PI / 4.0 + tilt * 0.35)
	if tool in [Treatment.Tool.BUFF, Treatment.Tool.PUFF]:
		_paint_head(tool)


func _paint_head(tool: int) -> void:
	if not MODELS.has(tool) or not _heads.has(MODELS[tool]):
		return
	var name_: String = MODELS[tool]
	var color := _clean[name_]
	match tool:
		Treatment.Tool.DOTS, Treatment.Tool.BLUSH, Treatment.Tool.LIPSTICK, Treatment.Tool.GLOSS, Treatment.Tool.CONTOUR, Treatment.Tool.LINER:
			color = color_of(tool)
		Treatment.Tool.SHADOW, Treatment.Tool.HIGHLIGHT:
			color = color.lerp(color_of(tool), 0.75)
		Treatment.Tool.BUFF, Treatment.Tool.PUFF:
			color = color.lerp(_load_color[0], clampf(_load.x / 90.0, 0.0, 0.6)).lerp(_load_color[1], clampf(_load.y / 60.0, 0.0, 0.6))
		Treatment.Tool.SWAB:
			color = color.lerp(_soil, 0.0 if _soil == Color.WHITE else 0.7)
	_heads[name_].albedo_color = color


# ------------------------------------------------------------ işlemler: bir şey değiştiyse true

## Sıvı ürünü nokta nokta bırakır. Kaç nokta bıraktığını döndürür.
func dot_along(a: Vector2, b: Vector2, blush: bool, first: bool) -> int:
	var placed := 0
	if first:
		_dotted = Vector2.INF
	var steps := maxi(1, ceili(a.distance_to(b) / 0.02))
	for k in range(0 if first else 1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		if p.distance_to(_dotted) < DOT_GAP or _look(_face, p) < 0.6:
			continue
		_drop(p, blush)
		_dotted = p
		placed += 1
	return placed


func _drop(p: Vector2, blush: bool) -> void:
	var tool := Treatment.Tool.BLUSH if blush else Treatment.Tool.DOTS
	var color := color_of(tool)
	if not blush:
		color = color.lerp(Color("f3dd9c"), 0.35)       # Yedirilmemiş sıvı ciltten sarı durur, seçilsin
	var box := _cells(p, DOT_RADIUS + CELL * 4.0)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var d := MaskLayer.cell_to_plane(x, y).distance_to(p)
			var v := clampf((DOT_RADIUS + CELL * 0.9 - d) / (CELL * 1.8), 0.0, 1.0)
			if v > 0.0 or _dots[i * 4 + 3] < 0.02:
				_dots[i * 4] = color.r
				_dots[i * 4 + 1] = color.g
				_dots[i * 4 + 2] = color.b
				_rouge[i] = 1 if blush else 0
			_dots[i * 4 + 3] = maxf(_dots[i * 4 + 3], v)
	used[tool] = picked[tool]
	_touch(1)


## Noktaları alır ve yedirir; yüklüyken cildi boyar, kurudukça yalnız yumuşatır.
func work_in(a: Vector2, b: Vector2, radius: float) -> bool:
	var changed := false
	var steps := maxi(1, ceili(a.distance_to(b) / (radius * 0.4)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		changed = _take(p, radius) or changed
		if _load.x > 0.0:
			var spent := _lay(_base, p, radius, _load_color[0], 0.34, COVERAGE[coverage], _face)
			_load.x = maxf(_load.x - spent, 0.0)
			changed = changed or spent > 0.0
			if spent > 0.0:
				_touch(0)
		if _load.y > 0.0:
			var spent := _lay(_tint, p, radius, _load_color[1], 0.11, 0.34, _face)
			_load.y = maxf(_load.y - spent, 0.0)
			changed = changed or spent > 0.0
			if spent > 0.0:
				_touch(2)
		elif _soften(_tint, p, radius, 0.35, _face):
			_touch(2)
			changed = true
		if _soften(_glow, p, radius, 0.20, _face):
			_touch(4)
			changed = true
		if _soften(_base, p, radius, 0.30, _face):
			_touch(0)
			changed = true
	return changed


## Alınan noktalar fırçaya geçer.
func _take(p: Vector2, radius: float) -> bool:
	var got := Vector2.ZERO
	var box := _cells(p, radius)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var a := _dots[i * 4 + 3]
			if a <= 0.0:
				continue
			var near := 1.0 - MaskLayer.cell_to_plane(x, y).distance_to(p) / radius
			if near <= 0.0:
				continue
			var cut := minf(a, 0.12 + near * 0.5)
			_dots[i * 4 + 3] = a - cut
			var kind := _rouge[i]
			got[kind] += cut
			_load_color[kind] = color_of(Treatment.Tool.BLUSH if kind else Treatment.Tool.DOTS)
	if got == Vector2.ZERO:
		return false
	_load += got * Vector2(BASE_REACH, BLUSH_REACH)
	_touch(1)
	return true


func shade_lid(a: Vector2, b: Vector2) -> bool:
	var spent := 0.0
	var steps := maxi(1, ceili(a.distance_to(b) / (SHADOW_RADIUS * 0.4)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		spent += _lay(_tint, p, SHADOW_RADIUS, color_of(Treatment.Tool.SHADOW), 0.16, 0.86, _lid)
		# Mat renk, altındaki sedefi örter
		_lay(_glow, p, SHADOW_RADIUS, color_of(Treatment.Tool.SHADOW).lerp(Color.WHITE, 0.35), 0.16, 0.95, _lid, shimmer())
	_touch(4)
	return _done_with(Treatment.Tool.SHADOW, spent)


## Seçili farın sedefi: 0 mat, 1 metalik.
func shimmer() -> float:
	var shade: Array = SHADOWS[picked[Treatment.Tool.SHADOW]]
	return shade[2] if shade.size() > 2 else 0.0


## Kontür: keskin kenarlı krem çizgi; damla süngerle gölgeye dönüşür.
func contour(a: Vector2, b: Vector2) -> bool:
	var spent := 0.0
	var steps := maxi(1, ceili(a.distance_to(b) / (CONTOUR_RADIUS * 0.4)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		spent += _lay(_tint, p, CONTOUR_RADIUS, color_of(Treatment.Tool.CONTOUR), 0.30, 0.50, _face)
		var box := _cells(p, CONTOUR_RADIUS)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				if MaskLayer.cell_to_plane(x, y).distance_to(p) < CONTOUR_RADIUS * 0.8:
					_shade[y * N + x] = _face[y * N + x]
	return _done_with(Treatment.Tool.CONTOUR, spent)


## Aydınlatıcı: ışığın vurduğu yerlere ince bir parıltı.
func highlight(a: Vector2, b: Vector2) -> bool:
	var spent := 0.0
	var steps := maxi(1, ceili(a.distance_to(b) / (GLOW_RADIUS * 0.4)))
	for k in range(1, steps + 1):
		spent += _lay(_glow, a.lerp(b, float(k) / steps), GLOW_RADIUS, color_of(Treatment.Tool.HIGHLIGHT), 0.10, 0.85, _face)
	if spent > 0.0:
		_touch(4)
	return _done_with(Treatment.Tool.HIGHLIGHT, spent)


func line_lid(a: Vector2, b: Vector2) -> bool:
	if not liner.draw_along(a, b, picked[Treatment.Tool.LINER]):
		return false
	_saved = {}
	used[Treatment.Tool.LINER] = picked[Treatment.Tool.LINER]
	return true


func paint_lips(a: Vector2, b: Vector2) -> bool:
	var spent := 0.0
	var steps := maxi(1, ceili(a.distance_to(b) / (LIP_RADIUS * 0.5)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		spent += _lay(_tint, p, LIP_RADIUS, color_of(Treatment.Tool.LIPSTICK), 0.42, 0.94, _spill)
		_lay_lip(1, p, LIP_RADIUS, 0.5, _spill)
	return _done_with(Treatment.Tool.LIPSTICK, spent)


func gloss_lips(a: Vector2, b: Vector2) -> bool:
	var spent := 0.0
	var steps := maxi(1, ceili(a.distance_to(b) / (GLOSS_RADIUS * 0.5)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		spent += _lay_lip(0, p, GLOSS_RADIUS, 0.45, _lip)
		if picked[Treatment.Tool.GLOSS] > 0:
			spent += _lay(_tint, p, GLOSS_RADIUS, color_of(Treatment.Tool.GLOSS), 0.22, 0.42, _lip)
	return _done_with(Treatment.Tool.GLOSS, spent)


func _done_with(tool: int, spent: float) -> bool:
	if spent <= 0.0:
		return false
	used[tool] = picked[tool]
	_touch(2)
	return true


## Geçiş fırçası: renkleri birbirine eritir. Dudakta rujun boş kalan yerlerini de doldurur.
func melt(a: Vector2, b: Vector2, lips: bool) -> bool:
	var changed := false
	var steps := maxi(1, ceili(a.distance_to(b) / (BLEND_RADIUS * 0.4)))
	for k in range(1, steps + 1):
		changed = _soften(_tint, a.lerp(b, float(k) / steps), BLEND_RADIUS, 0.5 if lips else 0.28, _lip if lips else _lid, lips) or changed
		if not lips and _soften(_glow, a.lerp(b, float(k) / steps), BLEND_RADIUS, 0.28, _lid):
			_touch(4)
	if changed:
		_touch(2)
		_touch(3)
	return changed


## Pamuklu çubuk: dudağın dışına taşan ruju, göz çevresinde fazla farı alır.
func clean(a: Vector2, b: Vector2, lips: bool) -> bool:
	var changed := false
	var steps := maxi(1, ceili(a.distance_to(b) / (SWAB_RADIUS * 0.5)))
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		if not lips and liner.erase(p, SWAB_RADIUS):
			_soil = Color(LINERS[used.get(Treatment.Tool.LINER, 0)][1])
			changed = true
		var box := _cells(p, SWAB_RADIUS + CELL)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var i := y * N + x
				var near := smoothstep(SWAB_RADIUS + CELL, SWAB_RADIUS * 0.5, MaskLayer.cell_to_plane(x, y).distance_to(p))
				if lips:
					near *= 1.0 - smoothstep(0.15, 0.6, _lip[i])
				if near <= 0.0 or _tint[i * 4 + 3] + _dots[i * 4 + 3] + _glow[i * 4 + 3] <= 0.0:
					continue
				_soil = Color(_tint[i * 4], _tint[i * 4 + 1], _tint[i * 4 + 2])
				for layer: PackedFloat32Array in [_tint, _dots, _glow]:
					layer[i * 4 + 3] = _less(layer[i * 4 + 3], near)
				_lips[i * 2] = _less(_lips[i * 2], near)
				_lips[i * 2 + 1] = _less(_lips[i * 2 + 1], near)
				changed = true
	if changed:
		for i in [1, 2, 3, 4]:
			_touch(i)
		_paint_head(Treatment.Tool.SWAB)
	return changed


## Nemli sünger ciltteki makyajı siler.
func wipe(p: Vector2, radius: float, amount: float) -> bool:
	var changed := false
	var box := _cells(p, radius)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var near := amount * smoothstep(1.0, 0.55, MaskLayer.cell_to_plane(x, y).distance_to(p) / radius)
			if near <= 0.0 or _base[i * 4 + 3] + _tint[i * 4 + 3] + _dots[i * 4 + 3] + _glow[i * 4 + 3] <= 0.0:
				continue
			for layer: PackedFloat32Array in [_base, _dots, _tint, _glow]:
				layer[i * 4 + 3] = _less(layer[i * 4 + 3], near)
			_shade[i] = _less(_shade[i], near)
			changed = true
	if changed:
		for i: int in [0, 1, 2, 4]:
			_touch(i)
	return changed


static func _less(v: float, by: float) -> float:
	v -= by
	return v if v > 0.03 else 0.0


func coat(a: Vector2, b: Vector2) -> bool:
	var changed := false
	var way := a.distance_to(b)
	for i in _coats.size():
		if _coats[i] >= 1.0:
			continue
		var at := _root(i, 1.0) - Vector2(0, 0.025)
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < 0.05:
			_coats[i] = minf(_coats[i] + maxf(way, 0.004) * 5.0, 1.0)
			changed = true
	if changed:
		_lash_stale = true
		_saved = {}
		used[Treatment.Tool.MASCARA] = 0
	return changed


# ------------------------------------------------------------ durum

func on_lid(p: Vector2) -> bool:
	return _look(_lid, p) > 0.2


func on_face(p: Vector2) -> bool:
	return _look(_face, p) > 0.5


func near_lips(p: Vector2) -> bool:
	return _look(_spill, p) > 0.1


func lip_at(p: Vector2) -> float:
	return _look(_lip, p)


func base_at(p: Vector2) -> float:
	return _value(_base, p)


func color_at(p: Vector2) -> float:
	return _value(_tint, p)


func glow_at(p: Vector2) -> float:
	return _value(_glow, p)


func dot_at(p: Vector2) -> float:
	return _value(_dots, p)


func gloss_at(p: Vector2) -> float:
	return _lips[_index(p) * 2]


func has_dots() -> bool:
	for i in range(3, _dots.size(), 4):
		if _dots[i] > 0.2:
			return true
	return false


func is_loaded() -> bool:
	return _load.x + _load.y > 0.0


func dot_count() -> int:
	var sum := 0.0
	for i in range(3, _dots.size(), 4):
		sum += _dots[i]
	return roundi(sum / 8.5)


## Ciltte (göz ve dudak dışında) makyaj var mı?
func covers_face() -> bool:
	for i in N * N:
		if _base[i * 4 + 3] > 0.05 or _dots[i * 4 + 3] > 0.05:
			return true
		if _tint[i * 4 + 3] + _glow[i * 4 + 3] > 0.05 and _lid[i] < 0.1 and _spill[i] < 0.1:
			return true
	return false


## Yüzün fondötenle örtülen oranı.
func base_share() -> float:
	return _share(_base, _face, 0.18)


func lip_share() -> float:
	return _share(_tint, _lip, 0.35)


func lid_share() -> float:
	return _share(_tint, _lid, 0.15)


func blush_share() -> float:
	var n := 0
	for i in N * N:
		if _tint[i * 4 + 3] > 0.10 and _lid[i] < 0.1 and _spill[i] < 0.1 and _shade[i] < 0.5:
			n += 1
	return float(n) / 1400.0


func contour_share() -> float:
	var n := 0
	for i in N * N:
		n += int(_shade[i] > 0.5 and _tint[i * 4 + 3] > 0.06)
	return float(n) / 1400.0


func glow_share() -> float:
	var n := 0
	for i in N * N:
		n += int(_glow[i * 4 + 3] > 0.08 and _lid[i] < 0.1)
	return float(n) / 1400.0


func gloss_share() -> float:
	var all := 0
	var n := 0
	for i in N * N:
		if _lip[i] > 0.5:
			all += 1
			n += int(_lips[i * 2] > 0.3)
	return float(n) / maxi(all, 1)


## Dudağın dışında kalan ruj hücreleri.
func smudges() -> int:
	var n := 0
	for i in N * N:
		if _lips[i * 2 + 1] > 0.25 and _lip[i] < 0.1:
			n += 1
	return n


func coated() -> int:
	return Array(_coats).filter(func(v: float) -> bool: return v > 0.4).size()


## Yüzde gerçekten görünen ürünler: alet -> renk sırası.
func worn() -> Dictionary[int, int]:
	var shares := {Treatment.Tool.DOTS: base_share() > 0.10, Treatment.Tool.BLUSH: blush_share() > 0.10,
		Treatment.Tool.SHADOW: lid_share() > 0.10, Treatment.Tool.MASCARA: coated() > 6,
		Treatment.Tool.CONTOUR: contour_share() > 0.10, Treatment.Tool.HIGHLIGHT: glow_share() > 0.08, Treatment.Tool.LINER: liner.share() > 0.15,
		Treatment.Tool.LIPSTICK: _cream_share() > 0.25, Treatment.Tool.GLOSS: gloss_share() > 0.20}
	var found: Dictionary[int, int] = {}
	for tool: int in shares:
		if shares[tool] and used.has(tool):
			found[tool] = used[tool]
	return found


func _cream_share() -> float:
	var all := 0
	var n := 0
	for i in N * N:
		if _lip[i] > 0.5:
			all += 1
			n += int(_lips[i * 2 + 1] > 0.3)
	return float(n) / maxi(all, 1)


func _share(layer: PackedFloat32Array, zone: PackedFloat32Array, least: float) -> float:
	var all := 0
	var n := 0
	for i in N * N:
		if zone[i] > 0.5:
			all += 1
			n += int(layer[i * 4 + 3] > least)
	return float(n) / maxi(all, 1)


## Değişiklik yokken aynı kayıt paylaşılır; geri alma geçmişi bellek yemez.
func snapshot() -> Dictionary:
	if _saved.is_empty():
		_saved = {"base": _base.duplicate(), "dots": _dots.duplicate(), "tint": _tint.duplicate(), "lips": _lips.duplicate(),
			"glow": _glow.duplicate(), "shade": _shade.duplicate(), "liner": liner.snapshot(),
			"rouge": _rouge.duplicate(), "coats": _coats.duplicate(), "used": used.duplicate()}
	return _saved


func restore(state: Dictionary) -> void:
	if is_same(state, _saved):
		return
	_base = state.base.duplicate()
	_dots = state.dots.duplicate()
	_tint = state.tint.duplicate()
	_lips = state.lips.duplicate()
	_glow = state.glow.duplicate()
	_shade = state.shade.duplicate()
	liner.restore(state.liner)
	_rouge = state.rouge.duplicate()
	_coats = state.coats.duplicate()
	used = state.used.duplicate()
	_load = Vector2.ZERO
	_stale.fill(true)
	_lash_stale = true
	_saved = state


func advance(lids: float, breath: float, at: Vector2) -> void:
	_strands.position.y = breath
	liner.advance(lids, breath, at)
	_material.set_shader_parameter("sway", at * 2.2)
	_strands.material.set_shader_parameter("lids", lids)
	if _lash_stale:
		_lash_stale = false
		_draw_lashes()
	_material.set_shader_parameter("finish", FINISH[finish])
	var sent := false
	for i in 5:
		if _stale[i]:
			_stale[i] = false
			sent = sent or not used.is_empty()
			_maps[i].update(_image(i))
	if sent:
		_material.set_shader_parameter("painted", true)


func _image(which: int) -> Image:
	var layer: PackedFloat32Array = [_base, _dots, _tint, _lips, _glow][which]
	var image := Image.create_from_data(N, N, false, Image.FORMAT_RGBAF if which != 3 else Image.FORMAT_RGF, layer.to_byte_array())
	image.convert(Image.FORMAT_RGBA8 if which != 3 else Image.FORMAT_RG8)
	return image


func _touch(which: int) -> void:
	_stale[which] = true
	_saved = {}


# ------------------------------------------------------------ ızgara

## Rengi alana yedirir; örtme sınıra yaklaşır, aşmaz. Eklenen miktarı döndürür.
func _lay(layer: PackedFloat32Array, p: Vector2, radius: float, color: Color, rate: float, cap: float, zone: PackedFloat32Array, share := 1.0) -> float:
	var spent := 0.0
	var box := _cells(p, radius + CELL * 3.0)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var at := i * 4
			var a := layer[at + 3]
			if a < 0.02:
				layer[at] = color.r          # Yumuşatılan kenar siyaha değil bu renge geçsin
				layer[at + 1] = color.g
				layer[at + 2] = color.b
			var limit := zone[i]
			if limit <= 0.0:
				continue
			var k := rate * limit * smoothstep(1.0, 0.25, MaskLayer.cell_to_plane(x, y).distance_to(p) / radius)
			if k <= 0.0:
				continue
			var more := maxf(cap * minf(limit * 1.4, 1.0) * share - a, 0.0) * k
			if share < 1.0 and a > cap * share:
				more = -minf(a - cap * share, a) * k
			var blend := k * 0.8 if cap > 0.5 else more / maxf(a + more, 0.001)
			if a >= 0.02:
				layer[at] = lerpf(layer[at], color.r, blend)
				layer[at + 1] = lerpf(layer[at + 1], color.g, blend)
				layer[at + 2] = lerpf(layer[at + 2], color.b, blend)
			layer[at + 3] = a + more
			spent += more + k * 0.02
	return spent


func _lay_lip(channel: int, p: Vector2, radius: float, rate: float, zone: PackedFloat32Array) -> float:
	var spent := 0.0
	var box := _cells(p, radius)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var k := rate * zone[i] * smoothstep(1.0, 0.3, MaskLayer.cell_to_plane(x, y).distance_to(p) / radius)
			if k > 0.0:
				var v := _lips[i * 2 + channel]
				_lips[i * 2 + channel] = v + (1.0 - v) * k
				spent += (1.0 - v) * k
	if spent > 0.0:
		_touch(3)
	return spent


## Komşuların ortalamasına yaklaştırır. fill: seyrek yere doğru akar, dolu yer azalmaz.
func _soften(layer: PackedFloat32Array, p: Vector2, radius: float, rate: float, zone: PackedFloat32Array, fill := false) -> bool:
	var box := _cells(p, radius).intersection(Rect2i(2, 2, N - 4, N - 4))
	var cells := PackedInt32Array()
	var values := PackedFloat32Array()
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var k := rate * minf(zone[i] * 1.5, 1.0) * smoothstep(1.0, 0.4, MaskLayer.cell_to_plane(x, y).distance_to(p) / radius)
			if k <= 0.0:
				continue
			var at := i * 4
			var r := 0.0
			var g := 0.0
			var b := 0.0
			var sum := 0.0
			for step: int in [0, -8, 8, -N * 8, N * 8]:
				var q := at + step
				var w := layer[q + 3]
				sum += w
				r += layer[q] * w
				g += layer[q + 1] * w
				b += layer[q + 2] * w
			if sum < 0.02:
				continue
			var a := layer[at + 3]
			var goal := sum / 5.0
			if fill:
				goal = maxf(a, minf(goal * 1.25, 0.94))
			cells.append(at)
			values.append_array([lerpf(layer[at], r / sum, k), lerpf(layer[at + 1], g / sum, k), lerpf(layer[at + 2], b / sum, k), lerpf(a, goal, k)])
			if fill:
				_lips[i * 2 + 1] = maxf(_lips[i * 2 + 1], minf(values[-1] * 1.05, 1.0))
	if cells.is_empty():
		return false
	for n in cells.size():
		for c in 4:
			layer[cells[n] + c] = values[n * 4 + c]
	return true


static func _cells(p: Vector2, radius: float) -> Rect2i:
	var c := MaskLayer.plane_to_cell(p)
	var r := radius / CELL
	var a := Vector2i((c - Vector2(r, r)).floor())
	var b := Vector2i((c + Vector2(r, r)).ceil()) + Vector2i.ONE
	return Rect2i(a, b - a).intersection(Rect2i(0, 0, N, N))


static func _index(p: Vector2) -> int:
	var c := MaskLayer.plane_to_cell(p).round().clamp(Vector2.ZERO, Vector2.ONE * (N - 1))
	return int(c.y) * N + int(c.x)


func _look(zone: PackedFloat32Array, p: Vector2) -> float:
	return zone[_index(p)]


func _value(layer: PackedFloat32Array, p: Vector2) -> float:
	return layer[_index(p) * 4 + 3]


## Ürünlerin sürülebildiği yerler. Dudak, portreden çıkarılan haritadan okunur.
func _measure() -> void:
	var map := (load("res://assets/textures/dudak.png") as Texture2D).get_image()
	var size := Vector2(map.get_size())
	for zone: PackedFloat32Array in [_face, _lid, _lip, _spill]:
		zone.resize(N * N)
	for y in N:
		for x in N:
			var i := y * N + x
			var p := MaskLayer.cell_to_plane(x, y)
			var side := absf(p.x)
			var at := Vector2(p.x + 0.36, -0.14 - p.y) / Vector2(0.72, 0.36) * size
			var lip := 0.0
			if at.x >= 0.0 and at.y >= 0.0 and at.x < size.x and at.y < size.y:
				lip = map.get_pixel(int(at.x), int(at.y)).r
			_lip[i] = lip
			_spill[i] = clampf(1.0 - MaskLayer._outside_ellipse(p, Vector2(0.0, -0.318), Vector2(0.285, 0.128)) / 0.03, 0.0, 1.0)
			_spill[i] = maxf(_spill[i], lip)
			var d := MaskLayer._face_half_width(p.y) - side
			d = minf(d, MaskLayer._outside_ellipse(Vector2(side, p.y), Vector2(0.076, -0.006), Vector2(0.046, 0.024)))
			_face[i] = clampf(0.5 + d / 0.08, 0.0, 1.0) * (1.0 - smoothstep(0.05, 0.6, lip))
			var lid := (Vector2(side, p.y) - Vector2(0.338, 0.418)) / Vector2(0.245, 0.130)
			_lid[i] = smoothstep(1.0, 0.76, lid.length())


# ------------------------------------------------------------ maskara

static func _root(index: int, lids: float) -> Vector2:
	var side := -1.0 if index < LASHES_PER_EYE else 1.0
	return Lashes.lid_at(lerpf(-11.0, 14.5, float(index % LASHES_PER_EYE) / (LASHES_PER_EYE - 1)), side, lids)


func _draw_lashes() -> void:
	for i in _coats.size():
		var amount := _coats[i]
		if amount <= 0.0:
			continue
		var side := -1.0 if i < LASHES_PER_EYE else 1.0
		var t := float(i % LASHES_PER_EYE) / (LASHES_PER_EYE - 1)
		var odd := fmod(i * 0.618, 1.0)
		var up := _root(i, 0.0)
		var down := _root(i, 1.0)
		var long := (0.030 + 0.034 * amount) * (0.66 + 0.5 * sin(PI * clampf(t * 0.75 + 0.2, 0.0, 1.0))) * (0.84 + 0.3 * odd)
		var lean := (t - 0.40) * 1.35 + (odd - 0.5) * 0.22
		var opened := PackedVector2Array()
		var shut := PackedVector2Array()
		for n in 7:
			var s := n / 6.0
			opened.append(up + Vector2(sin(lean) * pow(s, 0.9) * side * long, long * 1.15 * cos(lean * 0.75) * (pow(s, 1.25) - 0.16 * sin(PI * s))))
			shut.append(down + Vector2(sin(lean) * s * side * long, -long * cos(lean * 0.8) * (0.92 * pow(s, 0.85) - 0.24 * s * s * s)))
		_strands.add(opened, 0.0010 + 0.0009 * amount, Color(INK, 0.55 + 0.42 * amount), shut, 0.72)
	_strands.commit()
