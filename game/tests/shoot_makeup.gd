extends SceneTree
## Makyaj aşamalarının görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_makeup.gd -- <klasör>

var t: Treatment
var m: Makeup


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	m = t.makeup
	(studio.get_node("Character") as Character).hold_blink()
	await shot("m0_musteri")
	t.open_section(Treatment.Section.BASE)
	t.select(Treatment.Tool.DOTS)
	for p in dots():
		stroke([p])
	await shot("m1_nokta", 0.8)
	t.select(Treatment.Tool.BUFF)
	t.set_coverage(2)
	for side: float in [1.0, -1.0]:
		for turn in 2:
			for i in 9:
				var y := 0.85 - i * 0.18
				stroke([Vector2(0.02 * side, y), Vector2(0.62 * side, y - 0.05)])
		if side > 0.0:
			await shot("m2_yari", 0.3)
	t.select(Treatment.Tool.NONE)
	await shot("m3_ten", 0.8)
	t.open_section(Treatment.Section.CHEEKS)
	t.select(Treatment.Tool.BLUSH)
	for side: float in [1.0, -1.0]:
		stroke([Vector2(0.30 * side, 0.03), Vector2(0.50 * side, 0.16)])
	await shot("m4_allik", 1.0)
	t.select(Treatment.Tool.PUFF)
	for turn in 4:
		stroke([Vector2(0.28, 0.02), Vector2(0.52, 0.17), Vector2(0.44, 0.06), Vector2(0.32, 0.10)])
	await shot("m5_yedirme", 0.3)
	for turn in 4:
		stroke([Vector2(-0.28, 0.02), Vector2(-0.52, 0.17), Vector2(-0.44, 0.06), Vector2(-0.32, 0.10)])
	t.open_section(Treatment.Section.EYES)
	t.select(Treatment.Tool.SHADOW)
	t.set_shade(0)
	for side: float in [1.0, -1.0]:
		t.set_shade(0)
		for turn in 4:
			stroke([Vector2(0.17 * side, 0.40), Vector2(0.33 * side, 0.45), Vector2(0.50 * side, 0.41)])
			stroke([Vector2(0.17 * side, 0.36), Vector2(0.33 * side, 0.38), Vector2(0.50 * side, 0.38)])
		t.set_shade(1)
		for turn in 3:
			stroke([Vector2(0.45 * side, 0.37), Vector2(0.53 * side, 0.42)])
	await shot("m6_far", 1.2)
	t.select(Treatment.Tool.BLEND)
	for side: float in [1.0, -1.0]:
		for turn in 4:
			stroke([Vector2(0.20 * side, 0.45), Vector2(0.38 * side, 0.47), Vector2(0.54 * side, 0.43), Vector2(0.44 * side, 0.38)])
	t.select(Treatment.Tool.MASCARA)
	for turn in 3:
		for side: float in [1.0, -1.0]:
			for i in 12:
				var x := (0.20 + i * 0.025) * side
				stroke([Vector2(x, 0.34), Vector2(x * 1.02, 0.28)])
	await shot("m7_maskara", 0.5)
	t.open_section(Treatment.Section.LIPS)
	t.select(Treatment.Tool.LIPSTICK)
	for y: float in [-0.262, -0.285]:
		stroke([Vector2(-0.20, y - 0.02), Vector2(0.0, y), Vector2(0.20, y - 0.02)])
	for y: float in [-0.325, -0.355, -0.390]:
		stroke([Vector2(-0.19 - (y + 0.325), y), Vector2(0.12, y)])
	stroke([Vector2(0.10, -0.43), Vector2(0.16, -0.42)])
	await shot("m8_ruj", 1.2)
	t.select(Treatment.Tool.BLEND)
	for turn in 4:
		stroke([Vector2(-0.22, -0.30), Vector2(0.22, -0.30), Vector2(0.17, -0.36), Vector2(-0.17, -0.36), Vector2(0.0, -0.41)])
	t.select(Treatment.Tool.SWAB)
	stroke([Vector2(0.05, -0.452), Vector2(0.22, -0.41)])
	stroke([Vector2(0.05, -0.452), Vector2(0.22, -0.41)])
	t.select(Treatment.Tool.GLOSS)
	t.set_shade(1)
	stroke([Vector2(-0.18, -0.37), Vector2(0.0, -0.39), Vector2(0.18, -0.36), Vector2(0.10, -0.34), Vector2(-0.12, -0.34)])
	stroke([Vector2(-0.15, -0.27), Vector2(0.0, -0.265), Vector2(0.15, -0.27)])
	await shot("m9_parlatici", 0.5)
	t.select(Treatment.Tool.NONE)
	t.open_section(Treatment.Section.SKIN)
	t.camera.reset_view(true)
	(studio.get_node("Character") as Character).set_eyes_closed(false)
	await shot("m10_bitti", 1.2)
	quit()


static func dots() -> Array[Vector2]:
	var list: Array[Vector2] = []
	for y in 9:
		for x in 7:
			list.append(Vector2(-0.54 + x * 0.18 + (y % 2) * 0.05, 0.86 - y * 0.18))
	return list


func stroke(points: Array) -> void:
	t.press(points[0])
	for i in range(1, points.size()):
		for k in range(1, 9):
			t.move((points[i - 1] as Vector2).lerp(points[i], k / 8.0))
	t.release()


func shot(name: String, wait := 0.2) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
