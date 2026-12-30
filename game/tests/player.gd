class_name TestPlayer
extends RefCounted
## Testlerde oyuncunun hareketlerini taklit eder.

var t: Treatment


func _init(treatment: Treatment) -> void:
	t = treatment
	t.set_process(false)


func drag(path: PackedVector2Array, step := 0.03, delta := 1.0 / 60.0) -> void:
	t.move(path[0])
	t.press(path[0])
	travel(path, step, delta)


func travel(path: PackedVector2Array, step := 0.03, delta := 1.0 / 60.0) -> void:
	for i in path.size() - 1:
		var n := maxi(1, ceili(path[i].distance_to(path[i + 1]) / step))
		for k in range(1, n + 1):
			t.move(path[i].lerp(path[i + 1], float(k) / n))
			t.advance(delta)


func nose_mask() -> void:
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	drag(nose_path())
	t.release()


static func nose_path() -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(0.0, 0.40), Vector2(0.0, 0.28)])
	for row in 6:
		var y := 0.22 - row * 0.065
		var w: float = [0.10, 0.17, 0.22, 0.23, 0.21, 0.13][row]
		p.append(Vector2(-w if row % 2 == 0 else w, y))
		p.append(Vector2(w if row % 2 == 0 else -w, y))
	return p


## Yelpazeyi verilen süre boyunca sallar.
func wave(seconds: float) -> void:
	var delta := 1.0 / 60.0
	t.move(Vector2(0, 0.1))
	t.press(Vector2(0, 0.1))
	for i in int(seconds / delta):
		var a := i * delta * TAU / 0.4
		t.move(Vector2(0.05, 0.08) + Vector2(0.10, 0.16) * sin(a))
		t.advance(delta)
	t.release()


## Burun maskesini sürüp kurutur; örtülen gözenek sayısını döndürür.
func make_dry_mask() -> int:
	nose_mask()
	t.select(Treatment.Tool.FAN)
	wave(5.5)
	return t.pores.under(t.mask).size()


## Kuru maskeyi kenarından tutup kopana kadar çeker; bırakmaz.
func peel_off() -> void:
	t.select(Treatment.Tool.PEEL)
	var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	drag(PackedVector2Array([rim, rim + Vector2(-0.85, -1.0)]))
