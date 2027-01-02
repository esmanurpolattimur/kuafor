class_name Sound
extends Node
## Oyunun sesi: harekete bağlı sürekli sesler, tek seferlik sesler ve ortam sesi.
## Sesler audio/build_sounds.py ile üretilir.

signal played(name: String)

const LOOPS: PackedStringArray = ["surme", "firca", "yelpaze", "soyma", "sunger", "rulo", "kalem", "hava", "tarama"]
const SHOTS: PackedStringArray = ["batir", "damla", "emilme", "tut", "kopma", "kopma_jole", "tepsi", "temiz", "tik", "bitis", "cek", "yapis", "ped", "bant", "makas", "lastik", "patla", "pit"]
const VOICES := 8                 ## Aynı anda çalabilen tek seferlik ses
const FULL_SPEED := 1.8           ## Sesin tam açıldığı işaretçi hızı (birim/sn)
const PEEL_FULL := 0.9            ## Sesin tam açıldığı soyma hızı (maske oranı/sn)
const RISE := 22.0
const FALL := 11.0

var gains: Dictionary[String, float] = {}     ## Sürekli seslerin o anki düzeyi, 0..1

var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _shots: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _ambience: AudioStreamPlayer
var _care: Treatment
var _last := Vector2.ZERO
var _last_lifted := 0.0
var _speed := 0.0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Efekt", "Ortam"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()      # Sesler üst üste binince patlamasın
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _ready() -> void:
	for name_ in LOOPS:
		_loops[name_] = _player(_looped(name_), "Efekt")
		gains[name_] = 0.0
	for name_ in SHOTS:
		_shots[name_] = load("res://assets/sounds/%s.wav" % name_)
	for i in VOICES:
		_voices.append(_player(null, "Efekt"))
	_ambience = _player(_looped("ortam"), "Ortam")
	_ambience.volume_linear = 0.0
	_ambience.play()
	create_tween().tween_property(_ambience, "volume_linear", 1.0, 3.0)


## Yeni stüdyoya geçer; eskisinin bağlantıları kendisiyle birlikte silinir.
func follow(care: Treatment, tray: Inspection) -> void:
	_care = care
	_last = care.pointer()
	_last_lifted = 0.0
	care.sounded.connect(play)
	tray.opened.connect(play.bind("tepsi"))


func play(name_: String) -> void:
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _shots[name_]
	voice.pitch_scale = 1.0 if name_ in ["bitis", "temiz"] else randf_range(0.94, 1.06)
	voice.play()
	played.emit(name_)


## Her şeyi kısa sürede kısıp durdurur; oyun kapanmadan önce çağrılır.
func hush() -> void:
	set_process(false)
	var players: Array[AudioStreamPlayer] = [_ambience]
	players.append_array(_voices)
	players.append_array(_loops.values())
	var tween := create_tween().set_parallel()
	for p: AudioStreamPlayer in players:
		tween.tween_property(p, "volume_linear", 0.0, 0.12)
	await tween.finished
	for p: AudioStreamPlayer in players:
		p.stop()
	await get_tree().create_timer(0.08).timeout


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var active := ""
	var amount := 0.0
	if is_instance_valid(_care) and not get_tree().paused:
		var at := _care.pointer()
		_speed = lerpf(_speed, at.distance_to(_last) / delta, 1.0 - exp(-18.0 * delta))
		_last = at
		var peel := absf(_care.lifted - _last_lifted) / delta
		_last_lifted = _care.lifted
		active = _care.motion_sound()
		amount = pow(clampf(_speed / FULL_SPEED, 0.0, 1.0), 0.7)
		if active == "soyma":
			amount = pow(clampf(peel / PEEL_FULL, 0.0, 1.0), 0.5)
		elif active == "hava":
			amount = 1.0                      # Şekillendirici dururken de üfler
	for name_ in LOOPS:
		var goal := amount if name_ == active else 0.0
		var g := lerpf(gains[name_], goal, 1.0 - exp(-(RISE if goal > gains[name_] else FALL) * delta))
		gains[name_] = g if g > 0.002 else 0.0
		var player := _loops[name_]
		if gains[name_] == 0.0:
			if player.playing:
				player.stop()
			continue
		if not player.playing:
			player.play(randf() * 2.5)
		player.volume_linear = g
		player.pitch_scale = 0.88 + 0.24 * g


func _player(stream: AudioStream, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	add_child(p)
	return p


func _looped(name_: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://assets/sounds/%s.wav" % name_)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


## Bütün düğmeler aynı tık sesini verir; maske kabının kendi sesi var.
func _on_node_added(node: Node) -> void:
	if node is Button and not node.pressed.is_connected(play.bind("tik")):      # Yeri değişen düğme yeniden eklenir
		node.pressed.connect(play.bind("tik"))
