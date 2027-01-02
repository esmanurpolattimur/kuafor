class_name Treatment
extends Node3D
## Bakımın akışı: seçili alet, işaretçi hareketi, maske, soyma ve geri alma.

signal tool_changed(tool: Tool)
signal hint(text: String)
signal history_changed(can_undo: bool, can_redo: bool)
signal load_changed(amount: float)
signal options_changed
signal section_changed(section: Section)
signal sounded(name: String)      ## Tek seferlik ses istendi
signal peeled(piece: PeeledPiece)

enum Tool { NONE, CHARCOAL, FAN, PEEL, SERUM, ROLLER, JELLY, CLAY, SPONGE, BRUSH, PLUCK, PAD, LASH, WAX, STRIP, PENCIL, SCISSORS,
		DOTS, BUFF, BLUSH, PUFF, SHADOW, BLEND, MASCARA, LIPSTICK, GLOSS, SWAB,
		THREAD, CONTOUR, HIGHLIGHT, LINER, HAIRBRUSH, STRAIGHTEN, WAVE, CURL, BUN, DYE, LENGTH, EXTRACT }
enum Section { SKIN, BROWS, LASHES, BASE, CHEEKS, EYES, LIPS, HAIR }

## Hangi alet hangi ürünü sürer
const PRODUCTS: Dictionary[int, MaskLayer.Kind] = {
	Tool.CHARCOAL: MaskLayer.Kind.CHARCOAL,
	Tool.JELLY: MaskLayer.Kind.JELLY,
	Tool.CLAY: MaskLayer.Kind.CLAY,
}

const TOOL_Z := 7.0
const HISTORY := 40
const CLOSE_UP := 2.2             ## Kaş ve kirpik aşamalarındaki yakınlaşma
const BRUSH_SIZES: PackedFloat32Array = [0.055, 0.078, 0.105, 0.140]
const JELLY_STRETCH := 0.55       ## Jöle en çok bu oranda uzar
const SPONGE_RADIUS := 0.135
const SPONGE_RATE := 3.2          ## Süngerin 1 birim yolda aldığı kalınlık
const SOIL := {MaskLayer.Kind.CHARCOAL: Color("4a4543"), MaskLayer.Kind.CLAY: Color("a9b096")}
const FULL_LOAD := 9.0            ## Bir daldırmayla sürülebilen yol (birim)
const WAX_LOAD := 2.6             ## Bir daldırmayla sürülen ağda yolu
const BLADE := 0.15               ## Makasın kesen ağzı (birim)
const SNIP_TIME := 0.20           ## Basılı tutarken iki kesim arası (sn)
const OPEN := 0.20                ## Açık makasta bir ağzın açısı
const FAN_RADIUS := 0.40
const FAN_TICK := 1.0 / 30.0
const FAN_RATE := 1.5            ## Tam hızda sallarken kenarın saniyelik kuruması
const FAN_FULL_SPEED := 2.2       ## Tam etki için işaretçi hızı (birim/sn)
const GRAB_REACH := 0.20
const READY := 0.90
const DETACH := 0.85
const STONE := Vector2(0.125, 0.055)   ## Rulonun ciltteki izinin yarı boyu ve yarı eni
const MIN_ROUGHNESS := 0.42       ## Daha parlak yüzeylerde Mobile çizici alet kenarında siyah piksel bırakıyor
const STONE_RADIUS := 0.085
const SERUM_REACH := 16.0         ## Emilen 1 birim yarıçap kaç birim yolu nemlendirir

const SETTLE := 0.20              ## Parmak bu kadar durunca cımbız ve makas işe başlar (sn)
const OPEN_EYED: PackedInt32Array = [Section.BASE, Section.CHEEKS, Section.LIPS, Section.HAIR]     ## Gözler açık çalışılan bölümler
const SECOND_FINGER := 0.45       ## İkinci parmak bu süre içinde gelirse başlayan iş geri alınır (sn)
## Parmakla kullanırken ucu parmağın biraz üstünde duran aletler
const FINE: PackedInt32Array = [Tool.CHARCOAL, Tool.JELLY, Tool.CLAY, Tool.BRUSH, Tool.PLUCK, Tool.LASH, Tool.WAX, Tool.PENCIL, Tool.SCISSORS, Tool.SERUM,
	Tool.DOTS, Tool.BLUSH, Tool.SHADOW, Tool.BLEND, Tool.MASCARA, Tool.LIPSTICK, Tool.GLOSS, Tool.SWAB,
	Tool.THREAD, Tool.CONTOUR, Tool.LINER, Tool.EXTRACT]

@export var camera: CameraRig
@export var character: Character
@export var peel_quad: MeshInstance3D
@export var spatula: Node3D
@export var jelly_spatula: Node3D
@export var clay_brush: Node3D
@export var sponge: Node3D
@export var comb_brush: Node3D
@export var picker: Node3D
@export var eye_pad: Node3D
@export var wax_stick: Node3D
@export var wax: Wax
@export var pencil: Node3D
@export var scissors: Node3D
@export var line: BrowLine
@export var brows: Brows
@export var lashes: Lashes
@export var fan: Node3D
@export var tweezers: Node3D
@export var dropper: Node3D
@export var roller: Node3D
@export var makeup: Makeup
@export var hair: Hair

var thread := BrowThread.new()
var turn := HeadTurn.new()
var mask := MaskLayer.new()
var pores := Pores.new()
var drops := SerumDrops.new()
var moisture := Moisture.new()
var blemishes := Blemishes.new()
var extractor: Node3D = (load("res://assets/models/sivilce.glb") as PackedScene).instantiate()
var tool := Tool.NONE
var section := Section.SKIN
var lash_size := 1                ## Lashes.LENGTHS sırası
var load_left := 0.0
var done := {"peel": 0, "clay": 0, "serum": 0}   ## Sonuç ekranı için tamamlanan adımlar
var brush_size := 2               ## BRUSH_SIZES sırası
var jelly_color := 0              ## Jelly.COLORS sırası
var fold_point := Vector2.ZERO
var fold_dir := Vector2.ZERO
var lifted := 0.0
var detached := false
var busy := false                 ## Kopan parça düşerken girdi kapalı

var _pointer := Vector2.ZERO
var _last := Vector2.ZERO
var _pressed := false
var touch_offset := Vector2.ZERO  ## Parmak ile aletin ucu arasındaki uzaklık (arayüz birimi)
var _turn_x := 0.0
var _turning := false              ## Boşluktan ya da yüzden tutup başı çeviriyor
var _fingers: Dictionary[int, bool] = {}
var _aiming := false              ## Parmak nişan alıyor, alet henüz işlemiyor
var _still := 0.0                 ## Parmağın kıpırdamadan durduğu süre
var _still_at := Vector2.ZERO
var _held_for := 0.0              ## Bu basışın süresi
var _recorded := false            ## Bu basış geri alma geçmişine yazıldı
var _speed := 0.0
var _fan_time := 0.0
var _grab := Vector2.INF
var _pull := Vector2.ZERO
var _pull_offset := Vector2.ZERO
var _tug := 0.0
var _stretch := 1.0
var _stretch_speed := 0.0
var _wobble := 0.0
var _wobble_speed := 0.0
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _peel_material: ShaderMaterial
var _shown := Vector2.ZERO
var _tilt := 0.0
var _piece_at := Vector2.ZERO
var _piece_offset := Vector2.ZERO
var _piece_angle := 0.0
var _found := PackedInt32Array()
var _bulb: Node3D
var _stone: Node3D
var _roll_angle := PI / 4.0
var _spin := 0.0
var _dent := 0.0
var _serum_left := 0.0            ## Taşın üstünde kalan serumun yeteceği yol
var _before := {}            ## Rulo ya da sünger bir şey değiştirene kadar bekleyen geri alma kaydı
var _foam: BaseMaterial3D
var _had_mask := false            ## Sünger darbesi başlarken yüzde ürün var mıydı
var _soil := Color.WHITE          ## Süngere bulaşan ürünün rengi
var _squash := 0.0
var _blades: Array[Node3D] = []
var _bite := 0.0                  ## Makasın kapanması, 1 kapalı
var _snip_wait := 0.0
var _aim_at := Vector2.INF
var _aim_turn := 0.0
var _tidy := false                ## Çevre temizliği bu bakımda kutlandı
var _near := false                ## Kamera sivilceye yaklaştı
var _sought := Vector2.ZERO       ## Kameranın en son gittiği yer
var _seek_wait := 0.0             ## Sıradaki sivilceye geçmeden önceki bekleme
var _pulling := false             ## Bant çekiliyor (bastırılmıyor)


