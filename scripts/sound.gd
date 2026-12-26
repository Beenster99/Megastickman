extends Node
## Music and sound effects. Autoloaded as Sound.

const VOICES := 48
const TITLES := {
	"doors_open": "Doors Open",
	"strobe": "Strobe",
	"laser_floor": "Laser Floor",
	"basement": "Basement",
	"hands_up": "Hands Up",
	"big_room": "Big Room",
}

## Sounds that make the music dip, and by how many decibels.
const DUCKS := {"pistol": 3.0, "uzi": 2.5, "rifle": 3.0, "minigun": 3.5, "boom": 9.0, "bigko": 6.0, "sniper": 7.0, "shotgun": 6.0, "rail": 5.0, "slam": 4.0, "revolver": 5.0, "wave": 5.0, "blackhole": 5.0}

var track := ""
var _place := ""
var _to_load: Array[String] = []
var _last_take := {}
var _streams := {}
var _voices: Array[AudioStreamPlayer2D] = []
var _ambience: AudioStreamPlayer
var _duck := 0.0
var _reverb: AudioEffectReverb
var _next := 0
var _last_played := {}
var _music: AudioStreamPlayer
var _announcer: AudioStreamPlayer
var _low_pass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		# Flat 2D players, only to place a sound to the left or the right.
		var v := AudioStreamPlayer2D.new()
		v.bus = &"Sfx"
		v.max_distance = 100000.0
		v.attenuation = 0.0001
		v.panning_strength = 1.3
		add_child(v)
		_voices.append(v)
	_announcer = AudioStreamPlayer.new()
	_announcer.bus = &"Sfx"
	_announcer.volume_db = 3.0
	add_child(_announcer)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = &"Sfx"
	add_child(_ambience)
	_reverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Sfx"), 0)
	for f in ResourceLoader.list_directory("res://audio/sfx"):
		if f.ends_with("_1.wav"):
			_to_load.append(f.trim_suffix("_1.wav"))
	_low_pass = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Music"), 0)


func _process(dt: float) -> void:
	# Load a few sounds each frame from the start, so none has to load mid-fight.
	if not _to_load.is_empty():
		for i in 2:
			if not _to_load.is_empty():
				_takes(_to_load.pop_back())
	# Slow motion and pausing muffle the music.
	var slow := Engine.time_scale < Fx.pace * 0.6 or get_tree().paused
	_low_pass.cutoff_hz = lerpf(_low_pass.cutoff_hz, 700.0 if slow else 20000.0, 0.12)
	# Big bangs push the music down for a moment.
	_duck = move_toward(_duck, 0.0, dt / maxf(0.05, Engine.time_scale) * 14.0)
	_music.volume_db = -_duck


## All takes of a sound: "punch_1", "punch_2" and so on, or just "vo_ko".
func _takes(id: String) -> Array:
	if not _streams.has(id):
		var list := []
		var n := 1
		while ResourceLoader.exists("res://audio/sfx/%s_%d.wav" % [id, n]):
			list.append(load("res://audio/sfx/%s_%d.wav" % [id, n]))
			n += 1
		if list.is_empty():
			list.append(load("res://audio/sfx/%s.wav" % id))
		_streams[id] = list
	return _streams[id]


## Plays one take of a sound. "x" is where in the arena it comes from.
func play(id: String, volume_db := 0.0, pitch_jitter := 0.06, pitch := 1.0, x := 0.0) -> void:
	# The same sound twice within 30 ms only gets louder, so skip it.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -1000)) < 30:
		return
	_last_played[id] = now
	if not id.begins_with("ui_"):
		Net.share(["play", id, volume_db, pitch_jitter, pitch, x])
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	var takes := _takes(id)
	var stream: AudioStream = takes.pick_random()
	if takes.size() > 1 and stream == _last_take.get(id):
		stream = takes[(takes.find(stream) + 1) % takes.size()]
	_last_take[id] = stream
	v.stream = stream
	v.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(clampf(x, -20.0, 20.0) * 34.0, 0)
	v.volume_db = volume_db
	# Everything goes deep in slow motion.
	if Engine.time_scale < Fx.pace * 0.5 and not id.begins_with("ui_"):
		pitch *= 0.62
	v.pitch_scale = pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	v.play()
	if DUCKS.has(id):
		_duck = maxf(_duck, DUCKS[id])


## The background noise of a place, and how much it echoes.
func ambience(id: String, echo := 0.06) -> void:
	_reverb.wet = echo
	if id == _place:
		return
	_place = id
	var path := "res://audio/ambience/%s.ogg" % id
	if not ResourceLoader.exists(path):
		_ambience.stop()
		return
	var s: AudioStreamOggVorbis = load(path)
	s.loop = true
	_ambience.stream = s
	_ambience.volume_db = -5.0
	_ambience.play()


func say(id: String) -> void:
	Net.share(["say", id])
	_announcer.stream = _takes("vo_" + id).pick_random()
	_announcer.play()


func music(id: String) -> void:
	if id == track:
		return
	track = id
	var s: AudioStreamOggVorbis = load("res://audio/music/%s.ogg" % id)
	s.loop = true
	_music.stream = s
	_music.play()
