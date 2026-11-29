# Звуки и музыка. Пул плееров для эффектов, две дорожки музыки для плавной
# смены темы между комнатами, отдельная громкость музыки и звуков.
class_name Sfx
extends Node

const NAMES := [
	"place_wood", "place_ceramic", "place_glass", "place_metal", "place_soft",
	"place_paper", "place_plastic", "place_plant", "pick", "pop", "box_open",
	"box_fold", "bump", "door_open", "door_close", "wrong", "complete", "blip",
	"squeak", "bounce", "drum", "beep", "bell", "page", "rattle", "chime",
]
const POOL := 8
const FADE := 1.6

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _music_name := ""
var music_volume := 0.7   # 0..1
var sfx_volume := 0.8     # 0..1
var music_muted := false


func _ready() -> void:
	for n in NAMES:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)


func has(name: String) -> bool:
	return _streams.has(name)


func play(name: String, volume_db := 0.0, pitch_var := 0.06, pitch := 1.0) -> void:
	if not _streams.has(name) or sfx_volume <= 0.001:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[name]
	p.volume_db = volume_db + linear_to_db(sfx_volume)
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()


func _music_db() -> float:
	if music_muted or music_volume <= 0.001:
		return -80.0
	return -8.0 + linear_to_db(music_volume)


# Плавно переключает фоновую тему (если она другая).
func play_music(name: String) -> void:
	if name == _music_name:
		return
	_music_name = name
	var old := _music[_active]
	_active = 1 - _active
	var cur := _music[_active]
	var stream: AudioStreamWAV = load("res://assets/sfx/%s.wav" % name)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	cur.stream = stream
	cur.volume_db = -80.0
	cur.play()
	var t := create_tween().set_parallel()
	t.tween_property(cur, "volume_db", _music_db(), FADE)
	if old.playing:
		t.tween_property(old, "volume_db", -80.0, FADE)
		t.chain().tween_callback(old.stop)


func apply_volumes() -> void:
	_music[_active].volume_db = _music_db()


func toggle_music() -> void:
	music_muted = not music_muted
	apply_volumes()