func _ready() -> void:
	wax.brows = brows
	brows.follow_mask(mask.texture)
	for name_: String in ["BicakA", "BicakB"]:
		_blades.append(scissors.find_child(name_ + "*", true, false))
	_peel_material = peel_quad.material_override
	character.face_material.set_shader_parameter("mask_map", mask.texture)
	_peel_material.set_shader_parameter("mask_map", mask.texture)
	for material: ShaderMaterial in [character.face_material, _peel_material]:
		material.set_shader_parameter("tint_map", mask.tint_texture)
	_peel_material.set_shader_parameter("pore_map", pores.texture)
	character.face_material.set_shader_parameter("moist_map", moisture.texture)
	add_child(extractor)
	character.face_material.set_shader_parameter("blemish_count", 0)
	character.face_material.set_shader_parameter("plug_count", 0)
	character.face_material.set_shader_parameter("squeeze", Vector3.ZERO)
	for node: Node3D in [spatula, jelly_spatula, clay_brush, sponge, comb_brush, picker, eye_pad, wax_stick, pencil, scissors, fan, tweezers, dropper, roller, extractor]:
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var material: BaseMaterial3D = mesh.get_active_material(0)
			material.roughness = maxf(material.roughness, MIN_ROUGHNESS)
	_stone = roller.find_child("Tas*", true, false)
	_foam = (sponge.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0)
	_bulb = dropper.find_child("Balon*", true, false)
	character.face_material.set_shader_parameter("roller", Vector4.ZERO)
	character.face_material.set_shader_parameter("drop_count", 0)
	makeup.attach(character.face_material)
	hair.attach(character.face_material)
	hair.turn = turn
	add_child(turn)
	turn.attach([character.face, brows, lashes, makeup._strands, makeup.liner], character.face_material)
	add_child(thread)
	_reset_fold()
	select(Tool.NONE)


func _process(delta: float) -> void:
	advance(delta)


## Sürükleme başladıysa fare panelin üstüne geçse de izlenir ve bırakma kaçırılmaz.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = true
			if _fingers.size() > 1:
				_stop_touch()
		else:
			_fingers.erase(event.index)
	if _turning:
		if event is InputEventMouseMotion:
			var x := camera.screen_to_plane(event.position).x
			turn.drag(x - _turn_x, get_process_delta_time())
			_turn_x = x
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_turning = false
			turn.let_go()
			get_viewport().set_input_as_handled()
		return
	if not _pressed and not _aiming:
		return
	if event is InputEventMouseMotion:
		move(_under(event))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _aiming:
			_tap()
		release()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _fingers.size() < 2:
			move(_under(event))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _fingers.size() > 1:
				return
			var at := _under(event)
			if wants_turn(at):
				_turning = true
				_turn_x = at.x
				turn.grab()
				return
			if event.device == InputEvent.DEVICE_ID_EMULATION and tool in [Tool.PLUCK, Tool.SCISSORS] and not busy:
				_aiming = true
				_still = 0.0
				_still_at = at
				move(at)
			else:
				press(at)
		else:
			release()
	elif event is InputEventKey and event.keycode in [KEY_LEFT, KEY_RIGHT] and section == Section.HAIR and not event.echo:
		turn.push = 0.0 if not event.pressed else -1.0 if event.keycode == KEY_LEFT else 1.0
	elif event.is_action_pressed("undo"):
		undo()
	elif event.is_action_pressed("redo"):
		redo()


# ------------------------------------------------------------ parmakla kullanım

## Olayın yüzdeki yeri. Parmak, ince işte aletin sapındadır; ucu görünür kalır.
func _under(event: InputEventMouse) -> Vector2:
	var at := event.position
	if event.device == InputEvent.DEVICE_ID_EMULATION and tool in FINE:
		at += touch_offset
	return camera.screen_to_plane(at)


## Saç bölümünde saçın dışından tutulunca baş döner. Saça az kala başlayan hareket yine aletindir.
func wants_turn(at: Vector2) -> bool:
	return section == Section.HAIR and not busy and (tool in [Tool.NONE, Tool.LENGTH] or not hair.touches(at, 0.30))


## İkinci parmak görüntüyü yakınlaştırmak içindir; yeni başlamış darbe silinir.
func _stop_touch() -> void:
	if _turning:
		_turning = false
		turn.let_go()
	_aiming = false
	if not _pressed:
		return
	var slip := _held_for < SECOND_FINGER and not detached
	release()
	if slip and _recorded and not busy:
		undo()
		_redo.clear()
		history_changed.emit(not _undo.is_empty(), false)


## Nişan alırken parmak kalktı: makas bir kez keser, cımbız bekler.
func _tap() -> void:
	_aiming = false
	if tool == Tool.SCISSORS:
		press(_pointer)
		_snip()
	elif tool == Tool.PLUCK and brows.nearest(_pointer) >= 0:
		hint.emit("teli tutmak için parmağını üstünde beklet")


func _take_aim(delta: float) -> void:
	_still = _still + delta if _pointer.distance_to(_still_at) < 0.006 else 0.0
	if _still == 0.0:
		_still_at = _pointer
	if _still < SETTLE or (tool == Tool.PLUCK and brows.nearest(_pointer) < 0):
		return
	_aiming = false
	press(_pointer)


# ------------------------------------------------------------ dışarıdan kullanılan işlemler

