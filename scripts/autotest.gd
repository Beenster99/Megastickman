extends Node
## Plays the game by itself for testing. Example:
##   godot --path . -- --autotest --mode=versus --bots=4 --seconds=60 --shots=/tmp/shots
##
## Prints one summary line per second of game time, and fails loudly on limbs
## that explode, fly apart or turn into NaN.

var main: Node
var opt := {"mode": "versus", "bots": "4", "seconds": "30", "shots": "", "every": "1.0", "arena": "", "skill": "0.6",
	"wave": "0", "screen": "hud", "weapon": "", "seed": "1", "show": "", "coop": "survival"}
var _t := 0.0
var _round := 1
var _seen_hits := 0
var _quiet := 0.0
var _round_len := 0.0
var _lengths: Array[float] = []
var _next_shot := 0.0
var _shot_no := 0
var _worst := 0.0
var _wave := 0
var _packer := Replica.new()
var _picture := 0
var _most := 0
var _story := {}
var _wave_at := 0.0
var stats := {"deaths": 0, "falls": 0, "hits": 0, "rounds": 0, "verdicts": {}}
## How often the level itself did something, by name.
var used := {}
var _seen := {}


func _ready() -> void:
	main = get_parent()
	process_priority = 100
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			var kv := a.trim_prefix("--").split("=")
			opt[kv[0]] = kv[1]
	if opt.has("flow"):
		set_physics_process(false)
		set_process(false)
		add_child(load("res://scripts/flowtest.gd").new())
		return
	if opt.has("levels"):
		Fight.skip_countdown = true
		set_physics_process(false)
		set_process(false)
		add_child(load("res://scripts/leveltest.gd").new())
		return
	if opt.has("pronetest"):
		Fight.skip_countdown = true
		set_physics_process(false)
		set_process(false)
		add_child(load("res://scripts/pronetest.gd").new())
		return
	if opt.has("cooptest"):
		Fight.skip_countdown = true
		set_physics_process(false)
		set_process(false)
		add_child(load("res://scripts/cooptest.gd").new())
		return
	Fight.skip_countdown = not opt.has("countdown")
	seed(int(opt.seed))
	if opt.has("candidates"):
		set_physics_process(false)
		var span: String = opt.candidates
		load("res://tools/pick_levels.gd").list(int(span.get_slice("-", 0)), int(span.get_slice("-", 1)), int(opt.get("each", "12")))
		get_tree().quit()
		return
	if opt.has("tour"):
		set_physics_process(false)
		set_process(false)
		var test: Node = load("res://scripts/leveltour.gd").new()
		test.main = main
		test.opt = opt
		add_child(test)
		return
	var roster: Array = main._bots(int(opt.bots))
	for r: Dictionary in roster:
		r.skill = float(opt.skill)
	# "--humans=2" gives the first two fighters to the keyboard, to see what players see.
	for i in int(opt.get("humans", "0")):
		roster[i].device = [HumanBrain.MOUSE, HumanBrain.ARROWS][i]
	if opt.arena != "":
		for id: String in Arena.ARENAS.keys():
			if id != opt.arena:
				_hide_arena(id)
	# "--level=37" starts at that numbered level, and "--from=wild" takes others.
	main.settings.next_level = int(opt.get("level", "1"))
	main.settings.levels = opt.get("from", "numbered")
	main.start_fight(opt.mode, roster, 99, opt.coop)
	if opt.wave != "0":
		main.fight.wave = int(opt.wave) - 1
	main.ui.open(opt.screen)
	if opt.screen == "lobby":
		main.ui._open_lobby(opt.mode if opt.mode != "demo" else "versus")
		main.ui._join(HumanBrain.MOUSE)
	if opt.has("mute"):
		AudioServer.set_bus_mute(AudioServer.get_bus_index(opt.mute), true)
	if opt.has("gallery"):
		_gallery()
	if opt.show != "":
		_stage_show()
	if opt.has("empty"):
		# Nobody about, to look at the place itself.
		main.ui.visible = false
	if opt.has("fov"):
		main.fight.camera.fov = float(opt.fov)
	if opt.shots != "":
		DirAccess.make_dir_recursive_absolute(opt.shots)


var _only := ""


