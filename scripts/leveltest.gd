extends Node
## Sends three tourists through levels, who try to set foot on every platform.
##   godot --headless --path . --fixed-fps 120 -- --autotest --levels=1-100
## With --shots=folder it films the levels instead, with a fight going on.
## "--levels=wild:7-20" does the same for random levels.

const LIMIT := 45.0

var main: Node
var opt := {}
var _ids: Array[String] = []
var _at := -1
var _t := 0.0
var _goals := {}  # body -> true once somebody has stood on it
var _slow := 0
var _falls := 0


## Walks to one platform after another.
class Tourist:
	extends AiBrain
	var test: Node
	var goal := {}
	var since := 0.0
	var skip := {}

	func think(f: Fighter, c: Ctl, dt: float) -> void:
		var fight: Fight = f.match_node
		var arena := fight.arena
		_air_wait -= dt
		since += dt
		_making_it = false
		if f.on_floor:
			var here := arena.surface_under(f)
			if not here.is_empty():
				test._goals[here.body] = true
		if goal.is_empty() or test._goals.has(goal.body) or since > 7.0:
			if not goal.is_empty() and since > 7.0:
				skip[goal.body] = true
			goal = {}
			since = 0.0
			var left := arena.surfaces.filter(func(s: Dictionary) -> bool: return not test._goals.has(s.body) and not skip.has(s.body) and s.type != "bounce" and arena.top_of(s) < 17.0)
			if left.is_empty():
				skip.clear()
				return
			goal = left[(f.index * 5 + test._goals.size()) % left.size()]
		var at := Vector3(arena.center_x(goal), arena.top_of(goal), 0)
		if f.state in [Fighter.HANG, Fighter.CLAMBER]:
			c.move.y = 1.0
			return
		if f.state == Fighter.SWING:
			_swing(f, c, at)
			return
		_travel(f, c, fight, at, dt)
		_stay_safe(f, c, fight)


func _ready() -> void:
	var what: String = opt.levels
	var kind := "level"
	if what.contains(":"):
		kind = what.get_slice(":", 0)
		what = what.get_slice(":", 1)
	for part in what.split(","):
		for n in range(int(part.get_slice("-", 0)), int(part.get_slice("-", part.count("-"))) + 1):
			_ids.append("%s:%d" % [kind, n])
	main.start_fight("demo", main._bots(4 if opt.shots != "" else 3))
	main.ui.open("hud")
	main.ui.visible = false
	if opt.shots != "":
		DirAccess.make_dir_recursive_absolute(opt.shots)
	_next()


func _next() -> void:
	_at += 1
	_t = 0.0
	_falls = 0
	_goals = {}
	if _at >= _ids.size():
		print("LEVELS DONE, %d with a platform nobody reached" % _slow)
		get_tree().quit()
		return
	var fight: Fight = main.fight
	fight._clear_fighters()
	fight.build_arena(_ids[_at])
	fight.spawn_players()
	fight.live = true
	fight.wipe = 0.0
	if opt.shots == "":
		for f in fight.players:
			f.brain = Tourist.new()
			f.brain.test = self
			f.team = 0
			# A tourist who gets knocked out starts again, and no new round begins.
			f.died.disconnect(fight._on_died)


func _physics_process(dt: float) -> void:
	_t += dt
	var fight: Fight = main.fight
	fight.round_time = 1.0
	if _at >= _ids.size():
		return
	if opt.shots != "":
		fight.wipe = 0.0
		return
	fight._drop_wait = 9.0
	for f in fight.players:
		f.hp = f.max_hp
		if not f.alive() or f.center().y < maxf(fight.arena.def.bounds[2] - 1.0, fight.arena.lava_y - 0.6):
			_falls += 1
			f.respawn(fight.arena.spawn_points(5)[f.index + 1])
	var left := fight.arena._all.filter(func(s: Dictionary) -> bool: return not _goals.has(s.body) and s.type != "bounce" and fight.arena.top_of(s) < 17.0 and fight.arena.surfaces.has(s))
	if left.is_empty() or _t > LIMIT:
		if not left.is_empty():
			_slow += 1
		print("%s %s %s: %d of %d platforms in %.0f s, %d falls%s" % [_ids[_at], fight.arena.def.theme, fight.arena.def.get("ground", ""),
			_goals.size(), _goals.size() + left.size(), _t, _falls,
			"" if left.is_empty() else ", missed " + str(left.map(func(s: Dictionary) -> String: return "%s(%.1f, %.1f)" % [s.type, fight.arena.center_x(s), fight.arena.top_of(s)]))])
		_next()


func _process(_dt: float) -> void:
	if opt.shots != "" and _at < _ids.size() and _t > 2.2:
		_t = -99.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [opt.shots, _ids[_at].replace(":", "_").replace("level_", "level_%s" % "0".repeat(3 - _ids[_at].get_slice(":", 1).length()))], 0.92)
		_next()
