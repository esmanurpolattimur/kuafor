extends SceneTree
## Referanstaki akışı oynayıp her adımı görüntüler.
## Çalıştırma: godot --path game --script res://tests/shoot_flow.gd -- <klasör>

var _dir := ""


func _initialize() -> void:
	_dir = OS.get_cmdline_user_args()[0]
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var cam: CameraRig = studio.get_node("Camera")
	var who: Character = studio.get_node("Character")
	who.hold_blink()
	who.lids = 0.5
	await shot("0_kirpma")
	var play := TestPlayer.new(t)
	t.select(Treatment.Tool.CHARCOAL)
	t.dip()
	await create_timer(0.6).timeout
	var focus := cam.unproject_position(Vector3(0.0, 0.15, 0.0))
	cam.zoom_at(focus, 3.0)
	await create_timer(0.7).timeout
	var path := TestPlayer.nose_path()
	play.drag(path.slice(0, 8))
	await shot("1_surme")
	play.travel(path.slice(7))
	t.release()
	cam.reset_view()
	await create_timer(0.7).timeout
	t.move(Vector2(0.55, -0.35))
	for i in 20:
		t.advance(0.016)
	await shot("2_islak")
	t.select(Treatment.Tool.FAN)
	play.wave(1.3)
	await shot("3_yelpaze")
	play.wave(4.0)
	t.move(Vector2(0.75, -0.6))
	for i in 20:
		t.advance(0.016)
	await shot("4_kuru")
	t.select(Treatment.Tool.PEEL)
	cam.zoom_at(cam.unproject_position(Vector3(0.0, 0.1, 0.0)), 1.7)
	await create_timer(0.7).timeout
	var rim := t.mask.nearest_edge(Vector2(0.25, 0.25), 0.4)
	play.drag(PackedVector2Array([rim, rim + Vector2(-0.10, -0.24)]))
	await shot("5_soyma")
	play.travel(PackedVector2Array([rim + Vector2(-0.10, -0.24), rim + Vector2(-0.32, -0.46)]))
	await shot("6_soyma")
	play.travel(PackedVector2Array([rim + Vector2(-0.32, -0.46), rim + Vector2(-0.62, -0.85)]))
	play.travel(PackedVector2Array([rim + Vector2(-0.62, -0.85), Vector2(0.62, 0.05)]))
	await create_timer(1.1).timeout
	for i in 40:
		t.advance(0.016)
	await shot("7_koptu")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(name + ".png"))