func select(next: Tool) -> void:
	if busy:
		return
	release()
	_aiming = false
	tool = next
	camera.free_hand = tool == Tool.NONE
	spatula.visible = tool == Tool.CHARCOAL
	jelly_spatula.visible = tool == Tool.JELLY
	clay_brush.visible = tool == Tool.CLAY
	sponge.visible = tool == Tool.SPONGE
	_soil = Color.WHITE
	_foam.albedo_color = _soil
	comb_brush.visible = tool == Tool.BRUSH
	picker.visible = tool == Tool.LASH
	eye_pad.visible = tool == Tool.PAD
	pencil.visible = tool == Tool.PENCIL
	scissors.visible = tool == Tool.SCISSORS
	brows.aim([])
	_aim_at = Vector2.INF
	wax_stick.visible = tool == Tool.WAX
	wax.ghost = tool == Tool.STRIP and not wax.laid
	fan.visible = tool == Tool.FAN
	tweezers.visible = tool in [Tool.PEEL, Tool.PLUCK]
	dropper.visible = tool == Tool.SERUM
	roller.visible = tool == Tool.ROLLER
	extractor.visible = tool == Tool.EXTRACT
	_seek_wait = 0.0
	if tool == Tool.EXTRACT:
		if not _near:
			_sought = Vector2(0.0, 0.1)
		# Bakılan yerde iş kaldıysa kamera yerinde durur
		if not _near or (blemishes.nearest(_sought, 0.35) < 0 and not blemishes.over_plugs(_sought, 0.25)):
			_seek_blemish(_sought)
	elif _near and tool != Tool.SWAB:
		_near = false
		camera.reset_view()
	makeup.hold(tool)
	hair.hold(tool)
	if tool == Tool.DYE:
		hair.show_dye(makeup.picked[tool])
	thread.visible = tool == Tool.THREAD
	if tool != Tool.NONE and section not in OPEN_EYED:
		character.set_eyes_closed(true)
	_set_load(0.0)
	tool_changed.emit(tool)


## Panelin sekmesi: aletleri değiştirir ve kamerayı o bölgeye götürür.
func open_section(next: Section) -> void:
	if busy or next == section:
		return
	select(Tool.NONE)
	if busy:                  # Elde kopmuş parça vardı
		return
	if not wax.is_clean():
		hint.emit("önce ağdayı bantla al" if not wax.laid else "önce bandı çek")
		return
	section = next
	camera.step_back(section == Section.HAIR)
	turn.free = section == Section.HAIR
	turn.push = 0.0
	turn.home()
	turn.refresh()
	hair.set_open(section == Section.HAIR or hair.tied)
	match section:
		Section.HAIR:
			camera.reset_view()
		Section.SKIN:
			camera.reset_view()
		Section.BROWS:
			camera.focus(Vector2(0.0, 0.56), CLOSE_UP)
		Section.LASHES:
			camera.focus(Vector2(0.0, 0.38), CLOSE_UP)
		Section.BASE:
			camera.reset_view()
		Section.CHEEKS:
			camera.focus(Vector2(0.0, 0.12), 1.5)
		Section.EYES:
			camera.focus(Vector2(0.0, 0.42), CLOSE_UP)
		Section.LIPS:
			camera.focus(Vector2(0.0, -0.30), 3.2, 0.92)
	if section in OPEN_EYED and not lashes.is_wet() and not lashes.has_pads():
		character.set_eyes_closed(false)
	section_changed.emit(section)


## Beyaz kalem izini siler.
func clear_line() -> void:
	if line.is_empty() or _pressed:
		return
	_remember()
	line.clear()
	wax.protect(line.free_area())
	options_changed.emit()


func set_lash_size(index: int) -> void:
	lash_size = index
	options_changed.emit()


## Göz düğmesi: pedler takılıyken ya da tutkal yaşken gözler açılmaz.
func toggle_eyes() -> void:
	if character.eyes_closed:
		if lashes.is_wet():
			hint.emit("önce tutkalı kurut")
			return
		if lashes.has_pads():
			hint.emit("önce göz pedlerini çıkar")
			return
	character.set_eyes_closed(not character.eyes_closed)


## Kalınlık seçimi, 0..3.
func set_brush_size(index: int) -> void:
	brush_size = index
	options_changed.emit()


## Jöle rengi; spatulanın yeni renge batırılması gerekir.
func set_jelly_color(index: int) -> void:
	if index == jelly_color:
		return
	release()
	jelly_color = index
	_set_load(0.0)
	options_changed.emit()


func paints() -> bool:
	return PRODUCTS.has(tool)


## Spatulayı maske kabına daldırır.
func dip() -> void:
	if tool == Tool.LASH:
		lashes.glue = Lashes.GLUE_DIP
		load_changed.emit(1.0)
		sounded.emit("batir")
		return
	if tool == Tool.WAX:
		_set_load(WAX_LOAD)
		sounded.emit("batir")
		return
	if paints():
		_set_load(FULL_LOAD)
		sounded.emit("batir")


func pointer() -> Vector2:
	return _pointer


## O an yapılan hareketin sürekli sesi; ses gerektirmiyorsa boş.
func motion_sound() -> String:
	if not _pressed or detached:
		return ""
	match tool:
		Tool.CHARCOAL, Tool.JELLY, Tool.CLAY:
			if load_left > 0.0 and mask.allows(_pointer):
				return "firca" if tool == Tool.CLAY else "surme"
		Tool.FAN:
			return "yelpaze"
		Tool.PEEL:
			return "soyma"
		Tool.BRUSH:
			return "firca"
		Tool.PENCIL:
			return "kalem"
		Tool.WAX:
			return "surme" if load_left > 0.0 and wax.allows(_pointer) else ""
		Tool.STRIP:
			return "soyma" if _pulling else "sunger"
		Tool.SPONGE:
			return "sunger" if mask.allows(_pointer) else ""
		Tool.ROLLER:
			return "rulo" if mask.allows(_pointer) else ""
		Tool.BUFF:
			return "firca" if makeup.on_face(_pointer) else ""
		Tool.PUFF:
			return "sunger" if makeup.on_face(_pointer) else ""
		Tool.SHADOW, Tool.BLEND, Tool.MASCARA:
			return "firca" if makeup.on_lid(_pointer) or makeup.near_lips(_pointer) else ""
		Tool.LIPSTICK, Tool.GLOSS:
			return "surme" if makeup.near_lips(_pointer) else ""
		Tool.SWAB:
			return "sunger"
		Tool.THREAD, Tool.LINER:
			return "kalem"
		Tool.CONTOUR:
			return "surme" if makeup.on_face(_pointer) else ""
		Tool.HIGHLIGHT:
			return "firca" if makeup.on_face(_pointer) else ""
		Tool.STRAIGHTEN, Tool.WAVE, Tool.CURL:
			return "hava"
		Tool.DYE:
			return "surme" if hair.touches(_pointer) else ""
		Tool.HAIRBRUSH, Tool.BUN:
			return "tarama" if hair.touches(_pointer) else ""
	return ""


