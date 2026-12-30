extends SceneTree
## Kil ve süngerin görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_clay.gd -- <klasör>

const FACE: Array[Vector2] = [Vector2(-0.42, 0.72), Vector2(0.42, 0.72), Vector2(0.42, 0.62), Vector2(-0.42, 0.62),
	Vector2(0.0, 0.62), Vector2(0.0, 0.15), Vector2(-0.46, 0.12), Vector2(0.46, 0.12), Vector2(0.46, 0.0),
	Vector2(-0.46, 0.0), Vector2(-0.42, -0.12), Vector2(0.42, -0.12)]


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	var t: Treatment = studio.get_node("Treatment")
	var play := TestPlayer.new(t)
	t.select(Treatment.Tool.CLAY)
	t.dip()
	play.drag(PackedVector2Array(FACE))
	t.release()
	await shot("k1_islak")
	t.mask.dry.fill(1.0)
	t.mask.restore(t.mask.snapshot())
	t.move(Vector2(0.8, -0.6))
	for i in 40:
		t.advance(0.016)
	await shot("k2_kuru")
	t.select(Treatment.Tool.SPONGE)
	play.drag(PackedVector2Array([Vector2(0.5, 0.12), Vector2(0.12, 0.10), Vector2(0.5, 0.02), Vector2(0.12, -0.02),
			Vector2(0.45, -0.12), Vector2(0.12, 0.05), Vector2(0.44, 0.08), Vector2(0.2, -0.05)]))
	await shot("k3_silme")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
