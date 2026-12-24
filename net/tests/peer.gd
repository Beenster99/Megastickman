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
	for k: Key in [KEY_SPACE, KEY_J, KEY_K, KEY_L, KEY_H, KEY_S]:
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
	var now: float = fight.replica._clock if fight.remote else Net._snap_tick / 120.0
	trail.append([snappedf(now, 0.0001), fight.epoch, at, Time.get_ticks_msec()])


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
				main.fight.drop_item(Replica.KINDS[i % 16], Vector3(randf_range(-10, 10), 8, 0), Vector2.ZERO)
		"kill":
			for f: Fighter in main.fight.fighters.duplicate():
				if f.team != 0 if order.get("foes", false) else f.index != 0:
					f.die()
		"arena": main.fight.build_arena(order.id)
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
			"score": fight.score, "live": fight.live, "left": fight.hud_left, "track": Sound.track, "roped": fight.roped, "loose": fight.arena.loose.size(),
			"players": fight.players.map(_about), "foes": fight.fighters.filter(func(f: Fighter) -> bool: return f.team != 0 and not fight.players.has(f)).size(),
			"things": fight.get_children().filter(func(n: Node) -> bool: return n is Pickup or n is Shot or n is Peel or n is BlackHole).size(),
			"bosses": fight.bosses.size(), "guest": fight.guest != null}
		if fight.remote:
			out.fight["cushion"] = fight.replica._cushion
			out.fight["silence"] = fight.replica.silence()
	return out


func _about(f: Fighter) -> Dictionary:
	return {"title": f.title, "hp": f.hp, "state": f.state, "weapon": f.weapon, "x": f.center().x, "y": f.center().y, "net_id": f.net_id,
		"brain": f.brain.get_script().get_global_name() if f.brain else "", "color": f.color.to_html()}