func press(p: Vector2) -> void:
	if busy or tool == Tool.NONE:
		return
	_pointer = p
	_last = p
	_held_for = 0.0
	_recorded = false
	match tool:
		Tool.CHARCOAL, Tool.JELLY, Tool.CLAY, Tool.SERUM, Tool.EXTRACT when makeup.covers_face():
			hint.emit("önce makyajı nemli süngerle sil")
			return
		Tool.CHARCOAL, Tool.JELLY, Tool.CLAY:
			var kind := PRODUCTS[tool]
			if mask.kind != kind and not mask.is_empty():
				hint.emit(_clear_first())
				return
			if fold_dir != Vector2.ZERO:
				hint.emit("önce soymayı bitir")
				return
			if load_left <= 0.0:
				hint.emit("fırçayı kaba batır" if tool == Tool.CLAY else "spatulayı kaba batır")
				return
			_remember()
			mask.kind = kind
			_paint(p, p)
		Tool.FAN when section == Section.LASHES:
			if not lashes.is_wet():
				hint.emit("kurutulacak tutkal yok")
				return
			_remember()
		Tool.FAN:
			if mask.is_empty():
				hint.emit("kurutulacak maske yok")
				return
			_remember()
		Tool.PEEL:
			if not _grab_mask(p):
				return
		Tool.SERUM:
			if not _can_drop(p):
				return
			_remember()
			drops.add(p)
			sounded.emit("damla")
		Tool.ROLLER:
			if mask.thickness_at(p) >= MaskLayer.EDGE:
				hint.emit(_clear_first())
				return
			if drops.count() == 0 and moisture.is_dry():
				hint.emit("yedirmek için önce serum damlat")
			_before = _state()
			_serum_left = 0.0
			_shown = p
		Tool.SPONGE:
			if fold_dir != Vector2.ZERO:
				hint.emit("önce soymayı bitir")
				return
			if mask.kind != MaskLayer.Kind.CLAY and mask.thickness_at(p) >= MaskLayer.EDGE and mask.dryness_at(p) > 0.5:
				hint.emit("kuruyan maskeyi cımbızla soy")
				return
			if mask.is_empty() and drops.count() == 0 and not makeup.covers_face() and not blemishes.is_messy():
				hint.emit("silinecek bir şey yok")
			_before = _state()
			_had_mask = not mask.is_empty()
			_wipe(p, p)
		Tool.BRUSH:
			if section == Section.LASHES and lashes.is_wet():
				hint.emit("önce tutkalı kurut")
				return
			if section == Section.LASHES and lashes.count() == 0:
				hint.emit("taranacak ipek kirpik yok")
				return
			if section == Section.BROWS and _wax_in_way(p):
				return
			_before = _state()
			_comb(p, p)
		Tool.WAX:
			if wax.laid:
				hint.emit("önce bandı çek")
				return
			if load_left <= 0.0:
				hint.emit("çubuğu ağdaya batır")
				return
			if line.closed == 0 and wax.is_clean():
				hint.emit("kaşı beyaz kalemle çevirirsen içi korunur")
			_before = _state()
			_spread(p, p)
		Tool.STRIP:
			if not _press_strip(p):
				return
		Tool.PLUCK:
			if _wax_in_way(p):
				return
			if not brows.grab(p):
				hint.emit("bir kaş telini ucundan tut")
				return
			_before = _state()
			sounded.emit("tut")
		Tool.PENCIL:
			if _wax_in_way(p):
				return
			if not BrowLine.allows(p):
				hint.emit("çizgiyi kaşın çevresine çek")
				return
			_before = _state()
			line.start(p)
		Tool.SCISSORS:
			if _wax_in_way(p):
				return
			_before = _state()
			_snip()
		Tool.THREAD:
			if _wax_in_way(p):
				return
			if line.closed == 0:
				hint.emit("kaşı beyaz kalemle çevirirsen içi korunur")
			_before = _state()
		Tool.HAIRBRUSH, Tool.BUN, Tool.DYE:
			if not hair.touches(p, 0.35):
				hint.emit("saçın üstünde gezdir")
				return
			_before = _state()
		Tool.STRAIGHTEN, Tool.WAVE, Tool.CURL:
			if hair.bun_share() > 0.5:
				hint.emit("önce topuzu çöz: topuz aletiyle aşağı çek")
				return
			if not hair.touches(p, 0.35):
				hint.emit("saçın üstünde gezdir")
				return
			_before = _state()
		Tool.PAD:
			_put_pad(p)
			return
		Tool.LASH:
			if not _can_lash(p):
				return
			_before = _state()
			_lash(p)
		Tool.EXTRACT:
			if mask.thickness_at(p) >= MaskLayer.EDGE:
				hint.emit(_clear_first())
				return
			if not blemishes.grab(p):
				hint.emit("sıkılacak sivilce kalmadı" if blemishes.all_out() else "halkayı beyaz ucun üstüne koy")
				return
			_before = _state()
			_seek_wait = 0.0
			sounded.emit("tut")
		Tool.SWAB when section == Section.SKIN:
			_before = _state()
			_dab(p, p)
		_ when Makeup.owns(tool):
			if not _may_paint(p):
				return
			_before = _state()
			_paint_face(p, p, true)
	_pressed = true


func move(p: Vector2) -> void:
	_pointer = p
	if not _pressed:
		return
	match tool:
		Tool.CHARCOAL, Tool.JELLY, Tool.CLAY:
			var way := p.distance_to(_last)
			if load_left <= 0.0:
				return
			if way > 0.004:
				_paint(_last, p)
				_last = p
				_set_load(load_left - way)
				if load_left <= 0.0:
					hint.emit("fırçayı kaba batır" if tool == Tool.CLAY else "spatulayı kaba batır")
		Tool.PEEL:
			_pull_to(p + _pull_offset)
		Tool.SPONGE:
			_wipe(_last, p)
			_last = p
		Tool.BRUSH:
			_comb(_last, p)
			_last = p
		Tool.WAX:
			_spread(_last, p)
			_last = p
		Tool.STRIP:
			if _pulling:
				wax.pull(p)
			elif wax.rub(_last, p):
				sounded.emit("yapis")
				hint.emit("bant yapıştı, ucundan hızla çek")
			_last = p
		Tool.PENCIL:
			line.draw_to(p)
		Tool.PLUCK:
			if brows.pull(p):
				_remember_once()
				sounded.emit("cek")
				_praise()
		Tool.LASH:
			var steps := maxi(1, ceili(_last.distance_to(p) / 0.01))
			for k in range(1, steps + 1):
				_lash(_last.lerp(p, float(k) / steps))
			_last = p
		Tool.EXTRACT:
			if blemishes.held >= 0 and p.distance_to(blemishes.at[blemishes.held]) > Blemishes.SLIP:
				blemishes.let_go()
				hint.emit("halka kaydı, yeniden yerleştir")
		Tool.SWAB when section == Section.SKIN:
			_dab(_last, p)
			_last = p
		Tool.THREAD:
			_roll_thread(_last, p)
			_last = p
		Tool.HAIRBRUSH:
			if hair.comb(_last, p):
				_remember_once()
			_last = p
		Tool.DYE:
			if hair.dye(_last, p, makeup.picked[Tool.DYE]):
				_remember_once()
			_last = p
		Tool.BUN:
			if p.distance_to(_last) > 0.01:
				_gather(_last, p)
				_last = p
		_ when Makeup.owns(tool):
			if p.distance_to(_last) > 0.003:
				_paint_face(_last, p, false)
				_last = p


func _paint(a: Vector2, b: Vector2) -> void:
	if mask.kind == MaskLayer.Kind.JELLY:
		mask.stroke_tinted(a, b, BRUSH_SIZES[brush_size], Jelly.tint(jelly_color))
	else:
		mask.stroke(a, b, BRUSH_SIZES[brush_size])
	drops.wipe_under(mask)


## Bükülü ip, geçtiği sıradaki tüyleri alır.
func _roll_thread(a: Vector2, b: Vector2) -> void:
	var caught := thread.under(a, b, brows, wax)
	if caught.is_empty():
		return
	for i in caught:
		brows.thread_off(i, b - a)
	_remember_once()
	sounded.emit("cek")
	_praise()


func _gather(a: Vector2, b: Vector2) -> void:
	if hair.gather(a, b):
		_remember_once()