## Presses a fixed script of buttons, to film one move against a dummy.
class Puppet:
	var script_of := []
	var t := 0.0

	func think(f: Fighter, c: Ctl, dt: float) -> void:
		if not f.match_node.live:
			return
		t += dt
		for s: Array in script_of:
			if t >= s[0] and t < s[1]:
				for k: String in s[2]:
					c.set(k, s[2][k])
			if absf(t - s[0]) < dt * 0.6 and s.size() > 3:
				c.set(s[3], true)


const SHOWS := {
	"combo": [[0.3, 0.31, {}, "punch"], [0.5, 0.51, {}, "punch"], [0.72, 0.73, {}, "punch"]],
	"roundhouse": [[0.3, 0.31, {}, "kick"]],
	"headkick": [[0.3, 0.32, {"move": Vector2(0, 1)}, "kick"]],
	"sweep": [[0.3, 0.32, {"move": Vector2(0, -1)}, "kick"]],
	"teep": [[0.0, 0.5, {"move": Vector2(1, 0)}], [0.4, 0.41, {"move": Vector2(1, 0)}, "kick"]],
	"dropkick": [[0.0, 0.8, {"move": Vector2(1, 0), "jump_held": true}], [0.1, 0.11, {}, "jump"], [0.32, 0.33, {}, "kick"]],
	"superman": [[0.0, 0.8, {"move": Vector2(1, 0), "jump_held": true}], [0.1, 0.11, {}, "jump"], [0.3, 0.31, {}, "punch"]],
	"stomp": [[0.0, 0.45, {"move": Vector2(0.62, 0), "jump_held": true}], [0.1, 0.11, {}, "jump"], [0.45, 0.47, {"move": Vector2(0, -1)}, "kick"]],
	"throw": [[0.3, 0.31, {}, "grab"], [0.7, 0.71, {}, "punch"], [1.0, 1.01, {}, "punch"], [1.3, 1.32, {"move": Vector2(1, 0.3)}, "kick"]],
	"suplex": [[0.3, 0.31, {}, "grab"], [0.8, 0.82, {"move": Vector2(-1, 0.2)}, "kick"]],
	"swing": [[0.4, 0.41, {}, "punch"]],
	"shoot": [[0.3, 2.0, {"punch_held": true}, "punch"], [1.0, 1.01, {}, "punch"], [1.6, 1.61, {}, "punch"]],
	"flip": [[0.0, 1.0, {"move": Vector2(-1, 0), "jump_held": true}], [0.1, 0.11, {}, "jump"], [0.5, 0.51, {}, "jump"]],
	"roll": [[0.2, 0.7, {"block": true}], [0.4, 0.6, {"block": true, "move": Vector2(-1, 0)}]],
	"run": [[0.0, 3.0, {"move": Vector2(-1, 0)}]],
	"dead": [],
	"prone": [[0.3, 1.2, {"move": Vector2(0, -1)}], [1.2, 2.6, {"move": Vector2(1, -1)}], [2.6, 3.4, {"move": Vector2(0, -1), "punch_held": true}, "punch"]],
	"slide": [[0.0, 0.7, {"move": Vector2(1, 0)}], [0.7, 2.0, {"move": Vector2(0, -1)}]],
	"clamber": [[0.0, 0.3, {}], [0.1, 0.11, {}, "jump"], [0.1, 2.0, {"jump_held": true, "move": Vector2(1, 0)}]],
	"underside": [[0.1, 0.11, {}, "jump"], [0.1, 0.5, {"jump_held": true}], [0.3, 2.0, {"move": Vector2(0, 1)}]],
	"rope": [[0.1, 0.11, {"move": Vector2(1, 0)}, "jump"], [0.0, 0.9, {"jump_held": true, "move": Vector2(1, 0)}], [0.9, 1.5, {"move": Vector2(-1, 0)}], [1.5, 2.3, {"move": Vector2(1, 0)}], [2.3, 3.1, {"move": Vector2(-1, 0)}],
		[3.1, 4.0, {"move": Vector2(1, 0)}], [3.75, 3.76, {"move": Vector2(1, 0)}, "jump"]],
}


