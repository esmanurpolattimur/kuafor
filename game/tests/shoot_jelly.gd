extends SceneTree
## Jöle maskenin görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_jelly.gd -- <klasör>

var t: Treatment
var play: TestPlayer


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	var cam: CameraRig = studio.get_node("Camera")
	play = TestPlayer.new(t)
	t.select(Treatment.Tool.JELLY)
	cam.zoom_at(cam.unproject_position(Vector3(0.0, 0.1, 0.0)), 1.7)
	await create_timer(0.9).timeout
	t.dip()
	play.drag(TestPlayer.nose_path())
	t.release()
	await shot("j1_islak")
	t.select(Treatment.Tool.FAN)
	play.wave(5.5)
	t.select(Treatment.Tool.PEEL)
	var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	play.drag(PackedVector2Array([rim, rim + Vector2(-0.34, -0.42)]))
	for i in 30:
		t.advance(0.016)
	await shot("j2_soyma")
	play.travel(PackedVector2Array([rim + Vector2(-0.34, -0.42), rim + Vector2(-0.95, -1.15)]))
	t.set_process(true)
	t.release()
	await create_timer(3.6).timeout
	await shot("j3_tepsi")
	studio.get_node("Inspection").close()
	await create_timer(0.6).timeout
	t.set_process(false)
	t.select(Treatment.Tool.JELLY)
	for i in 7:
		t.set_jelly_color(i)
		t.dip()
		var x := -0.39 + 0.13 * i
		play.drag(PackedVector2Array([Vector2(x, 0.76), Vector2(x, 0.70)]))
		t.release()
		if absf(x) > 0.05:
			play.drag(PackedVector2Array([Vector2(x, 0.12), Vector2(x, -0.02)]))
			t.release()
	t.move(Vector2(0.75, -0.4))
	for i in 30:
		t.advance(0.016)
	await shot("j4_renkler")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
