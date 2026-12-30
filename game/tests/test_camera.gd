extends SceneTree
## Çalıştırma: godot --headless --path game --script res://tests/test_camera.gd

var _failed := 0


func _initialize() -> void:
	var studio: Node = load("res://scenes/studio.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	var cam: CameraRig = studio.get_node("Camera")
	var view := root.get_visible_rect().size

	check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "kamera dik izdüşüm")
	check(cam.screen_to_plane(view * 0.5).is_equal_approx(cam.home), "ekran ortası = başlangıç noktası")

	var cursor := view * Vector2(0.45, 0.4)
	var before := cam.screen_to_plane(cursor)
	cam.zoom_at(cursor, 2.0)
	await settle()
	check(cam.screen_to_plane(cursor).distance_to(before) < 0.01, "yakınlaşırken imlecin altındaki nokta sabit")

	for i in 40:
		cam.zoom_at(cursor, 1.15)
	check(is_equal_approx(cam.zoom, CameraRig.MAX_ZOOM), "en fazla 4x")
	cam.pan_pixels(Vector2(-99999, 99999))
	var half := Vector2(view.x / view.y, 1.0) * cam.base_height / cam.zoom * 0.5
	check(cam.bounds.grow(0.001).encloses(Rect2(cam.center - half, half * 2.0)), "kaydırma sınırın dışına çıkmıyor")

	var from_camera := cam.project_ray_origin(cursor)
	var mine := cam.screen_to_plane(cursor)
	check(Vector2(from_camera.x, from_camera.y).distance_to(mine) < 0.001, "düzlem hesabı motorla aynı")

	for i in 60:
		cam.zoom_at(cursor, 0.8)
	check(is_equal_approx(cam.zoom, CameraRig.MIN_ZOOM), "en az 1x")

	print("SONUÇ: ", "BAŞARILI" if _failed == 0 else "%d HATA" % _failed)
	quit(1 if _failed else 0)


func settle() -> void:
	for i in 200:
		root.get_node("Studio/Camera")._process(0.05)
	await process_frame


func check(ok: bool, what: String) -> void:
	print("[tamam] " if ok else "[HATA] ", what)
	if not ok:
		_failed += 1
