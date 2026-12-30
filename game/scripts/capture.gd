extends Node
## Test aracı: "-- --capture=<dosya.png> [--eyes-closed] [--zoom=<kat>]" ile açılırsa
## sahnenin görüntüsünü ve ölçümleri kaydedip kapanır.

const WARMUP_FRAMES := 90
const MEASURE_FRAMES := 120


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_run(arg.trim_prefix("--capture="))
		elif arg.begins_with("--tour="):
			Settings.path = "user://tur_ayarlar.cfg"      # Oyuncunun ayarlarına dokunmaz
			await get_tree().process_frame
			var tour := Tour.new()
			tour.process_mode = Node.PROCESS_MODE_ALWAYS
			tour.folder = arg.trim_prefix("--tour=")
			tour.fullscreen = "--tour-fullscreen" in OS.get_cmdline_user_args()
			add_child(tour)
			tour.run()


func _run(path: String) -> void:
	await get_tree().process_frame
	var game: Game = get_tree().current_scene
	await game.start()
	var studio := game.studio
	studio.get_node("Character").hold_blink()
	for arg in OS.get_cmdline_user_args():
		if arg == "--eyes-closed":
			studio.get_node("Character").set_eyes_closed(true)
		elif arg.begins_with("--zoom="):
			var view := get_viewport().get_visible_rect().size
			studio.get_node("Camera").zoom_at(view * Vector2(0.5, 0.45), float(arg.trim_prefix("--zoom=")))
	for i in WARMUP_FRAMES:
		await get_tree().process_frame
	var start := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		await get_tree().process_frame
	var fps := MEASURE_FRAMES * 1e6 / (Time.get_ticks_usec() - start)
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE kayıt=%s fps=%.1f vram_mb=%.0f gpu=%s" % [error_string(error), fps,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			RenderingServer.get_video_adapter_name()])
	get_tree().quit(0 if error == OK else 1)
