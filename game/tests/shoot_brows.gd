extends SceneTree
## Kaş aşamasının görüntüleri: teller, tarama, beyaz kalem, makas.
## Çalıştırma: godot --path game --script res://tests/shoot_brows.gd -- <klasör>

var t: Treatment


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 20:
		await process_frame
	t = studio.get_node("Treatment")
	studio.get_node("Character").hold_blink()
	await create_timer(0.3).timeout
	await shot("k0_genel")
	studio.get_node("Hud")._tabs[1].pressed.emit()
	await create_timer(1.0).timeout
	await shot("k1_dogal")
	t.select(Treatment.Tool.BRUSH)
	t.press(Vector2(0.10, 0.56))
	for k in 90:
		var x := 0.10 + 0.48 * k / 89.0
		t.move(Vector2(x, 0.56 + 0.13 * fposmod(k * 0.25, 1.0)) if k % 4 else Vector2(x, 0.56))
		if k % 4 == 3:
			t.release()
			t.press(Vector2(x, 0.56))
	t.release()
	t.move(Vector2(0.40, 0.72))
	await create_timer(0.4).timeout
	await shot("k2_tarama")
	t.select(Treatment.Tool.PENCIL)
	t.press(outline(0))
	for k in range(1, 161):
		t.move(outline(k))
		if k % 8 == 0:
			await process_frame
		if k == 120:
			await create_timer(0.4).timeout
			await shot("k3_kalem")
	t.release()
	t.select(Treatment.Tool.SCISSORS)
	for k in 9:
		var x := 0.20 + 0.035 * k
		var p := Vector2(x, Brows.edges(x).x + 0.012)
		t.move(p)
		for f in 14:
			await process_frame
		if k == 4:
			await shot("k4_makas")
		t.press(p)
		await create_timer(0.07).timeout
		if k == 4:
			await shot("k5_kesim")
		t.release()
		for f in 10:
			await process_frame
	t.select(Treatment.Tool.PLUCK)
	var b := t.brows
	for i in b.total():
		if b.stray[i] == 1 and b.roots[i].x > 0.13:
			var c := b.curve(i)
			t.press(c[5])
			if b.held >= 0:
				var w := b.curve(b.held)
				t.move(c[5] + (w[6] - w[0]).normalized() * 0.08)
			t.release()
	t.move(Vector2(0.33, 0.652))
	await create_timer(0.5).timeout
	await shot("k6_cimbiz")
	t.clear_line()
	t.select(Treatment.Tool.NONE)
	await create_timer(10.0).timeout
	await shot("k7_sonuc")
	quit()


static func outline(k: int) -> Vector2:
	var a := TAU * k / 160.0
	var x := lerpf(0.125, 0.572, 0.5 - 0.5 * cos(a))
	var e := Brows.edges(x)
	return Vector2(x, (e.x + e.y) * 0.5 + ((e.x - e.y) * 0.5 + 0.007) * pow(absf(sin(a)), 0.45) * signf(sin(a)))


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