## Every weapon side by side, to look at.
func _gallery() -> void:
	main.ui.visible = false
	var i := 0
	for id: String in Weapons.DEFS:
		var m := Weapons.model(id)
		m.process_mode = Node.PROCESS_MODE_DISABLED
		main.fight.camera.add_child(m)
		m.position = Vector3((i % 5 - 2) * 1.75 - 0.4, 1.7 - (i / 5) * 1.15, -9.5)
		i += 1


func _stage_show() -> void:
	var fight: Fight = main.fight
	fight._clear_fighters()
	var where: String = opt.arena if opt.arena != "" else "dojo"
	fight.build_arena(where)
	fight._bag = [where]
	for b in get_tree().get_nodes_in_group("props"):
		b.queue_free()
	fight.spawn_players()
	fight.live = true
	_only = ""
	var far: float = {"teep": 4.2, "dropkick": 5.0, "superman": 4.2, "stomp": 2.4, "shoot": 5.0}.get(opt.show, 1.15)
	for i in 2:
		var f := fight.players[i]
		f.mover.global_position = Vector3(-far * 0.5 if i == 0 else far * 0.5, 7.42 if opt.has("fov") else 0.02, 0)
		f.face = 1.0 if i == 0 else -1.0
		var p := Puppet.new()
		if i == 0:
			p.script_of = SHOWS[opt.show]
		f.brain = p
		if i == 0 and opt.has("at"):
			var at: PackedStringArray = opt.at.split(",")
			f.mover.global_position = Vector3(float(at[0]), float(at[1]), 0)
			f.face = 1.0
		f._snap_to_pose()


func _hide_arena(_id: String) -> void:
	_only = opt.arena