## Fondöten ve allık temiz, kuru cilde sürülür; yanlış yerde ne yapılacağını söyler.
func _may_paint(p: Vector2) -> bool:
	if section in [Section.BASE, Section.CHEEKS] and (not mask.is_empty() or drops.count() > 0):
		hint.emit(_clear_first())
		return false
	if section == Section.EYES and lashes.is_wet():
		hint.emit("önce tutkalı kurut")
		return false
	match tool:
		Tool.DOTS, Tool.BLUSH:
			if not makeup.on_face(p):
				hint.emit("noktaları cilde bırak")
				return false
		Tool.BUFF, Tool.PUFF:
			if not makeup.has_dots() and not makeup.is_loaded() and makeup.used.is_empty():
				hint.emit("önce nokta nokta fondöten bırak" if section == Section.BASE else "önce yanağa birkaç nokta allık bırak")
		Tool.SHADOW:
			if not makeup.on_lid(p):
				hint.emit("farı göz kapağına sür")
				return false
		Tool.LINER:
			if not Eyeliner.near(p):
				hint.emit("çizgiyi kirpik dibinden başlat")
				return false
		Tool.CONTOUR, Tool.HIGHLIGHT:
			if not makeup.on_face(p):
				hint.emit("cildin üstünde gezdir")
				return false
		Tool.LIPSTICK, Tool.GLOSS:
			if not makeup.near_lips(p):
				hint.emit("dudağın üstünde gezdir")
				return false
	return true


func _paint_face(a: Vector2, b: Vector2, first: bool) -> void:
	var changed := false
	match tool:
		Tool.DOTS, Tool.BLUSH:
			changed = makeup.dot_along(a, b, tool == Tool.BLUSH, first) > 0
			if changed:
				sounded.emit("damla")
		Tool.BUFF:
			changed = makeup.work_in(a, b, Makeup.BUFF_RADIUS)
		Tool.PUFF:
			changed = makeup.work_in(a, b, Makeup.PUFF_RADIUS)
		Tool.SHADOW:
			changed = makeup.shade_lid(a, b)
		Tool.BLEND:
			changed = makeup.melt(a, b, section == Section.LIPS)
		Tool.MASCARA:
			changed = makeup.coat(a, b)
		Tool.LIPSTICK:
			changed = makeup.paint_lips(a, b)
		Tool.GLOSS:
			changed = makeup.gloss_lips(a, b)
		Tool.CONTOUR:
			changed = makeup.contour(a, b)
		Tool.HIGHLIGHT:
			changed = makeup.highlight(a, b)
		Tool.LINER:
			changed = makeup.line_lid(a, b)
		Tool.SWAB:
			changed = makeup.clean(a, b, section == Section.LIPS)
	if changed:
		_remember_once()


## Panelden seçilen ürün rengi, örtme ve bitiş.
func set_shade(index: int) -> void:
	makeup.pick(tool, index)
	if tool == Tool.DYE:
		hair.show_dye(index)
	options_changed.emit()


func set_hair_length(index: int) -> void:
	var before := _state()
	var shorter := index < hair.length
	if hair.set_length(index):
		_before = before
		_recorded = false
		_remember_once()
		_before = {}
		sounded.emit("makas" if shorter else "tik")
	options_changed.emit()


func dye_all() -> void:
	var before := _state()
	if hair.dye_all(makeup.picked[Tool.DYE]):
		_before = before
		_recorded = false
		_remember_once()
		_before = {}
		sounded.emit("damla")


func set_coverage(index: int) -> void:
	makeup.coverage = index
	options_changed.emit()


func set_finish(index: int) -> void:
	makeup.finish = index
	options_changed.emit()


func _remember_once() -> void:
	if not _before.is_empty():
		_remember(_before)
		_before = {}


func _comb(a: Vector2, b: Vector2) -> void:
	if (brows if section == Section.BROWS else lashes).comb(a, b):
		_remember_once()


## Son dağınık tüy de alındıysa haber verir.
func _praise() -> bool:
	if not brows.is_clean() or _tidy:
		return false
	_tidy = true
	sounded.emit("temiz")
	hint.emit("kaşların çevresi tertemiz")
	return true


## Makasın ağzı: uçtan sapa doğru.
func _blade_end(p: Vector2) -> Vector2:
	return p + Vector2(sin(scissors.rotation.z), -cos(scissors.rotation.z)) * BLADE


func _snip() -> void:
	_bite = 1.0
	_snip_wait = SNIP_TIME
	_aim_at = Vector2.INF
	sounded.emit("makas")
	if brows.snip(_pointer, _blade_end(_pointer)) > 0:
		_remember_once()


## Cımbızın ya da makasın ucundaki teller parlar.
func _aim() -> void:
	if section != Section.BROWS or tool not in [Tool.PLUCK, Tool.SCISSORS] or (_pressed and tool == Tool.PLUCK) or wax.laid:
		return
	if _pointer.distance_to(_aim_at) < 0.001 and absf(scissors.rotation.z - _aim_turn) < 0.004:
		return
	_aim_at = _pointer
	_aim_turn = scissors.rotation.z
	if tool == Tool.PLUCK:
		var i := brows.nearest(_pointer)
		brows.aim([i] if i >= 0 else [])
	else:
		brows.aim(brows.crossing(_pointer, _blade_end(_pointer)).keys())


## Ağda ya da bant dururken tüye dokunulmaz.
func _wax_in_way(p: Vector2) -> bool:
	if wax.laid:
		hint.emit("önce bandı çek")
	elif wax.coat_at(p) >= Wax.COATED:
		hint.emit("önce ağdayı bantla al")
	else:
		return false
	return true


func _spread(a: Vector2, b: Vector2) -> void:
	if load_left <= 0.0:
		return
	if wax.stroke(a, b):
		_remember_once()
	_set_load(load_left - a.distance_to(b))
	if load_left <= 0.0:
		hint.emit("çubuğu ağdaya batır")


## Bandı koyar, bastırır ya da yapıştıysa tutar.
func _press_strip(p: Vector2) -> bool:
	_pulling = false
	if wax.laid:
		if not wax.on_strip(p) and not wax.on_flap(p):
			hint.emit("bandın üstüne dokun")
			return false
		if wax.pressed >= 1.0:
			_before = _state()
			_pulling = true
			wax.grab(p)
			sounded.emit("tut")
		return true
	_before = _state()
	if not wax.lay(p):
		_before = {}
		hint.emit("önce ağdayı sür")
		return false
	_remember_once()
	wax.ghost = false
	sounded.emit("ped")
	return true


func _put_pad(p: Vector2) -> void:
	if not lashes.on_eye(p):
		hint.emit("pedi kirpiklerin altına yerleştir")
		return
	var eye := Lashes.eye_of(p)
	if lashes.pads[eye] and lashes.is_wet():
		hint.emit("önce tutkalı kurut")
		return
	_remember()
	character.set_eyes_closed(true)
	lashes.toggle_pad(eye)
	sounded.emit("ped")


func _can_lash(p: Vector2) -> bool:
	if lashes.nearest(p) < 0:
		hint.emit("demeti kirpik dibine yaklaştır")
	elif not lashes.pads[Lashes.eye_of(p)]:
		hint.emit("önce göz pedini yerleştir")
	elif lashes.glue <= 0:
		hint.emit("demeti tutkala batır")
	else:
		return true
	return false


func _lash(p: Vector2) -> void:
	var slot := lashes.nearest(p)
	if not lashes.can_place(slot, lash_size):
		return
	lashes.place(slot, lash_size)
	_remember_once()
	sounded.emit("yapis")
	load_changed.emit(float(lashes.glue) / Lashes.GLUE_DIP)
	if lashes.glue == 0:
		hint.emit("demeti tutkala batır")


