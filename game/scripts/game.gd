class_name Game
extends Node
## Oyunun akışı: ana menü -> bakım -> (duraklatma) -> sonuç. Her bakım temiz bir stüdyoyla başlar.

enum State { MENU, CARE, PAUSED, RESULT }

const STUDIO := preload("res://scenes/studio.tscn")

var state := State.MENU
var studio: Node3D
var treatment: Treatment
var hud: Hud
var settings := Settings.new()
var seconds := 0.0                ## Bu bakımda geçen süre; duraklatınca durur

var _moving := false              ## Ekran geçişi sürerken yeni istek alınmaz

var _closing := false

@onready var sound: Sound = $Sound
@onready var menus: Menus = $Menus
@onready var _before: SubViewport = _photo_booth()
@onready var _after: SubViewport = _photo_booth()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false      # Pencere kapatılınca da quit_game çalışır
	settings.load_file()
	settings.apply(get_viewport())
	menus.settings = settings
	menus.start_pressed.connect(start)
	menus.resume_pressed.connect(resume)
	menus.restart_pressed.connect(restart)
	menus.home_pressed.connect(home)
	menus.quit_pressed.connect(quit_game)
	menus.back_to_care_pressed.connect(resume)
	menus.sample_requested.connect(sound.play.bind("damla"))
	menus.settings_changed.connect(func() -> void:
		settings.apply(get_viewport())
		treatment.touch_offset = settings.touch_offset(get_viewport())
		settings.save_file())
	get_window().size_changed.connect(_on_resized)
	home()


func _on_resized() -> void:
	Layout.fit(get_window())
	if Layout.on_the_go():
		settings.apply(get_viewport())
	treatment.touch_offset = settings.touch_offset(get_viewport())


func _process(delta: float) -> void:
	if state == State.CARE:
		seconds += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _moving:
		_step_back()
		get_viewport().set_input_as_handled()


func _step_back() -> void:
	if menus.go_back():
		pass
	elif state == State.CARE:
		pause()
	elif state == State.PAUSED:
		resume()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not _moving:      # Android'in geri tuşu
		if hud and hud.inspection.is_open():
			hud.inspection.close()
		elif state == State.MENU and not menus.go_back():
			quit_game()
		elif state != State.MENU:
			_step_back()


func quit_game() -> void:
	if _closing:
		return
	_closing = true
	await sound.hush()
	get_tree().quit()


func home() -> void:
	if _moving:
		return
	_fresh_studio()
	hud.visible = false
	state = State.MENU
	menus.show_screen(Menus.Screen.MAIN)


func start() -> void:
	if _moving:
		return
	await _photo(_before)
	get_tree().paused = false
	seconds = 0.0
	hud.visible = true
	state = State.CARE
	menus.show_screen(Menus.Screen.NONE)


func restart() -> void:
	if _moving:
		return
	if state == State.RESULT:
		Clients.turn += 1
	_fresh_studio()
	await start()


func pause() -> void:
	if state != State.CARE or _moving:
		return
	treatment.release()
	get_tree().paused = true
	state = State.PAUSED
	menus.show_screen(Menus.Screen.PAUSE)


func resume() -> void:
	if state not in [State.PAUSED, State.RESULT] or _moving:
		return
	get_tree().paused = false
	hud.visible = true
	state = State.CARE
	menus.show_screen(Menus.Screen.NONE)


func finish() -> void:
	if state != State.CARE or _moving or treatment.busy:
		return
	treatment.select(Treatment.Tool.NONE)
	if treatment.busy:            # Elde kopmuş parça vardı; önce tepsiye gitsin
		return
	treatment.lashes.wrap_up()
	treatment.wax.clear()
	treatment.line.clear()
	treatment.advance(1.0)                    # Pedler ve kapanan çizgiler yerine otursun
	state = State.RESULT
	hud.visible = false
	await _photo(_after)
	sound.play("bitis")
	menus.show_result(_before.get_texture(), _after.get_texture(), treatment, seconds)


func _fresh_studio() -> void:
	get_tree().paused = false
	if studio:
		remove_child(studio)
		studio.queue_free()
	studio = STUDIO.instantiate()
	add_child(studio)
	move_child(studio, 0)
	treatment = studio.get_node("Treatment")
	hud = studio.get_node("Hud")
	treatment.touch_offset = settings.touch_offset(get_viewport())
	sound.follow(treatment, studio.get_node("Inspection"))
	hud.pause_requested.connect(pause)
	hud.finish_requested.connect(finish)


## Karşılaştırma kareleri için sahneyi paylaşan ikinci bir kamera.
func _photo_booth() -> SubViewport:
	var view := SubViewport.new()
	view.size = Compare.SHOT
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = Compare.VIEW_HEIGHT
	camera.position = Vector3(Compare.VIEW_CENTER.x, Compare.VIEW_CENTER.y, 10.0)
	view.add_child(camera)
	add_child(view)
	return view


## Yüzü gözler açık ve sabit dururken çeker; ağaç duraklamış kalır.
func _photo(view: SubViewport) -> void:
	_moving = true
	get_tree().paused = true
	var who: Character = studio.get_node("Character")
	var lids := who.lids
	who.lids = 0.0
	who.face.position.y = 0.0
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 3:
		await get_tree().process_frame
	who.lids = lids
	_moving = false
