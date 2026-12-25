extends Node
## One player in an automated online test, driven by net/tests/run_online.py
## through two text files. The whole game runs, menus included:
##   godot --headless --path . -- --net-test --dir=<folder> --name=<name> --introducer=<url> --stun=<host:port>

var main: Node
var dir := ""
var me := ""
var read_to := 0
var clock := 0.0
var trail := []        # what this computer showed, frame by frame: [clock, {fighter: [x, y]}]
var tracing := false
var parts_too := false
var fuzzing := false
var fuzz_wait := 0.0
var down := {}
var pressed_at := 0
var pressed_y := 0.0
var starts := 0
var results := []
var effects := 0


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	dir = args.dir
	me = args.name
	Net.player_name = me
	Net.introducer.base_url = args.introducer
	Net.finder.stun_servers = args.stun.split(",")
	Net.finder.use_upnp = false
	Net.state_changed.connect(func(s: String) -> void:
		starts += int(s == "fight")
		say({"state": s, "code": Net.get_join_code()}))
	Net.join_failed.connect(func(r: String) -> void: say({"failed": r}))
	Net.notice.connect(func(t: String) -> void: say({"notice": t}))
	Net.connection_progress.connect(func(t: String) -> void: say({"progress": t}))
	Net.host_link_changed.connect(func(s: String, t: String) -> void: say({"link": s, "text": t}))
	seed(hash(me))
	main.show_menu()
	say({"up": true})


func say(what: Dictionary) -> void:
	var path := dir.path_join(me + ".out")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify(what))