## Sünger: geçtiği yerde ürünü inceltir, damlaları alır, cildi hafif nemli bırakır.
func _wipe(a: Vector2, b: Vector2) -> void:
	var way := maxf(a.distance_to(b), 0.02)
	var steps := ceili(way / 0.04)
	for k in range(1, steps + 1):
		var at := a.lerp(b, float(k) / steps)
		var wiped := mask.wipe(at, SPONGE_RADIUS, SPONGE_RATE * way / steps)
		var taken := drops.absorb(at, Vector2.RIGHT, Vector2(0.0, SPONGE_RADIUS * 0.75))
		var rinsed := makeup.wipe(at, SPONGE_RADIUS, SPONGE_RATE * way / steps)
		if blemishes.wipe(at, at, SPONGE_RADIUS * 0.8):
			_remember_once()
		if not wiped and not rinsed and taken <= 0.0:
			continue
		if not _before.is_empty():
			_remember(_before)
			_before = {}
		if wiped:
			var stain: Color = SOIL.get(mask.kind, Jelly.COLORS[jelly_color][1])
			_soil = _soil.lerp(stain, 0.02)
			_foam.albedo_color = Color.WHITE.lerp(_soil, 0.85)
			if mask.thickness_at(at) < MaskLayer.EDGE:
				moisture.spread(at, Vector2.RIGHT, Vector2(0.03, 0.07), 0.35)


## Pamuklu çubuk sivilceden çıkanı alır.
func _dab(a: Vector2, b: Vector2) -> void:
	if not blemishes.wipe(a, b, Makeup.SWAB_RADIUS):
		return
	_remember_once()
	sounded.emit("damla")
	if blemishes.all_clear():
		sounded.emit("temiz")
		hint.emit("cilt temizlendi, serum kızarıklığı alır")


## Kamerayı p'ye en yakın dolu sivilceye götürür.
func _seek_blemish(p: Vector2) -> void:
	var i := blemishes.nearest(p)
	if i < 0 and blemishes.plugs_out() == blemishes.plug_at.size():
		return
	_near = true
	_sought = blemishes.at[i] if i >= 0 else Vector2(0.0, 0.12)
	camera.focus(_sought * Vector2(0.85, 0.95) if i >= 0 else _sought, 3.2, 0.8)


## Basılı tutulan sivilceyi sıkar; görünürde iş kalmayınca sıradakine geçer.
func _squeeze(delta: float) -> void:
	if _pressed and blemishes.held >= 0:
		var i := blemishes.held
		if blemishes.press(delta):
			_remember_once()
			sounded.emit("patla")
			if blemishes.core[i] > 0.0:
				hint.emit("biraz daha var, bir kez daha sık")
			else:
				hint.emit("çıkanı pamuklu çubukla sil")
				_seek_wait = 1.3
	elif _pressed and blemishes.on_nose:
		var out := blemishes.press_nose(_pointer, delta)
		if out > 0:
			_remember_once()
			sounded.emit("pit")
			if blemishes.plugs_out() == blemishes.plug_at.size():
				hint.emit("burun boşaldı, çıkanları pamuklu çubukla sil")
	elif _seek_wait > 0.0 and not _pressed:
		_seek_wait -= delta
		if _seek_wait <= 0.0:
			_seek_blemish(_pointer)


## Yüzdeki ürünün nasıl temizleneceği.
func _clear_first() -> String:
	if mask.is_empty():
		return "önce serumu ruloyla yedir ya da süngerle sil"
	return "önce kili süngerle sil" if mask.kind == MaskLayer.Kind.CLAY else "önce maskeyi soy"


func release() -> void:
	if not _pressed:
		return
	_pressed = false
	if detached:
		_drop_piece()
	if tool == Tool.SERUM:
		drops.settle()
	elif tool == Tool.EXTRACT:
		if (blemishes.held >= 0 and blemishes.force < 1.0) or (blemishes.on_nose and not _before.is_empty()):
			hint.emit("içi çıkana kadar basılı tut")
		blemishes.let_go()
		_before = {}
	elif tool == Tool.PLUCK:
		brows.let_go()
		_before = {}
	elif tool == Tool.STRIP:
		if _pulling:
			if wax.lift > 0.0:
				_remember_once()
			wax.let_go()
		_pulling = false
		_before = {}
		wax.ghost = not wax.laid
	elif tool == Tool.PENCIL:
		if line.finish(_pointer):
			_remember_once()
			var had := line.closed
			wax.protect(line.free_area())
			if line.closed > had + 20:
				hint.emit("çizgi kapandı, içi ağdadan korunur")
			options_changed.emit()
	elif tool in [Tool.LASH, Tool.BRUSH, Tool.WAX, Tool.SCISSORS, Tool.THREAD, Tool.HAIRBRUSH, Tool.STRAIGHTEN, Tool.WAVE, Tool.CURL]:
		_before = {}
	elif tool == Tool.DYE:
		_before = {}
	elif tool == Tool.BUN:
		_before = {}
		if hair.tie():
			sounded.emit("lastik")
			hint.emit("topuz hazır")
		elif hair.bun_share() > 0.02 and not hair.tied:
			hint.emit("kalan saçı da tepeye topla")
	elif tool == Tool.SPONGE:
		_before = {}
		if mask.is_empty():
			if _had_mask and mask.kind == MaskLayer.Kind.CLAY:
				done.clay += 1
				sounded.emit("temiz")
			mask.clear()          # Kalan ince film de gider


## Zamanla ilerleyen işler: kuruma, alet hareketi, asılı parça.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	_held_for += delta
	if _aiming:
		_take_aim(delta)
	_speed = lerpf(_speed, _pointer.distance_to(_shown) / maxf(delta, 0.001) if tool != Tool.FAN else _fan_speed(delta), 1.0 - exp(-10.0 * delta))
	if tool == Tool.FAN and _pressed:
		_fan_time += delta
		if _fan_time >= FAN_TICK:
			var air := _fan_time * clampf(_speed / FAN_FULL_SPEED, 0.10, 1.0)
			if section == Section.LASHES:
				lashes.blow(_pointer, FAN_RADIUS, air)
			else:
				mask.blow(_pointer, FAN_RADIUS, air * FAN_RATE)
			_fan_time = 0.0
	if tool == Tool.SERUM and _pressed:
		drops.grow(delta)
	if tool == Tool.EXTRACT:
		_squeeze(delta)
	blemishes.advance(delta, character.face_material)
	drops.advance(delta, character.face_material)
	moisture.advance(delta)
	_tug = move_toward(_tug, 0.0, delta * 0.5)
	mask.upload()
	_move_tool(delta)
	makeup.advance(character.lids, character.face.position.y, _shown)
	if _pressed and tool in [Tool.STRAIGHTEN, Tool.WAVE, Tool.CURL]:
		if hair.shape(_last, _pointer, tool - Tool.STRAIGHTEN, delta):
			_remember_once()
		_last = _pointer
	turn.advance(delta, character.face.position.y, hair.is_bare())
	hair.advance(delta, character.face.position.y)
	var breath := character.face.position.y
	_snip_wait -= delta
	if tool == Tool.SCISSORS and _pressed and _snip_wait <= 0.0:
		_snip()
	_aim()
	line.advance(breath)
	brows.advance(delta, character.face_material, _shown, breath)
	var had := wax.detached
	wax.advance(delta, character.face_material, _shown, breath)
	if wax.detached and not had:
		_strip_off()
	lashes.advance(delta, character.face_material, character.lids, breath, _shown, tool == Tool.LASH, lash_size)
	_bounce(delta)
	if detached:
		_swing_piece(delta)
	_send_fold()


