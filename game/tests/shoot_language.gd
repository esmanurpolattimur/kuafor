extends SceneTree
## İngilizce arayüzün görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_language.gd -- <klasör>


func _initialize() -> void:
	Settings.path = "user://test_dil_goruntu.cfg"
	DirAccess.remove_absolute(Settings.path)
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.8).timeout
	Language.use(1)
	game.settings.language = 1
	await shot("e1_menu")
	game.menus.open_settings()
	await create_timer(0.5).timeout
	await shot("e2_settings")
	game.menus.go_back()
	game.start()
	await create_timer(1.0).timeout
	var t := game.treatment
	t.select(Treatment.Tool.JELLY)
	t.press(Vector2(0, 0.6))
	await create_timer(0.4).timeout
	await shot("e3_jelly")
	t.open_section(Treatment.Section.BROWS)
	t.select(Treatment.Tool.PLUCK)
	await create_timer(0.8).timeout
	await shot("e4_brows")
	t.open_section(Treatment.Section.LASHES)
	t.select(Treatment.Tool.LASH)
	await create_timer(0.8).timeout
	await shot("e5_lashes")
	game.finish()
	await create_timer(2.0).timeout
	await shot("e6_result")
	DirAccess.remove_absolute(Settings.path)
	await game.sound.hush()
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
