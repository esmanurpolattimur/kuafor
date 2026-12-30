class_name Pores
extends RefCounted
## Yüzdeki sabit gözenekler. Maskeyle birlikte çıkanlar arka yüzde nokta olarak görünür ve sayılır.

const MAP := 1024
## Bölge başına: adet, merkez, yayılım
const ZONES := [
	[105, Vector2(0.0, 0.06), Vector2(0.085, 0.10)],
	[45, Vector2(0.30, 0.02), Vector2(0.13, 0.12)],
	[45, Vector2(-0.30, 0.02), Vector2(0.13, 0.12)],
	[60, Vector2(0.0, 0.74), Vector2(0.24, 0.08)],
	[40, Vector2(0.0, -0.58), Vector2(0.14, 0.06)],
]

var points := PackedVector2Array()
var sizes := PackedFloat32Array()
## Henüz temizlenmemiş gözeneklerin haritası; temizlik yeni bir doku üretir, eskisi değişmez.
var texture: ImageTexture
var cleaned: Dictionary[int, bool] = {}


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	for zone: Array in ZONES:
		for i in zone[0]:
			var p: Vector2 = zone[1] + Vector2(rng.randfn(), rng.randfn()) * zone[2]
			points.append(p)
			sizes.append(rng.randf_range(0.0016, 0.0036))
	_draw_map()


## Soyulan maskeyle çıkanlar; bir daha görünmez ve sayılmaz.
func clean(ids: PackedInt32Array) -> void:
	for id in ids:
		cleaned[id] = true
	_draw_map()


## Maskenin örttüğü, henüz temizlenmemiş gözenekler.
func under(mask: MaskLayer) -> PackedInt32Array:
	var found := PackedInt32Array()
	for i in points.size():
		if not cleaned.has(i) and mask.thickness_at(points[i]) >= MaskLayer.EDGE:
			found.append(i)
	return found


func _draw_map() -> void:
	var image := Image.create_empty(MAP, MAP, false, Image.FORMAT_L8)
	for i in points.size():
		if not cleaned.has(i):
			_dot(image, points[i], sizes[i])
	image.generate_mipmaps()
	texture = ImageTexture.create_from_image(image)


func _dot(image: Image, p: Vector2, radius: float) -> void:
	var scale := MAP / MaskLayer.SIZE
	var c := Vector2(p.x - MaskLayer.TOP_LEFT.x, MaskLayer.TOP_LEFT.y - p.y) * scale
	var r := radius * scale
	for y in range(maxi(int(c.y - r - 1), 0), mini(int(c.y + r + 2), MAP)):
		for x in range(maxi(int(c.x - r - 1), 0), mini(int(c.x + r + 2), MAP)):
			var v := clampf(r + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(c), 0.0, 1.0)
			if v > image.get_pixel(x, y).r:
				image.set_pixel(x, y, Color(v, v, v))