func _key(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	down[k] = on


func _process(dt: float) -> void:
	dt /= maxf(0.05, Engine.time_scale)
	clock -= dt
	if clock <= 0.0:
		clock = 0.05
		var path := dir.path_join(me + ".in")
		if FileAccess.file_exists(path):
			var lines := FileAccess.get_file_as_string(path).split("\n", false)
			while read_to < lines.size():
				obey(JSON.parse_string(lines[read_to]))
				read_to += 1
	if fuzzing:
		_fuzz(dt)
	if tracing:
		_trace()
	if pressed_at:
		var f := my_fighter()
		if f and f.center().y > pressed_y + 0.12:
			say({"answered_ms": Time.get_ticks_msec() - pressed_at})
			pressed_at = 0
			_key(KEY_SPACE, false)


## Presses this player's keys at random.
func _fuzz(dt: float) -> void:
	fuzz_wait -= dt
	if fuzz_wait > 0.0:
		return
	fuzz_wait = randf_range(0.05, 0.25)
	if main.ui.screen != "hud":
		for k: Key in down:
			_key(k, false)
		return
	var side: Key = [KEY_A, KEY_D].pick_random()
	_key(KEY_A, side == KEY_A)
	_key(KEY_D, side == KEY_D)
	for k: Key in [KEY_SPACE, KEY_J, KEY_K, KEY_L, KEY_E, KEY_W, KEY_S]:
		_key(k, randf() < 0.25)


func _trace() -> void:
	var fight: Fight = main.fight
	if not is_instance_valid(fight) or fight.mode == "demo" or not fight.arena:
		return
	var at := {}
	for f in fight.fighters:
		if not f.limbs.is_empty():
			var p := f.limbs[0].global_position
			at[f.net_id] = [snappedf(p.x, 0.001), snappedf(p.y, 0.001)]
	if parts_too:
		_trace_parts(fight.arena, at)
	var now: float = fight.replica._clock if fight.remote else Net._snap_clock
	trail.append([snappedf(now, 0.0001), fight.epoch, at, Time.get_ticks_msec()])


## Everything in the arena that moves: platforms, ropes, crates, saws and swinging weights.
func _trace_parts(arena: Arena, at: Dictionary) -> void:
	var spots := {}
	for i in arena._movers.size():
		spots["platform %d" % i] = arena._movers[i].body.position
	for i in arena.ropes.size():
		spots["rope %d" % i] = arena.rope_point(arena.ropes[i], arena.ropes[i].length)
	for i in arena.loose.size():
		spots["crate %d" % i] = arena.loose[i].position
	for i in arena._saws.size():
		spots["saw %d" % i] = arena._saws[i].node.position
	for i in arena._balls.size():
		spots["ball %d" % i] = arena._balls[i].node.get_node("End").global_position
	for i in arena._presses.size():
		spots["press %d" % i] = arena._presses[i].node.position
	spots["lava"] = Vector3(0, maxf(arena.lava_y, -1000.0), 0)
	for key: String in spots:
		at[key] = [snappedf(spots[key].x, 0.001), snappedf(spots[key].y, 0.001)]


func _player(called: String) -> Fighter:
	for f: Fighter in main.fight.players:
		if f.title == called:
			return f
	return null


func my_fighter() -> Fighter:
	if Net.is_host():
		for f: Fighter in main.fight.players:
			if f.brain is HumanBrain:
				return f
		return null
	return Net.my_fighter(HumanBrain.MOUSE)


func obey(order: Dictionary) -> void:
	var args: Array = order.get("args", [])
	match order["do"]:
		"host": Net.host_session([HumanBrain.MOUSE])
		"join": Net.join_session(order.code, [HumanBrain.MOUSE])
		"net": Net.callv(order.method, args)
		"ui": main.ui._choose_id(order.id)
		"start": main.ui.start_online()
		"key": _key(OS.find_keycode_from_string(order.key), order.on)
		"fuzz":
			fuzzing = order.on
			if not fuzzing:
				for k: Key in down:
					_key(k, false)
		"trace":
			tracing = order.on
			parts_too = order.get("parts", false)
			if order.on:
				trail = []
			else:
				var f := FileAccess.open(dir.path_join(me + ".trail"), FileAccess.WRITE)
				f.store_string(JSON.stringify(trail))
				f.close()
				say({"traced": trail.size()})
		"jump":
			var f := my_fighter()
			pressed_y = f.center().y
			pressed_at = Time.get_ticks_msec()
			_key(KEY_SPACE, true)
		"mailbox": Net.introducer.base_url = order.url
		"arm":  # host: something for everyone, all over the place
			for i in int(order.count):
				main.fight.drop_item(Replica.KINDS[i % Replica.KINDS.size()], Vector3(randf_range(-10, 10), 8, 0), Vector2.ZERO)
		"kill":
			for f: Fighter in main.fight.fighters.duplicate():
				if f.team != 0 if order.get("foes", false) else f.index != 0:
					f.die()
		"arena":
			main.fight.build_arena(order.id)
			main.fight.countdown = 0.01
		"visit":  # host: takes everyone along to an arena, and nobody can be knocked out
			main.fight.build_arena(order.id)
			main.fight.countdown = 0.01
			main.fight.line_up_players()
			for f: Fighter in main.fight.players:
				f.max_hp = 1000000.0
				f.hp = f.max_hp
		"wreck":  # host: throws one switch of every group and breaks everything that can break
			var arena: Arena = main.fight.arena
			var thrown := {}
			for w in arena.switches:
				if not thrown.has(w.group):
					thrown[w.group] = arena.hit_switch(w.at + Vector3(0, 0.75, 0), 0.3)
			for part in arena.parts:
				arena.hurt_part(part, part.max * order.much, part.body.global_position)
			for b in arena.loose:
				if b.has_meta("hp") and order.much >= 1.0:
					arena.hurt_box(b, 1000.0, null)
		"put":  # host: sets a player down somewhere, or at a rope, a ledge or a switch
			var f := _player(order.who)
			var arena: Arena = main.fight.arena
			var at := Vector3.ZERO
			match order.at:
				"rope": at = arena.rope_point(arena.ropes[0], arena.ropes[0].length * 0.7) - Vector3(0, Fighter.REACH_UP * 0.86, 0)
				"switch": at = arena.switches[0].at + Vector3(0, 0.1, 0)
				"ledge":
					var s: Dictionary = arena.thin.filter(func(o: Dictionary) -> bool: return o.type == "thin")[order.get("no", 0)]
					at = Vector3(arena.center_x(s), arena.top_of(s) - 1.7, 0)
			f.respawn(at)
		"crowd":  # host: a big wave, with bullets in the air
			for i in int(order.count):
				var f: Fighter = main.fight.spawn_enemy(["thug", "ninja", "gunner", "bruiser"][i % 4], 1)
				f.max_hp = 1000000.0
				f.hp = f.max_hp
				if i % 3 == 0:
					f.equip("uzi", 255)
			for f: Fighter in main.fight.players:
				f.max_hp = 1000000.0
				f.hp = f.max_hp
		"give": _player(order.who).equip(order.id, order.get("rounds", -1))
		"stop": OS.delay_msec(order.ms)
		"picture": get_viewport().get_texture().get_image().save_jpg(order.path, 0.85)
		"report": say(report(order.id))
		"quit": get_tree().quit()


func report(id: int) -> Dictionary:
	var out := {"report": id, "state": Net.get_state(), "screen": main.ui.screen, "lobby": Net.lobby, "port": Net._port, "id": multiplayer.get_unique_id(),
		"pings": Net.pings, "starts": starts, "result": main.ui.result, "items": main.ui._items.map(func(i: Array) -> String: return i[0])}
	var fight: Fight = main.fight
	if is_instance_valid(fight) and fight.arena:
		out.fight = {"mode": fight.mode, "coop": fight.coop, "remote": fight.remote, "arena": fight.arena.id, "epoch": fight.epoch, "wins": fight.wins, "wave": fight.wave,
			"score": fight.score, "live": fight.live, "left": fight.hud_left, "track": Sound.track, "roped": fight.roped, "loose": fight.arena.loose.size(), "bytes": Net._replica.pack(fight, 0, 0.0).size() if not fight.remote else 0,
			"players": fight.players.map(_about), "foes": fight.fighters.filter(func(f: Fighter) -> bool: return f.team != 0 and not fight.players.has(f)).size(),
			"things": fight.get_children().filter(func(n: Node) -> bool: return n is Pickup or n is Shot or n is Peel or n is BlackHole).size(),
			"bosses": fight.bosses.size(), "guest": fight.guest != null,
			"broken": fight.arena.parts.map(func(p: Dictionary) -> bool: return p.gone > 0.0),
			"hurt": fight.arena.parts.map(func(p: Dictionary) -> bool: return p.hp < p.max * 0.8),
			"switches": fight.arena.groups.values().map(func(g: Dictionary) -> bool: return g.on)}
		if fight.remote:
			out.fight["cushion"] = fight.replica._cushion
			out.fight["silence"] = fight.replica.silence()
	return out


func _about(f: Fighter) -> Dictionary:
	return {"title": f.title, "hp": f.hp, "state": f.state, "weapon": f.weapon, "ammo": f.ammo, "x": f.center().x, "y": f.center().y, "net_id": f.net_id,
		"brain": f.brain.get_script().get_global_name() if f.brain else "", "color": f.color.to_html()}