func _physics_process(dt: float) -> void:
	_t += dt
	var fight: Fight = main.fight
	if _only != "":
		fight._bag = [_only]
		if fight.arena.id != _only and _t < 0.1:
			fight._clear_fighters()
			fight.build_arena(_only)
			fight.spawn_players()
	if opt.show != "":
		fight._drop_wait = 9.0
	if opt.has("finish") and _t > float(opt.finish) and fight.live:
		# Everyone but the first fighter goes down, to see how a round ends.
		for f in fight.players.slice(1):
			f.ragdoll(Vector2(9, 9), f.center())
			f.die(fight.players[0])
	for f in fight.fighters:
		if not f.died.is_connected(_on_died):
			f.died.connect(_on_died)
			f.hurt.connect(func(_v: Fighter, _a: float) -> void: stats.hits += 1)
		if opt.has("hardy") and f.team == 0 and f.alive():
			f.hp = f.max_hp  # to see the later stages of a co-op mode
		if opt.weapon != "" and f.weapon == "" and f.alive() and not f.is_down() and f.team == 0:
			f.equip(opt.weapon)
		for i in range(1, 10):
			var a := f.limbs[i]
			if not a.global_position.is_finite():
				push_error("NaN limb")
				get_tree().quit(1)
				return
			var stretch := a.global_position.distance_to(f.limbs[Fighter.PARENTS[i]].global_position) / f.size
			if stretch > _worst:
				_worst = stretch
				if stretch > 1.2:
					print("STRETCH %.2f limb %d state %d t %.2f" % [stretch, i, f.state, _t])
	if opt.has("immortal"):
		for f in fight.players:
			f.hp = f.max_hp
	if opt.has("foes") and fight.live and fight.rules:
		# A steady crowd, for timing.
		fight.rules._to_spawn.clear()
		if fight.standing(false) < int(opt.foes):
			fight.spawn_enemy(["thug", "ninja", "gunner", "bruiser"].pick_random(), 5)
	if opt.has("verbose"):
		# The last places each fighter stood, and what it was doing.
		for f in fight.fighters:
			var now := "%s(%.0f,%.0f)" % [["free", "attack", "stun", "ragdoll", "hold", "held", "dodge", "dead", "hang", "clamber", "swing"][f.state] + ("" if f.on_floor else "^"), f.center().x, f.center().y]
			var past: Array = _story.get_or_add(f, [])
			if past.is_empty() or past[-1].get_slice("(", 0) != now.get_slice("(", 0):
				past.append(now)
				if past.size() > 9:
					past.pop_front()
	if fight.wave != _wave:
		print("WAVE %d after %.1f s" % [fight.wave, _t - _wave_at])
		_wave = fight.wave
		_wave_at = _t
	_watch_level(fight.arena)
	if opt.has("empty"):
		fight._drop_wait = 9.0
		for f in fight.fighters:
			f.visible = false
			f.invincible = 1.0
			f.brain = null
	if opt.has("flip") and absf(_t - float(opt.flip)) < dt * 0.6:
		# Throw every switch, to see the other half of the level.
		for called: String in fight.arena.groups:
			for w in fight.arena.switches:
				if w.group == called:
					fight.arena.hit_switch(w.at + Vector3(0, 0.8, 0), 0.3)
					break
	if fight.round_no != _round:
		_round = fight.round_no
		_lengths.append(snappedf(_round_len, 0.1))
	_round_len = fight.round_time
	if fight.arena and Engine.get_physics_frames() % 30 == 0:
		_picture = maxi(_picture, _packer.pack(fight, 1, 0.0).size())
		_most = maxi(_most, fight.standing(false))
	if fmod(_t, 5.0) < dt:
		print("t=%.0f %s round=%d wave=%d alive=%d stats=%s stretch=%.2f fps=%d phys=%.2fms nodes=%d draws=%d" % [_t, fight.arena.id, fight.round_no, fight.wave,
			fight.fighters.filter(func(f: Fighter) -> bool: return f.alive()).size(), stats, _worst, Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if stats.hits != _seen_hits or not fight.live:
		_seen_hits = stats.hits
		_quiet = 0.0
	_quiet += dt
	if (opt.has("trace") or (_quiet > 12.0 and _quiet < 14.0)) and fmod(_t, 0.25) < dt:
		for f in fight.fighters:
			if f.alive():
				print("    %.2f %s st=%d (%.1f, %.1f) v=(%.1f, %.1f) hp=%d floor=%s move=%s %s" % [_t, f.title, f.state, f.center().x, f.center().y - 0.95,
					f.velocity().x, f.velocity().y, f.hp, f.on_floor, f.ctl.move, f.weapon])
	if _t > float(opt.seconds):
		print("LEVEL ", fight.arena.id, " ", used)
		print("DONE ", stats, " rounds ", _lengths, " coop ", opt.coop, " ", main.fight.hud_left, " over ", main.fight.over, " wave ", main.fight.wave, " score ", main.fight.score, " most foes ", _most, " biggest picture ", _picture, " bytes")
		get_tree().quit()


func _count(what: String) -> void:
	used[what] = used.get(what, 0) + 1


## Counts breaks, switch throws and rope rides, whoever caused them.
func _watch_level(arena: Arena) -> void:
	if not is_instance_valid(arena):
		return
	var now := {"arena": arena}
	for i in arena.parts.size():
		var part: Dictionary = arena.parts[i]
		now["%s %s" % ["wall" if part.wall else "floor", i]] = part.gone > 0.0
	for called: String in arena.groups:
		now["switch " + called] = arena.groups[called].on
	for i in arena.ropes.size():
		now["rope %d" % i] = not arena.ropes[i].riders.is_empty()
	for f: Fighter in main.fight.fighters:
		now[f] = {Fighter.HANG: "hang", Fighter.CLAMBER: "clamber"}.get(f.state, "")
	if _seen.get("arena") == arena:
		for key: Variant in now:
			if now[key] is bool and now[key] and not _seen.get(key, false):
				_count(key.get_slice(" ", 0))
			elif now[key] is String and now[key] != "" and _seen.get(key, "") != now[key]:
				_count(now[key])
	_seen = now


func _process(_dt: float) -> void:
	if opt.has("follow") and not main.fight.players.is_empty():
		var c: Vector3 = main.fight.players[0].center()
		main.fight.camera.position = Vector3(c.x, c.y, 40)
	if opt.shots != "" and _t >= _next_shot:
		_next_shot += float(opt.every)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [opt.shots, _shot_no], 0.9)
		_shot_no += 1


func _on_died(f: Fighter, killer: Fighter) -> void:
	stats.deaths += 1
	if f.center().y < -8.0:
		stats.falls += 1
	if opt.has("verbose"):
		print("  %.1f %s killed by %s at (%.0f, %.0f) %s" % [_t, f.title, killer.title if killer else "nobody", f.center().x, f.center().y, _story.get(f, "")])
