extends Node
## Music and sound effects. Autoloaded as Sound.

const VOICES := 24
const TITLES := {
	"doors_open": "Doors Open",
	"strobe": "Strobe",
	"laser_floor": "Laser Floor",
	"basement": "Basement",
	"hands_up": "Hands Up",
	"big_room": "Big Room",
}

var track := ""
var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played := {}
var _music: AudioStreamPlayer
var _announcer: AudioStreamPlayer
var _low_pass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		v.bus = &"Sfx"
		add_child(v)
		_voices.append(v)
	_announcer = AudioStreamPlayer.new()
	_announcer.bus = &"Sfx"
	_announcer.volume_db = 3.0
	add_child(_announcer)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	_low_pass = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Music"), 0)


func _process(_dt: float) -> void:
	# Slow motion and pausing muffle the music.
	var slow := Engine.time_scale < 0.6 or get_tree().paused
	_low_pass.cutoff_hz = lerpf(_low_pass.cutoff_hz, 700.0 if slow else 20000.0, 0.12)


func _load(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = load("res://audio/sfx/%s.wav" % id)
	return _streams[id]


func play(id: String, volume_db := 0.0, pitch_jitter := 0.08, pitch := 1.0) -> void:
	# The same sound twice within 30 ms only gets louder, so skip it.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -1000)) < 30:
		return
	_last_played[id] = now
	if not id.begins_with("ui_"):
		Net.share(["play", id, volume_db, pitch_jitter, pitch])
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	v.stream = _load(id)
	v.volume_db = volume_db
	v.pitch_scale = pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	v.play()


func say(id: String) -> void:
	Net.share(["say", id])
	_announcer.stream = _load("vo_" + id)
	_announcer.play()


func music(id: String) -> void:
	if id == track:
		return
	track = id
	var s: AudioStreamOggVorbis = load("res://audio/music/%s.ogg" % id)
	s.loop = true
	_music.stream = s
	_music.play()
