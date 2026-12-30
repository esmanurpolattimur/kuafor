extends SceneTree
## İnceleme ekranını görüntüler ve kare hızını ölçer.
## Çalıştırma: godot --path game --script res://tests/shoot_inspection.gd -- <klasör>


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var view: Inspection = studio.get_node("Inspection")
	var play := TestPlayer.new(t)
	play.make_dry_mask()
	play.peel_off()
	t.set_process(true)
	t.release()
	await create_timer(3.5).timeout
	view.lens_at = view.tray_point(Vector2(0.02, 0.08))
	await create_timer(0.6).timeout
	await shot(dir + "/8_tepsi.png")
	view.lens_at = view.tray_point(Vector2(-0.22, -0.02))
	await create_timer(0.6).timeout
	await shot(dir + "/9_tepsi_kenar.png")
	# En yoğun yer: burun üstü
	var frames := 0
	var clock := Time.get_ticks_usec()
	while Time.get_ticks_usec() - clock < 6000000:
		view.lens_at = view.tray_point(Vector2(0.02 + 0.05 * sin(frames * 0.05), 0.08))
		await process_frame
		frames += 1
	print("FPS tepsi (vsync kapalı, %s): %.0f" % [root.size, frames / 6.0])
	view.close()
	await create_timer(0.5).timeout
	await shot(dir + "/10_sonra.png")
	quit()


func shot(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