## Bant koptu: tüyler arkasında.
func _strip_off() -> void:
	_remember_once()
	sounded.emit("bant")
	if not _praise() and wax.missed > 0:
		hint.emit("daha hızlı çekersen tüy kalmaz")


func undo() -> void:
	_step(_undo, _redo)


func redo() -> void:
	_step(_redo, _undo)


# ------------------------------------------------------------ soyma

func _grab_mask(p: Vector2) -> bool:
	if mask.is_empty():
		hint.emit("soyulacak maske yok")
		return false
	if mask.kind == MaskLayer.Kind.CLAY:
		hint.emit("kil soyulmaz, süngerle sil")
		return false
	if fold_dir != Vector2.ZERO:
		# Yarım kalan parçayı ucundan yeniden tut
		if p.distance_to(_pull) > GRAB_REACH * 1.8:
			hint.emit("kalkan ucundan tut")
			return false
		_pull_offset = _pull - p
		sounded.emit("tut")
		return true
	var edge := mask.nearest_edge(p, GRAB_REACH)
	if edge == Vector2.INF:
		hint.emit("maskeyi kenarından tut")
		return false
	if mask.dry_fraction() < READY:
		_tug = 0.12
		hint.emit("henüz kurumadı")
		return false
	_remember()
	_grab = edge
	_pull = edge
	_pull_offset = edge - p
	sounded.emit("tut")
	return true


func _pull_to(target: Vector2) -> void:
	if detached:
		return
	_pull = target
	var way := _pull - _grab
	if way.length() < 0.015:
		_reset_fold(false)
		return
	fold_dir = way.normalized()
	# Uç işaretçide kalır; jöle uzadığı için kat çizgisi geriden gelir
	fold_point = _grab + way / (1.0 + _stretch)
	lifted = mask.lifted_fraction(fold_point, fold_dir)
	if lifted >= DETACH:
		_detach()


## Jölenin esnemesi: çekerken uzar, bırakınca geri yaylanır, kopunca titrer.
func _bounce(delta: float) -> void:
	var h := minf(delta, 0.03)
	var goal := 1.0
	if mask.kind == MaskLayer.Kind.JELLY and tool == Tool.PEEL and _pressed and not detached:
		goal += JELLY_STRETCH * clampf(_pull.distance_to(_grab) / 0.7, 0.0, 1.0)
	_stretch_speed += ((goal - _stretch) * 260.0 - _stretch_speed * 13.0) * h
	_stretch = clampf(_stretch + _stretch_speed * h, 0.7, 1.0 + JELLY_STRETCH * 1.3)
	_wobble_speed += (-_wobble * 190.0 - _wobble_speed * 6.5) * h
	_wobble = clampf(_wobble + _wobble_speed * h, -0.3, 0.4)
	if mask.kind != MaskLayer.Kind.JELLY:
		_stretch = 1.0
		_stretch_speed = 0.0
		_wobble = 0.0
	if fold_dir == Vector2.ZERO or detached:
		return
	if _pressed and tool == Tool.PEEL:
		if absf(goal - _stretch) > 0.004:
			_pull_to(_pull)
	else:
		_pull = fold_point + fold_dir * (fold_point - _grab).dot(fold_dir) * _stretch


func _detach() -> void:
	detached = true
	sounded.emit("kopma_jole" if mask.kind == MaskLayer.Kind.JELLY else "kopma")
	_found = pores.under(mask)
	var middle := mask.center()
	_wobble = (_stretch - 1.0) * 0.7
	_piece_at = middle - (1.0 + _stretch) * (middle - fold_point).dot(fold_dir) * fold_dir
	_piece_offset = _piece_at - _pull
	_piece_angle = wrapf(2.0 * fold_dir.angle(), -PI, PI)
	_peel_material.set_shader_parameter("piece_from", middle)
	_peel_material.set_shader_parameter("fade", 1.0)
	var tween := create_tween()
	tween.tween_method(_set_residue, 1.0, 0.0, 0.7).set_delay(0.25)


func _swing_piece(delta: float) -> void:
	if busy:
		return
	var t := 1.0 - exp(-7.0 * delta)
	var hold := _pointer + _pull_offset
	_piece_offset = _piece_offset.lerp(Vector2(-0.10, -0.30), t)
	var before := _piece_at
	_piece_at = _piece_at.lerp(hold + _piece_offset, 1.0 - exp(-16.0 * delta))
	if mask.kind == MaskLayer.Kind.JELLY:
		_wobble_speed += (before.y - _piece_at.y) * 9.0   # Sallandıkça jöle uzayıp kısalır
	var sway := clampf((before.x - _piece_at.x) / delta * 0.10, -0.5, 0.5)
	_piece_angle = lerp_angle(_piece_angle, 0.25 + sway, t)
	_pull = hold


func _drop_piece() -> void:
	busy = true
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_piece_at", _piece_at + Vector2(0.05, -1.5), 0.55) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "_piece_angle", _piece_angle + 0.5, 0.55)
	tween.tween_method(func(v: float) -> void: _peel_material.set_shader_parameter("fade", v), 1.0, 0.0, 0.2).set_delay(0.38)
	tween.chain().tween_callback(_finish_peel)


func _finish_peel() -> void:
	var piece := PeeledPiece.new(mask, _found, pores.texture)
	pores.clean(_found)
	done.peel += 1
	_peel_material.set_shader_parameter("pore_map", pores.texture)
	mask.clear()
	mask.upload()
	_reset_fold()
	busy = false
	select(Tool.NONE)
	_undo.clear()
	_redo.clear()
	history_changed.emit(false, false)
	peeled.emit(piece)


func _reset_fold(drop_grab := true) -> void:
	fold_dir = Vector2.ZERO
	fold_point = Vector2.ZERO
	lifted = 0.0
	if drop_grab:
		detached = false
		_grab = Vector2.INF
		_set_residue(0.0)
	_send_fold()


func _set_residue(v: float) -> void:
	character.face_material.set_shader_parameter("residue", v)


func _send_fold() -> void:
	var fold := Vector4(fold_point.x, fold_point.y, fold_dir.x, fold_dir.y)
	for material: ShaderMaterial in [character.face_material, _peel_material]:
		material.set_shader_parameter("fold", fold)
		material.set_shader_parameter("detached", detached)
		material.set_shader_parameter("jelly", mask.kind == MaskLayer.Kind.JELLY)
	character.face_material.set_shader_parameter("clay", mask.kind == MaskLayer.Kind.CLAY)
	_peel_material.set_shader_parameter("stretch", _stretch)
	_peel_material.set_shader_parameter("piece_scale", Vector2(1.0 - _wobble * 0.5, 1.0 + _wobble))
	if fold_dir != Vector2.ZERO and not detached:
		_set_residue(1.0)
	_peel_material.set_shader_parameter("piece_at", _piece_at)
	_peel_material.set_shader_parameter("piece_angle", _piece_angle)
	peel_quad.visible = detached or fold_dir != Vector2.ZERO


# ------------------------------------------------------------ serum

