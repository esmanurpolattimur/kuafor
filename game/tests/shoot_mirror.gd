extends SceneTree
## Aynanın görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_mirror.gd -- <klasör>


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var hud: Hud = studio.get_node("Hud")
	studio.get_node("Character").hold_blink()
	Language.use(1)
	t.select(Treatment.Tool.JELLY)
	t.dip()
	t.press(Vector2(0.2, 0.05))
	for i in 30:
		t.move(Vector2(0.2 + 0.01 * i, 0.05 + 0.05 * sin(i * 0.5)))
	t.release()
	await create_timer(0.6).timeout
	await shot("m1_kucuk")
	Language.use(0)
	studio.get_node("Camera").focus(Vector2(0.35, 0.05), 3.0)
	await create_timer(0.8).timeout
	hud.mirror.large = true
	await create_timer(0.6).timeout
	await shot("m2_buyuk")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
