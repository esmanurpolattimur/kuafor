extends SceneTree
## Ağda aşamasının görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_wax.gd -- <klasör>

var t: Treatment


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	studio.get_node("Character").hold_blink()
	studio.get_node("Hud")._tabs[1].pressed.emit()
	t.select(Treatment.Tool.PENCIL)
	for k in 81:
		var a := TAU * k / 80.0
		var x := lerpf(0.122, 0.575, 0.5 - 0.5 * cos(a))
		var e := Brows.edges(x)
		var p := Vector2(x, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.005) * pow(absf(sin(a)), 0.45) * signf(sin(a)))
		if k == 0:
			t.press(p)
		t.move(p)
	t.release()
	t.select(Treatment.Tool.WAX)
	t.dip()
	t.press(Vector2(0.17, 0.555))
	for k in 60:
		var x := 0.17 + 0.36 * k / 59.0
		t.move(Vector2(x, Brows.edges(x).y - 0.032))
	await create_timer(1.0).timeout
	await shot("w1_surme")
	t.release()
	t.select(Treatment.Tool.STRIP)
	var at := Vector2(0.345, 0.590)
	t.move(at)
	t.press(at)
	for k in 40:
		t.move(at + Vector2(0.14 * sin(k * 0.6), 0.02))
		await process_frame
	t.release()
	t.move(Vector2(0.60, 0.35))
	await create_timer(0.4).timeout
	await shot("w2_bant")
	var from := at + Vector2(-0.18, 0.0)
	t.press(from)
	for k in 14:
		t.move(from + Vector2(0.42 * k / 13.0, 0.02))
		await process_frame
	await shot("w3_cekme")
	for k in 12:
		t.move(from + Vector2(0.42 + 0.34 * k / 11.0, 0.02))
		await process_frame
	for k in 50:
		t.move(Vector2(0.50, 0.78))
		await process_frame
	await shot("w4_koptu")
	t.release()
	await create_timer(1.2).timeout
	await shot("w5_sonra")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
