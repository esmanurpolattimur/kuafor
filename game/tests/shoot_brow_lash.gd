extends SceneTree
## Kaş ve kirpik aşamalarının görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_brow_lash.gd -- <klasör>

var t: Treatment


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	var who: Character = studio.get_node("Character")
	who.hold_blink()
	var hud: Hud = studio.get_node("Hud")
	hud._tabs[1].pressed.emit()
	t.select(Treatment.Tool.BRUSH)
	t.move(Vector2(0.25, 0.50))
	await create_timer(1.2).timeout
	await shot("b1_kas")
	for side in [-1.0, 1.0]:
		t.press(Vector2(0.05 * side, 0.56))
		for k in 60:
			var x := 0.05 + 0.5 * k / 59.0
			t.move(Vector2(x * side, 0.58 + 0.07 * sin(k * 0.9)))
			await process_frame
		t.release()
	t.select(Treatment.Tool.PLUCK)
	var n := 0
	for i in t.brows.total():
		if t.brows.roots[i].x > 0.0:
			var c := t.brows.curve(i)
			t.move(c[5])
			t.press(c[5])
			if n == 9:
				t.move(c[5] + (c[6] - c[0]).normalized() * 0.045)
				await create_timer(0.3).timeout
				await shot("b2_cekme")
			t.move(c[5] + (c[6] - c[0]).normalized() * 0.09)
			t.release()
			n += 1
	t.move(Vector2(0.62, 0.40))
	await create_timer(0.8).timeout
	await shot("b3_alinmis")
	hud._tabs[2].pressed.emit()
	t.select(Treatment.Tool.PAD)
	t.press(Vector2(0.33, 0.30))
	t.press(Vector2(-0.33, 0.30))
	t.select(Treatment.Tool.LASH)
	for slot in 22:
		t.set_lash_size([0, 1, 1, 2, 2, 3][mini((slot % 15) / 3, 5)])
		if t.lashes.glue == 0:
			t.dip()
		var p := Lashes.root_at(slot, 1.0)
		t.move(p)
		t.press(p)
		t.release()
	t.move(Lashes.root_at(24, 1.0) + Vector2(0.01, -0.02))
	await create_timer(1.2).timeout
	await shot("l1_takma")
	for slot in range(22, 30):
		if t.lashes.glue == 0:
			t.dip()
		var p := Lashes.root_at(slot, 1.0)
		t.press(p)
		t.release()
	t.lashes._wet.fill(0.0)
	t.lashes._messy.fill(0.0)
	t.lashes._dirty = true
	t.select(Treatment.Tool.NONE)
	t.lashes.wrap_up()
	await create_timer(0.5).timeout
	await shot("l2_kapali")
	t.toggle_eyes()
	await create_timer(1.0).timeout
	await shot("l3_acik")
	quit()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
