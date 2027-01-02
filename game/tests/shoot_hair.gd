extends SceneTree
## Saç biçimlerinin görüntüleri.
## Çalıştırma: godot --path game --script res://tests/shoot_hair.gd -- <klasör> [dönüş]

var h: Hair
var studio: Node


func _initialize() -> void:
	studio = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	for i in 12:
		await process_frame
	(studio.get_node("Character") as Character).hold_blink()
	h = (studio.get_node("Treatment") as Treatment).hair
	(studio.get_node("Treatment") as Treatment).open_section(Treatment.Section.HAIR)
	studio.get_node("Hud").visible = false
	h.set_open(true, true)
	await shot("h0_dogal")
	h.wave.fill(0.0); h.curl.fill(0.0); h.frizz.fill(0.0)
	await shot("h1_duz")
	h.wave.fill(1.0); h.frizz.fill(0.1)
	await shot("h2_dalga")
	h.wave.fill(0.0); h.curl.fill(1.0)
	await shot("h3_bukle")
	h.curl.fill(0.0); h.frizz.fill(0.2)
	h._goal.fill(1.0); h.gathered.fill(1.0); h.tied = true
	await shot("h4_topuz")
	if OS.get_cmdline_user_args().size() > 1:
		await around()
	quit()


## Dönüş, boylar ve renkler
func around() -> void:
	var care: Treatment = studio.get_node("Treatment")
	h._goal.fill(0.0); h.gathered.fill(0.0); h.tied = false
	h.wave.fill(0.5); h.frizz.fill(0.15)
	care.turn.refresh()
	for i in 12:
		await process_frame
	for degrees: int in [0, 1, 45, 90, 135, 180, 225, 270, 315]:
		care.turn.yaw = deg_to_rad(degrees)
		await shot("d%03d" % degrees)
	h._goal.fill(1.0); h.gathered.fill(1.0); h.tied = true
	for degrees: int in [90, 180]:
		care.turn.yaw = deg_to_rad(degrees)
		await shot("e%03d" % degrees)
	h._goal.fill(0.0); h.gathered.fill(0.0); h.tied = false
	h.set_length(0)
	h.dye_all(8)
	care.turn.yaw = 0.0
	await shot("f0_kisa")
	care.turn.yaw = deg_to_rad(-60)
	await shot("f1_kisa")
	h.set_length(2)
	h.dye_all(10)
	care.turn.yaw = 0.0
	await shot("f2_uzun")
	h.dye_all(6)
	care.turn.yaw = deg_to_rad(150)
	await shot("f3_uzun")
	h.set_length(1)
	h.dye_all(12)
	h.curl.fill(1.0)
	care.turn.yaw = deg_to_rad(40)
	await shot("f4_mavi")


func shot(name_: String) -> void:
	h._stale = true
	for i in 4:
		care_().turn.advance(0.0, 0.0, true)
		h.advance(0.3, 0.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], name_])


func care_() -> Treatment:
	return studio.get_node("Treatment")
