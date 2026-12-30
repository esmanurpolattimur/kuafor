extends SceneTree
## Çalıştırma: godot --headless --path game --script res://tests/test_character.gd

var _failed := 0


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	var who: Character = studio.get_node("Character")

	check(who.face != null and who.face.mesh.get_faces().size() > 0, "yüz ağı yüklendi")
	var box := who.face.get_aabb()
	check(absf(box.size.x - 3.5) < 0.01 and absf(box.size.y - 3.5) < 0.01, "yüz ölçeği 3,5 x 3,5 birim")
	check(box.end.z > 1.0 and box.end.z < 5.0, "kabartma kameraya bakıyor ve kameranın önünde")
	for key in ["portrait", "eyes_closed", "face_normal", "mask_map"]:
		check(who.face_material.get_shader_parameter(key) is Texture2D, "doku bağlı: " + key)

	who._next_blink = 60.0
	# Yükleme sırasındaki tek uzun kare animasyonu atlatmasın.
	for i in 10:
		await process_frame
	check(is_zero_approx(who.lids), "gözler açık başlıyor")
	who.blink()
	var peak := 0.0
	var until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < until:
		await process_frame
		peak = maxf(peak, who.lids)
	check(peak > 0.8, "kırpma gözü kapatıyor")
	check(who.lids < 0.01, "kırpma sonunda göz yeniden açık")

	who.set_eyes_closed(true)
	await create_timer(0.7).timeout
	check(who.lids > 0.99, "gözler kapatılabiliyor")
	who.blink()
	await create_timer(0.3).timeout
	check(who.lids > 0.99, "kapalıyken kırpma gözü açmıyor")
	who.set_eyes_closed(false)
	who._next_blink = 60.0
	await create_timer(0.7).timeout
	check(who.lids < 0.01, "gözler yeniden açılabiliyor")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
