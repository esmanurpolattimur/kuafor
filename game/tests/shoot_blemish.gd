extends SceneTree
## Sivilce sıkmanın adımlarını görüntüler.
## Çalıştırma: godot --path game --script res://tests/shoot_blemish.gd -- <klasör>

var _dir := ""
var t: Treatment


func _initialize() -> void:
	_dir = OS.get_cmdline_user_args()[0]
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	t.blemishes.appear(9)
	await create_timer(0.3).timeout
	await shot("0_yuz")
	t.select(Treatment.Tool.EXTRACT)
	await create_timer(1.2).timeout
	var i := t.blemishes.nearest(Vector2(0.0, 0.1))
	var at := t.blemishes.at[i]
	t.move(at + Vector2(0.15, -0.05))
	await shot("1_yakin")
	t.press(at)
	while t.blemishes.force < 0.85 and t.blemishes.held >= 0:
		await process_frame
	await shot("2_sikma")
	while t.blemishes.held >= 0:
		await process_frame
	await shot("3_cikti")
	t.release()
	t.move(at + Vector2(0.2, -0.1))
	await shot("4_kalan")
	while t.blemishes.core[i] > 0.0:
		t.press(at)
		while t.blemishes.held >= 0:
			await process_frame
		t.release()
	t.select(Treatment.Tool.SWAB)
	t.press(at + Vector2(0.05, 0.0))
	t.move(at)
	t.release()
	t.move(at + Vector2(0.15, -0.12))
	await shot("5_silindi")
	t.select(Treatment.Tool.EXTRACT)
	(studio.get_node("Camera") as CameraRig).focus(Vector2(0.0, 0.12), 3.2, 0.8)
	t.move(Vector2(0.24, 0.02))
	await create_timer(1.0).timeout
	await shot("6_burun")
	for path: Array in [[Vector2(-0.10, 0.07), Vector2(-0.03, 0.10)], [Vector2(0.03, 0.05), Vector2(0.09, 0.07)]]:
		t.press(path[0])
		for k in 90:
			t.move((path[0] as Vector2).lerp(path[1], k / 89.0))
			await create_timer(1.0 / 60.0).timeout
		if path[0].x > 0.0:
			await shot("7_burun_sikma")
		t.release()
	t.move(Vector2(0.24, 0.02))
	await shot("8_burun_cikti")
	quit()


func shot(name_: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(name_ + ".png"))