func _can_drop(p: Vector2) -> bool:
	if mask.thickness_at(p) >= MaskLayer.EDGE:
		hint.emit(_clear_first())
		return false
	if not mask.allows(p):
		hint.emit("serumu cilde damlat")
		return false
	if drops.count() >= SerumDrops.MAX:
		hint.emit("ciltte yeterince serum var")
		return false
	return true


# ------------------------------------------------------------ alet görünümü

func _fan_speed(delta: float) -> float:
	var v := _pointer.distance_to(_last) / delta
	_last = _pointer
	return v


func _move_tool(delta: float) -> void:
	var before := _shown
	var goal := _pointer
	if tool == Tool.PEEL and _pressed:
		goal = _pull
	elif tool == Tool.EXTRACT and _pressed and blemishes.held >= 0:
		goal = blemishes.at[blemishes.held]
	_shown = _shown.lerp(goal, 1.0 - exp(-38.0 * delta))
	var v := (_shown - before) / delta
	_tilt = lerpf(_tilt, clampf(-v.x * 0.07, -0.35, 0.35), 1.0 - exp(-14.0 * delta))
	var at := Vector3(_shown.x, _shown.y, TOOL_Z)
	if _tug > 0.0:
		at += Vector3(sin(_tug * 160.0), 0.0, 0.0) * _tug * 0.06
	for node: Node3D in [spatula, jelly_spatula, clay_brush, sponge, comb_brush, picker, eye_pad, wax_stick, pencil, fan, tweezers, dropper, extractor]:
		if node.visible:
			node.position = at
			node.rotation = Vector3(0.0, _tilt * 0.8, PI / 4.0 + _tilt * 0.35)
	makeup.place(at, _tilt, tool)
	hair.place(at, _tilt, tool, _pressed, delta)
	thread.advance(delta, _shown, _shown.distance_to(before), _pressed)
	if tool == Tool.PAD:
		eye_pad.rotation = Vector3.ZERO
	if scissors.visible:
		# Ağız kaşın eğimine uyar; sap dışarıda, çizginin üstünde yukarı, altında aşağı durur
		var side := 1.0 if _shown.x >= 0.0 else -1.0
		var e := Brows.edges(_shown.x)
		var lean := Brows.slope(_shown.x) + 0.16 * signf(_shown.y - (e.x + e.y) * 0.5)
		var goal_turn := atan2(cos(lean) * side, -sin(lean))
		scissors.position = at
		scissors.rotation.z = lerp_angle(scissors.rotation.z, goal_turn, 1.0 - exp(-12.0 * delta))
		_bite = move_toward(_bite, 0.0, delta * 7.0)
		for i in 2:
			_blades[i].rotation.z = (OPEN if i else -OPEN) * (1.0 - smoothstep(0.0, 0.7, _bite))
	# Basınca sünger yayılır
	_squash = lerpf(_squash, 1.0 if tool == Tool.SPONGE and _pressed else 0.0, 1.0 - exp(-16.0 * delta))
	sponge.scale = Vector3(1.0 + 0.09 * _squash, 1.0 + 0.05 * _squash, 1.0 - 0.3 * _squash)
	# Basınca lastik sıkılır, bırakınca geri şişer
	var squeeze := lerpf(_bulb.scale.x, 0.72 if tool == Tool.SERUM and _pressed else 1.0, 1.0 - exp(-14.0 * delta))
	_bulb.scale = Vector3(squeeze, 1.0, 1.0)
	_roll(before, delta)


## Rulo: sapı gidiş yönüne döner, taş yuvarlanır, cilt altında çöker, değen damla emilir.
func _roll(from: Vector2, delta: float) -> void:
	var active := tool == Tool.ROLLER
	if not active and _dent == 0.0:
		return
	var way := _shown - from
	if active and way.length() > 0.0005:
		var turn := wrapf(atan2(way.x, -way.y) - PI / 4.0, -PI / 2.0, PI / 2.0)
		_roll_angle = lerp_angle(_roll_angle, PI / 4.0 + clampf(turn, -0.95, 0.95), 1.0 - exp(-9.0 * way.length()))
	var axis := Vector2.from_angle(_roll_angle)
	var touching := active and _pressed and mask.allows(_shown) and mask.thickness_at(_shown) < MaskLayer.EDGE
	if touching:
		_spin += way.dot(Vector2(axis.y, -axis.x)) / STONE_RADIUS
		var steps := maxi(1, ceili(way.length() / 0.035))
		for k in range(1, steps + 1):
			var at := from.lerp(_shown, float(k) / steps)
			var taken := drops.absorb(at, axis, STONE)
			if taken > 0.0:
				if not _before.is_empty():
					_remember(_before)
					_before = {}
				done.serum = 1
				sounded.emit("emilme")
				_serum_left = minf(_serum_left + taken * SERUM_REACH, 3.0)
			if _serum_left > 0.0:
				moisture.spread(at, axis, STONE, clampf(_serum_left / 0.4, 0.35, 1.0))
				blemishes.calm(at, 0.15, way.length() / steps * 1.6)
				_serum_left = maxf(_serum_left - way.length() / steps, 0.0)
	_dent = lerpf(_dent, 1.0 if touching else 0.0, 1.0 - exp(-(16.0 if touching else 7.0) * delta))
	if _dent < 0.003:
		_dent = 0.0
	character.face_material.set_shader_parameter("roller", Vector4(_shown.x, _shown.y, _roll_angle, _dent))
	roller.position = Vector3(_shown.x, _shown.y, TOOL_Z)
	roller.rotation = Vector3(0.0, 0.0, _roll_angle)
	_stone.rotation.x = wrapf(_spin, -PI, PI)


# ------------------------------------------------------------ geri alma

func _remember(state := {}) -> void:
	_undo.append(state if not state.is_empty() else _state())
	if _undo.size() > HISTORY:
		_undo.pop_front()
	_redo.clear()
	_recorded = true
	history_changed.emit(true, false)


func _state() -> Dictionary:
	return {"mask": mask.snapshot(), "drops": drops.snapshot(), "moisture": moisture.snapshot(), "done": done.duplicate(), "blemishes": blemishes.snapshot(),
			"brows": brows.snapshot(), "lashes": lashes.snapshot(), "wax": wax.snapshot(), "line": line.snapshot(), "makeup": makeup.snapshot(), "hair": hair.snapshot()}


func _step(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if busy or _pressed or from.is_empty():
		return
	to.append(_state())
	var state: Dictionary = from.pop_back()
	mask.restore(state.mask)
	drops.restore(state.drops)
	moisture.restore(state.moisture)
	blemishes.restore(state.blemishes)
	done = state.done.duplicate()
	brows.restore(state.brows)
	lashes.restore(state.lashes)
	wax.restore(state.wax)
	makeup.restore(state.makeup)
	hair.restore(state.hair)
	turn.refresh()
	hair.set_open(section == Section.HAIR or hair.tied)
	if state.line != line.snapshot():
		line.restore(state.line)
		wax.protect(line.free_area())
		options_changed.emit()
	_aim_at = Vector2.INF
	wax.ghost = tool == Tool.STRIP and not wax.laid
	if tool == Tool.LASH:
		load_changed.emit(float(lashes.glue) / Lashes.GLUE_DIP)
	_reset_fold()
	history_changed.emit(not _undo.is_empty(), not _redo.is_empty())


func _set_load(v: float) -> void:
	load_left = maxf(v, 0.0)
	load_changed.emit(load_left / FULL_LOAD)
