class_name Fight
extends Node3D
## Runs a match: rounds of last-stick-standing, or co-op waves.

signal finished(result: Dictionary)
## One of the hundred numbered levels has begun.
signal level_started(n: int)

## The most bad guys on their feet at once, and the most fighters of any sort,
## knocked out ones included. More would not fit in one network packet.
## How long everyone waits at the start of a map or a round, in real seconds.
const COUNTDOWN := 3.0
const MAX_FOES := 16
const MAX_BODIES := 24
const COLORS := [Color(1, 0.76, 0.2), Color(0.32, 0.66, 1), Color(1, 0.34, 0.28), Color(0.45, 0.88, 0.36)]
const BOT_NAMES := ["Noodle", "Sir Flops", "Twiggy", "Bendy Wendy", "Limbs McGee", "Captain Wobble", "Knees", "Spaghetti Steve"]
## What bad guys bring along, picked at random.
const KIT := {"gunner": ["pistol", "uzi", "shotgun", "rifle", "revolver", "banana"], "batter": ["bat", "pan", "fish"], "sniper": ["sniper"]}
const TRACKS := ["strobe", "laser_floor", "basement"]
const ENEMIES := {
	"thug": {"name": "Thug", "points": 100, "hp": 42.0, "speed": 0.78, "power": 0.6, "skill": 0.15, "style": "brawler", "color": Color(0.62, 0.62, 0.68), "accessory": ""},
	"ninja": {"name": "Ninja", "points": 150, "hp": 36.0, "speed": 1.08, "power": 0.65, "skill": 0.55, "style": "kicker", "color": Color(0.42, 0.28, 0.6), "accessory": "ninja"},
	"gunner": {"name": "Gunner", "points": 150, "hp": 38.0, "speed": 0.75, "power": 0.55, "skill": 0.25, "style": "brawler", "color": Color(0.55, 0.62, 0.35), "accessory": "helmet"},
	"bruiser": {"name": "Bruiser", "points": 300, "hp": 115.0, "speed": 0.62, "power": 0.8, "skill": 0.35, "style": "grappler", "color": Color(0.62, 0.25, 0.25), "accessory": "band", "size": 1.38},
	"runt": {"name": "Runt", "points": 50, "hp": 15.0, "speed": 0.95, "power": 0.4, "skill": 0.1, "style": "brawler", "color": Color(0.94, 0.92, 0.85), "accessory": "", "size": 0.8},
	"batter": {"name": "Batter", "points": 150, "hp": 46.0, "speed": 0.82, "power": 0.6, "skill": 0.3, "style": "brawler", "color": Color(0.75, 0.45, 0.25), "accessory": "band"},
	"sniper": {"name": "Sniper", "points": 200, "hp": 30.0, "speed": 0.7, "power": 0.42, "skill": 0.3, "style": "sniper", "color": Color(0.3, 0.45, 0.42), "accessory": "helmet"},
	"cub": {"name": "Fox Cub", "points": 50, "hp": 15.0, "speed": 1.0, "power": 0.35, "skill": 0.1, "style": "brawler", "color": Color(1, 0.6, 0.25), "accessory": "fox", "size": 0.78},
	"guard": {"name": "Guard", "points": 100, "hp": 46.0, "speed": 0.8, "power": 0.6, "skill": 0.3, "style": "grappler", "color": Color(0.25, 0.36, 0.62), "accessory": "cap"},
	"fox": {"name": "Fox", "points": 100, "hp": 38.0, "speed": 0.9, "power": 0.5, "skill": 0.2, "style": "brawler", "color": Color(0.95, 0.42, 0.12), "accessory": "fox"},
	"vixen": {"name": "Vixen", "points": 150, "hp": 40.0, "speed": 1.05, "power": 0.55, "skill": 0.5, "style": "kicker", "color": Color(0.8, 0.22, 0.16), "accessory": "fox"},
	"bigfox": {"name": "Big Bad Fox", "points": 400, "hp": 125.0, "speed": 0.66, "power": 0.75, "skill": 0.35, "style": "grappler", "color": Color(0.6, 0.24, 0.1), "accessory": "fox", "size": 1.45},
	"boss": {"name": "MEGA STICKMAN", "points": 2000, "boss": true, "hp": 260.0, "speed": 0.66, "power": 0.85, "skill": 0.55, "style": "kicker", "color": Color(0.24, 0.2, 0.3), "accessory": "crown", "size": 2.1, "toughness": 1.6},
	"bertha": {"name": "BIG BERTHA", "points": 1000, "boss": true, "trick": "bertha", "hp": 230.0, "speed": 0.55, "power": 0.8, "skill": 0.3, "style": "grappler", "color": Color(0.9, 0.45, 0.6), "accessory": "band", "size": 1.9, "toughness": 1.5},
	"salt": {"name": "SALT", "points": 700, "boss": true, "hp": 110.0, "speed": 1.1, "power": 0.7, "skill": 0.55, "style": "kicker", "color": Color(0.92, 0.92, 0.96), "accessory": "ninja", "size": 1.12},
	"pepper": {"name": "PEPPER", "points": 700, "boss": true, "hp": 110.0, "speed": 1.1, "power": 0.7, "skill": 0.55, "style": "brawler", "color": Color(0.2, 0.2, 0.24), "accessory": "ninja", "size": 1.12},
	"gunther": {"name": "GUNTHER GATLING", "points": 1200, "boss": true, "trick": "gunther", "hp": 220.0, "speed": 0.6, "power": 0.5, "skill": 0.4, "style": "brawler", "color": Color(0.45, 0.52, 0.28), "accessory": "helmet", "size": 1.42, "toughness": 1.2},
	"void": {"name": "DOCTOR VOID", "points": 1400, "boss": true, "trick": "void", "hp": 210.0, "speed": 0.95, "power": 0.75, "skill": 0.6, "style": "kicker", "color": Color(0.45, 0.15, 0.7), "accessory": "crown", "size": 1.25, "toughness": 1.1},
}

var mode := "versus"
var roster: Array = []
var target_wins := 5
var arena: Arena
var fighters: Array[Fighter] = []
var players: Array[Fighter] = []
var wins: Array[int] = []
var live := false
var round_no := 0
var wave := 0
var score := 0
var banner := ""
var banner_age := 0.0
var banner_color := Color.WHITE
var round_time := 0.0
var wipe := 1.0
var camera: Camera3D
var bosses: Array[Fighter] = []
## The rules of the co-op mode being played, or null in versus.
var rules: CoopMode
var coop := "survival"
## Someone on the players' side who is not a player, such as the chicken.
var guest: Fighter
## Whether the players are joined by ropes.
var roped := false
var over := false
var hud_left := ""
var hud_tip := ""
## True when another computer runs this match and this one only shows it.
var remote := false
## Counts arenas, so that a remote copy knows when to build the next one.
var epoch := 0
var replica: Replica
## Real seconds until the action starts. Nobody and nothing moves until then.
var countdown := 0.0
## The number on the screen: 3, 2, 1, then 0 for go. Friends' screens get this one.
var count := 0
## Whoever was knocked out last, for the camera to go and look at.
var focus: Fighter
## Tests may skip the countdown.
static var skip_countdown := false
## Counts announcements, so that a friend's screen shows each one once.
var banner_no := 0

## Where levels come from: "numbered" (1 to 100 in order), "wild" (a new random
## one every time), "classic" (the ten handmade arenas) or "mix".
var levels := "mix"
var level_no := 1

var _bag: Array = []
var _drop_wait := 3.0
## Weapons still to come at once when a map starts.
var _opening := 0
## Where the last few things turned up.
var _lately: Array[Vector3] = []
var _reviving := {}
var _cam_at := Vector3(0, 7.8, 40)
var _elapsed := 0.0
var _next_id := 0
var _ropes: Array[MeshInstance3D] = []
var _sun: DirectionalLight3D
var _env: Environment


func _ready() -> void:
	Fx.stage = self
	Fx.reset()
	wins.resize(roster.size())
	wins.fill(0)
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.near = 1.0
	camera.far = 220.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 0.42
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity = 0.55
	add_child(sun)
	_sun = sun
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.08, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.86, 1)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	we.environment = env
	_env = env
	add_child(we)
	if remote:
		replica = Replica.new()
		return
	if mode == "coop":
		rules = CoopMode.make(coop)
		rules.fight = self
		live = true
		rules.begin()
	else:
		_new_round()


func wait(seconds: float, then: Callable) -> void:
	# Time only starts to count after the countdown.
	get_tree().create_timer(seconds + maxf(0.0, countdown) * Fx.pace, false, false, true).timeout.connect(func() -> void:
		if is_inside_tree() and not is_queued_for_deletion() and then.is_valid():
			then.call())


func say(text: String, tint := Color.WHITE) -> void:
	banner = text
	banner_no += 1
	banner_age = 0.0
	banner_color = tint


# ---- arenas ----------------------------------------------------------------

## Co-op crowds need a wide floor.
func _fits(id: String) -> bool:
	return mode != "coop" or Arena.define(id).get("wide", false)


func _next_arena() -> String:
	if _bag.is_empty() and levels == "numbered":
		if arena:
			level_no += 1
		while not _fits("level:%d" % _wrap_level(level_no)):
			level_no += 1
		level_no = _wrap_level(level_no)
		level_started.emit(level_no)
		return "level:%d" % level_no
	if _bag.is_empty() and levels == "wild":
		var id := "wild:%d" % (randi() % 1000000)
		while not _fits(id):
			id = "wild:%d" % (randi() % 1000000)
		return id
	if _bag.is_empty():
		for id: String in Arena.ARENAS:
			if _fits(id):
				_bag.append(id)
		if levels == "mix":
			for n in Generator.COUNT:
				_bag.append("level:%d" % (n + 1))
		_bag.shuffle()
		if arena and _bag[0] == arena.id:
			_bag.reverse()
	while _bag.size() > 1 and not _fits(_bag[0]):
		_bag.pop_front()
	return _bag.pop_front()


func _wrap_level(n: int) -> int:
	return wrapi(n, 1, Generator.COUNT + 1)


## What to call the arena on screen, or "" for the ones without a number.
func level_title() -> String:
	if not arena:
		return ""
	match arena.id.get_slice(":", 0):
		"level": return "LEVEL " + arena.id.get_slice(":", 1)
		"wild": return "RANDOM LEVEL"
	return ""


func build_next_arena() -> void:
	build_arena(_next_arena())


func build_arena(id: String) -> void:
	epoch += 1
	if remote:
		round_time = 0.0
	if arena:
		remove_child(arena)
		arena.queue_free()
	for g in ["pickups", "props"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	for c in get_children():
		if c is Shot or c is Peel or c is BlackHole:
			c.queue_free()
	arena = Arena.create(id, remote)
	if Net.sharing and mode != "demo":
		Net.tell_arena(epoch, id)
	add_child(arena)
	arena.scenery.light(_sun, _env)
	Sound.ambience(Arena.HOMES[arena.def.theme], arena.def.get("echo", 0.05))
	wipe = 1.0
	_drop_wait = 0.5
	_opening = 2
	focus = null
	if has_node("Shells"):
		(get_node("Shells") as Shells).clear()
	if has_node("Blood"):
		(get_node("Blood") as Blood).clear()
	if not remote and mode != "demo" and not skip_countdown:
		countdown = COUNTDOWN
		live = false


func _tick_countdown(real: float) -> void:
	if countdown <= 0.0:
		return
	countdown = maxf(0.0, countdown - real)
	var n := ceili(countdown)
	if n == count:
		return
	count = n
	if n > 0:
		Sound.play("count", 0.0, 0.0)
		return
	Sound.play("count", 2.0, 0.0, 2.0)
	Sound.say("fight")
	live = true
	if not rules:
		_check_round()  # somebody may be out already


func one_way_platforms() -> Array[Dictionary]:
	return arena.thin


func is_icy(f: Fighter) -> bool:
	return arena.surface_under(f).get("type", "") == "ice"


func on_one_way(f: Fighter) -> bool:
	return arena.surface_under(f).get("thin", false)


# ---- fighters --------------------------------------------------------------

func add_fighter(f: Fighter, at: Vector3) -> void:
	f.match_node = self
	_next_id += 1
	f.net_id = _next_id
	add_child(f)
	f.spawn(at)
	f.face = -signf(at.x) if absf(at.x) > 0.1 else 1.0
	f.died.connect(_on_died)
	fighters.append(f)
	if Net.sharing and mode != "demo":
		Net.tell_fighter(f)


func spawn_players() -> void:
	players.clear()
	var spots := arena.spawn_points(roster.size())
	if mode != "coop":
		spots.shuffle()
	for i in roster.size():
		var r: Dictionary = roster[i]
		var f := Fighter.new()
		f.index = i
		f.title = r.name
		f.color = COLORS[i]
		f.team = 0 if mode == "coop" else i
		f.set_meta("player", true)
		if r.device != null and r.get("peer", 1) != 1:
			f.brain = Net.brain_for(r)
		elif r.device == null:
			f.brain = AiBrain.new(r.get("skill", 0.6), ["brawler", "kicker", "grappler", "brawler"][i])
		else:
			var h := HumanBrain.new(r.device)
			f.brain = h
			f.hurt.connect(func(_v: Fighter, amount: float) -> void: h.rumble(clampf(amount / 20.0, 0.1, 1.0)))
		if mode == "coop":
			f.max_hp = 150.0
		add_fighter(f, spots[i])
		players.append(f)


func _clear_fighters() -> void:
	for f in fighters:
		f.remove_from_group("fighters")
		f.queue_free()
	fighters.clear()
	players.clear()


## The height that things drop in from.
func sky() -> float:
	return _cam_at.y + _cam_at.z * 0.3 + 1.5 if arena.def.has("tall") else arena.def.bounds[3] + 0.5


func standing(side_of_players := true) -> int:
	var n := 0
	for f in fighters:
		if f.alive() and (f.team == 0) == side_of_players:
			n += 1
	return n


func _on_died(f: Fighter, killer: Fighter) -> void:
	if rules:
		if over:
			return
		if f.team != 0:
			score += f.get_meta("points", 100)
			if f in bosses and coop == "survival":
				bosses.erase(f)
				Fx.slow(1.4, 0.2)
				Sound.say("ko")
				say("BOSS DOWN!", Color(1, 0.85, 0.2))
				drop_item("heal", Vector3(-3, sky() - 2.0, 0))
				drop_item("mega", Vector3(3, sky() - 2.0, 0))
			elif killer and not f in bosses and randf() < minf(0.2, f.get_meta("points", 100) / 900.0):
				drop_item("heal", f.center() + Vector3(0, 1, 0))
		rules.died(f, killer)
		return
	_check_round(f)


## Ends a versus round once no more than one fighter is left.
func _check_round(last: Fighter = null) -> void:
	if not live:
		return
	var left: Array[Fighter] = []
	for o in fighters:
		if o.alive():
			left.append(o)
	if left.size() <= 1 and not fighters.is_empty():
		live = false
		if last and mode != "demo":
			Fx.final_kill(last.net_id)
		else:
			Fx.slow(0.5, 0.35)
		# Give the survivor a moment: a double K.O. is still possible.
		wait(0.7, _end_round)


# ---- versus ----------------------------------------------------------------

func _new_round() -> void:
	round_no += 1
	round_time = 0.0
	_clear_fighters()
	build_arena(_next_arena())
	spawn_players()
	Sound.music("doors_open" if mode == "demo" else TRACKS[(round_no - 1) / 2 % TRACKS.size()])
	if mode == "demo":
		live = true
		return
	if level_title() != "":
		say(level_title())
	if skip_countdown:
		wait(0.45, func() -> void:
			live = true
			_check_round())


func _end_round() -> void:
	var winner := -1
	for f in players:
		if f.alive():
			winner = f.index
	if mode != "demo":
		if winner >= 0:
			wins[winner] += 1
			Sound.say("winner")
			say("%s WINS" % players[winner].title.to_upper(), COLORS[winner].lightened(0.25))
		else:
			say("NOBODY WINS", Color(0.9, 0.9, 0.95))
		if winner >= 0 and wins[winner] >= target_wins:
			over = true
			wait(2.8, func() -> void:
				finished.emit({"mode": mode, "winner": winner, "name": roster[winner].name, "wins": wins.duplicate()}))
			return
	wait(2.4 if winner >= 0 and mode != "demo" else 1.1, _new_round)


# ---- co-op -----------------------------------------------------------------

## Ends a co-op game, won or lost, and shows the results.
func finish(won: bool, title: String, line: String) -> void:
	if over:
		return
	over = true
	live = false
	Fx.slow(1.2, 0.25)
	say(title, Color(0.6, 1, 0.5) if won else Color(1, 0.35, 0.35))
	Sound.say("win" if won else "gameover")
	wait(3.0, func() -> void: finished.emit({"mode": mode, "coop": coop, "won": won, "title": title, "line": line,
		"wave": wave, "score": score}))


## Bad guys take turns: only a couple may swing at the same player at once.
func may_attack(f: Fighter, target: Fighter) -> bool:
	if not rules or f.team == 0 or f in bosses:
		return true
	var busy := 0
	for o in fighters:
		if o != f and o.team == f.team and o.alive() and (o.brain as AiBrain).is_attacking(target):
			busy += 1
	return busy < rules.turns()


func drop_out(f: Fighter) -> void:
	fighters.erase(f)
	bosses.erase(f)
	f.remove_from_group("fighters")
	f.queue_free()


func sweep_enemies() -> void:
	for f in fighters.duplicate():
		if f.team != 0:
			drop_out(f)


## Moves the players to their starting places in a new arena.
func line_up_players() -> void:
	var team: Array[Fighter] = players.duplicate()
	if guest:
		team.append(guest)
	var spots := arena.spawn_points(team.size())
	for i in team.size():
		var f := team[i]
		if f.is_down():
			_carry_to(f, spots[i] + Vector3(0, 2, 0))
		else:
			# Whatever they were hanging from stayed behind.
			f.respawn(spots[i])
		f._oneway_ignored.clear()


func _carry_to(f: Fighter, at: Vector3) -> void:
	var by := at - f.center()
	for b in f.limbs:
		b.position += by
		b.linear_velocity = Vector3.ZERO
		b.gravity_scale = 1.0
		b.reset_physics_interpolation()


func change_arena() -> void:
	sweep_enemies()
	build_next_arena()
	line_up_players()


## How far out the ground may reach.
func b_edge() -> float:
	return arena.def.bounds[1]


func bring_back(f: Fighter, fraction: float) -> void:
	var c := f.center()
	if c.y < arena.def.bounds[2] or c.y < arena.lava_y or absf(c.x) > b_edge():
		_carry_to(f, rules.way_back())
	f.revive(fraction)
	f.limbs[0].linear_velocity.y = 6.0


func bring_everyone_back(fraction: float) -> void:
	for f in players:
		if not f.alive():
			bring_back(f, fraction)


func _tick_coop(dt: float) -> void:
	rules.tick(dt)
	var rest := 4.0 if fighters.size() < 15 else 1.6
	for f in fighters.duplicate():
		# Sweep up knocked-out enemies so the floor stays clear.
		if f.team != 0 and f.state == Fighter.DEAD and f._state_time > rest and not f in bosses:
			Fx.burst(f.center(), Color(1, 1, 1), 14, 4.0, 0.18, Vector3.UP, 180.0, 0.6, -2.0, true)
			drop_out(f)
	_tick_revives(dt)
	if players.all(func(f: Fighter) -> bool: return not f.alive()):
		finish(false, "GAME OVER", rules.epitaph())


## Hold grab beside a knocked-out friend to bring them back.
func _tick_revives(dt: float) -> void:
	for d in players:
		if d.alive():
			_reviving.erase(d)
			continue
		var helper := false
		for f in players:
			if f.alive() and f.center().distance_to(d.center()) < 1.7 and (f.ctl.grab_held or f.brain is AiBrain):
				helper = true
		if helper:
			_reviving[d] = _reviving.get(d, 0.0) + dt / 1.8
			if _reviving[d] >= 1.0:
				_reviving.erase(d)
				d.revive(0.45)
		else:
			_reviving[d] = maxf(0.0, _reviving.get(d, 0.0) - dt)


func revive_progress(f: Fighter) -> float:
	return _reviving.get(f, 0.0)


## Where a friendly bot should go right now, or null to pick its own fight.
func errand(f: Fighter) -> Variant:
	if not rules or f.team != 0 or f == guest:
		return null
	var nearest: Variant = null
	var best := 14.0
	for d in players:
		var gap := d.center().distance_to(f.center())
		if not d.alive() and gap < best and d.center().y > arena.lava_y and d.center().y > arena.def.bounds[2]:
			best = gap
			nearest = d.center()
	return nearest if nearest != null else rules.errand(f)


func spawn_enemy(kind: String, level: int, at := Vector3.INF, how := "") -> Fighter:
	var e: Dictionary = ENEMIES[kind]
	var f := Fighter.new()
	f.title = e.name
	f.team = 1
	f.index = 10 + randi() % 90
	f.color = e.color
	f.accessory = e.accessory
	f.size = e.get("size", 1.0)
	f.base_size = f.size
	f.max_hp = e.hp * (1.0 + (level - 1) * 0.035)
	if e.get("boss", false):
		f.max_hp *= 0.6 + 0.25 * players.size()
		bosses.append(f)
	f.speed = e.speed
	f.power = e.power * (1.0 + (level - 1) * 0.025)
	f.toughness = e.get("toughness", 1.0)
	f.set_meta("no_orbs", true)
	f.set_meta("points", e.points)
	var skill := minf(0.85, e.skill + level * 0.02)
	var b := AiBrain.new(skill, e.style) if not e.has("trick") else BossRushMode.BossBrain.new(skill, e.style, e.trick)
	b.likes_weapons = kind in ["thug", "gunner", "guard", "vixen", "batter", "sniper"] and level > 1
	f.brain = b
	if at == Vector3.INF:
		at = arena.spawn_points(6).pick_random() + Vector3(0, 6.5, 0)
	add_fighter(f, at)
	if KIT.has(kind):
		f.equip(KIT[kind].pick_random())
	if at.y < sky() - 3.0 and how == "":
		Fx.flash(at + Vector3(0, 1, 0), Color(1, 1, 1, 0.8), 1.4 * f.size, 0.25)
		Sound.play("drop", -9.0)
	b.arrive(how)
	return f


## Ways into this arena right now: {at, how}. Bad guys climb over the edges,
## slide down the ropes or drop out of the sky.
func way_in(how: String, size := 1.0) -> Dictionary:
	var ways: Array[Dictionary] = []
	if how == "ledge":
		for s in arena.surfaces:
			if s.thin or s.type in ["bounce", "bridge", "swing", "move", "orbit"] or s.opt.has("by") or arena.top_of(s) > 4.0:
				continue
			for side: float in [-1.0, 1.0]:
				var x: float = arena.center_x(s) + side * (s.w * 0.5 + 0.3 * size)
				var at := Vector3(x, arena.top_of(s) - 1.6 * size, 0)
				if side * x < 6.0 or absf(x) > b_edge() - 0.5 or at.y < arena.lava_y + 0.8 or not arena.surface_at(at + Vector3(side * 0.3, 0.5, 0), 6.0).is_empty():
					continue
				ways.append({"at": at, "how": how})
	elif how == "rope":
		for r in arena.ropes:
			if r.riders.is_empty() and absf(r.a) < 0.4 and r.length > 5.0:
				ways.append({"at": arena.rope_point(r, 1.6) - Vector3(0, Fighter.REACH_UP * 0.86 * size, 0), "how": how})
	if ways.is_empty():
		return {"at": arena.spawn_points(9).pick_random() + Vector3(randf_range(-0.8, 0.8), 6.5, 0), "how": ""}
	return ways.pick_random()


## How many ticks a bot may take between two decisions: more in a crowd.
func bot_pace() -> int:
	return 2 if fighters.size() < 11 else 3


# ---- drops -----------------------------------------------------------------

## With a velocity it is tossed out; without one it floats down on a parachute.
func drop_item(id: String, at: Vector3, v := Vector2.INF) -> void:
	var p := Pickup.make(id, -1, v == Vector2.INF)
	if v != Vector2.INF:
		p.linear_velocity = Vector3(v.x, v.y, 0)
	p.position = Vector3(at.x, at.y, 0)
	add_child(p)


func drop_pickup(id: String, at: Vector3, v: Vector2, rounds: int, thrower: Fighter) -> void:
	if rounds <= 0 and thrower == null:
		Fx.burst(at, Color(0.6, 0.6, 0.7), 8, 5.0, 0.1)
		return
	var p := Pickup.make(id, rounds, false)
	p.position = Vector3(at.x, at.y, 0)
	p.linear_velocity = Vector3(v.x, v.y, 0)
	p.angular_velocity.z = -signf(v.x) * 16.0
	p.thrower = thrower
	if rounds <= 0:
		p.age = 19.5
	add_child(p)


func nearest_pickup(at: Vector3, reach: float, loot := true) -> Pickup:
	var best: Pickup = null
	var best_d := reach
	for p: Pickup in get_tree().get_nodes_in_group("pickups"):
		if p.is_queued_for_deletion() or not p.is_weapon() or int(p.get_meta("ammo")) <= 0 or (p.item == "loot" and not loot):
			continue
		var d := p.global_position.distance_to(at)
		if d < best_d:
			best = p
			best_d = d
	return best


func _tick_drops(dt: float) -> void:
	_drop_wait -= dt
	if _drop_wait > 0.0:
		return
	var rush := mode != "coop" and round_time > 45.0
	_drop_wait = randf_range(2.6, 4.6) if not rush else 1.3
	if rules:
		# More bad guys, more toys.
		_drop_wait *= clampf(1.15 - fighters.size() * 0.03, 0.55, 1.0)
	if get_tree().get_nodes_in_group("pickups").size() >= (8 if not rush else 12):
		return
	if _opening > 0:
		_opening -= 1
		_drop_wait = 0.25 if _opening > 0 else 2.5
		bring_in(Weapons.random_id())
		return
	var roll := randf()
	var id := Weapons.random_id()
	if roll < 0.07:
		id = "mega"
	elif roll < 0.14:
		id = "heal"
	bring_in(id)


## Something turns up: out of thin air on any floor, lobbed in from the side, or now and then by parachute.
func bring_in(id: String) -> void:
	var at := _somewhere()
	var roll := randf()
	if roll < 0.2:
		drop_item(id, Vector3(at.x, sky(), 0))
		Sound.play("drop", -6.0)
		return
	if roll < 0.5:
		var side := -1.0 if at.x < 0.0 else 1.0
		var from := Vector3(side * (b_edge() + 1.5), at.y + randf_range(1.0, 3.0), 0)
		var to := at + Vector3(0, 1.0, 0)
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)).is_empty():
			var t := clampf(from.distance_to(to) / 14.0, 0.45, 1.1)
			drop_item(id, from, Vector2((to.x - from.x) / t, (to.y - from.y) / t + 13.0 * arena.gravity * t))
			Sound.play("throw", -4.0, 0.06, 1.0, from.x)
			return
	at.y += 1.0
	Fx.arrive(at, Color(1, 0.35, 0.9) if id == "mega" else Color(0.5, 1, 0.6) if id == "heal" else Color(1, 0.82, 0.35))
	var here := epoch
	wait(0.5, func() -> void:
		if epoch == here:
			drop_item(id, at, Vector2(0, 3.5)))


## A safe spot on some floor, away from where things turned up lately.
func _somewhere() -> Vector3:
	var best := Vector3.ZERO
	var most := -INF
	for p in arena.spawn_points(40, _cam_at.y - 8.0 if arena.def.has("tall") else -INF):
		var room := randf() * 7.0
		var near := 14.0
		for o in _lately:
			near = minf(near, o.distance_to(p))
		if room + near > most:
			most = room + near
			best = p
	_lately.append(best)
	if _lately.size() > 4:
		_lately.pop_front()
	return best


# ---- every tick ------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if remote:
		return
	if live:
		round_time += dt
		_tick_drops(dt)
		if rules:
			_tick_coop(dt)
		elif round_time > 75.0:
			# Nobody gets to hide forever.
			for f in players:
				if f.alive():
					f._lose_hp(4.0 * dt, null)
	var b: Array = arena.def.bounds
	for f in fighters:
		var c := f.center()
		if c.y < b[2] - 6.0 or absf(c.x) > b_edge() + 12.0:
			if f.alive():
				if mode == "coop" and f.team == 0 and f.hp > 30.0:
					f.invincible = 0.0
					f._lose_hp(30.0, null)
					f.respawn(rules.way_back())
					continue
				Fx.burst(Vector3(clampf(c.x, -b_edge(), b_edge()), maxf(c.y, b[2]), 0), f.color, 24, 16.0, 0.25, Vector3.UP, 35.0, 0.9, 14.0, true)
				f.die()
			else:
				for l in f.limbs:
					l.linear_velocity = Vector3.ZERO
					l.gravity_scale = 0.0


func _process(dt: float) -> void:
	banner_age += dt / maxf(0.05, Engine.time_scale)
	_elapsed += dt
	if remote:
		var real := dt / maxf(0.05, Engine.time_scale)
		round_time += real if live else 0.0
		replica.show(self, real)
		if not arena:
			return
	else:
		_tick_countdown(dt / maxf(0.05, Engine.time_scale))
	wipe = maxf(0.0, wipe - dt * 2.8)
	if roped:
		_draw_ropes()
	_aim_camera(dt)


func _draw_ropes() -> void:
	while _ropes.size() < (players.size() - 1) * 12:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.055
		c.bottom_radius = 0.055
		c.height = 1.0
		c.radial_segments = 6
		c.material = Toon.make(Color(0.95, 0.8, 0.5), 0.02)
		m.mesh = c
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
		_ropes.append(m)
	for i in players.size() - 1:
		var a := players[i].waist()
		var b := players[i + 1].waist()
		var sag := maxf(0.0, ChainedMode.SLACK - a.distance_to(b)) * 0.42
		var last := a
		for k in 12:
			var t := (k + 1) / 12.0
			var at := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
			var m := _ropes[i * 12 + k]
			var d := at - last
			m.visible = d.length() > 0.001 and d.length() < 4.0
			if m.visible:
				m.global_transform = Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x) - PI * 0.5).scaled_local(Vector3(1, d.length() * 1.06, 1)), (at + last) * 0.5 + Vector3(0, 0, 0.12))
			last = at


func _aim_camera(dt: float) -> void:
	if not arena:
		return
	var b: Array = arena.def.bounds
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for f in fighters:
		if f.team != 0 and arena.def.has("tall"):
			continue
		if not f.alive() and not (f.team == 0 and mode == "coop" and not arena.def.has("tall")) and live:
			continue
		var c := f.center()
		var p := Vector2(clampf(c.x, b[0] - 2, b[1] + 2), clampf(c.y, b[2] + 2, b[3]))
		lo = lo.min(p - Vector2(1.5, 1.6) * f.size)
		hi = hi.max(p + Vector2(1.5, 1.8) * f.size)
	if lo.x == INF:
		lo = Vector2(-6, 0)
		hi = Vector2(6, 6)
	var mid := (lo + hi) * 0.5
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var tan_v := tan(deg_to_rad(camera.fov * 0.5))
	var need := maxf((hi.y - lo.y + 2.4) * 0.5 / tan_v, (hi.x - lo.x + 3.5) * 0.5 / (tan_v * aspect))
	var dist := clampf(need, 32.0 if arena.def.has("tall") else 38.0, 42.0)
	mid = mid.lerp(Vector2((b[0] + b[1]) * 0.5, mid.y + 2.0 if arena.def.has("tall") else 7.8), 0.3 if arena.def.has("tall") else 0.75)
	mid.y -= dist * 0.03
	var want := Vector3(mid.x, mid.y, dist)
	var k := 1.0 - exp(-dt / maxf(0.02, Engine.time_scale) * 4.5)
	if is_instance_valid(focus):
		var c := focus.center()
		want = Vector3(clampf(c.x, b[0], b[1]), clampf(c.y, b[2] + 1.0, b[3]) + 0.4, 17.0)
	_cam_at = _cam_at.lerp(want, k)
	var s := Fx.shake * Fx.shake * 0.55 + Fx.shake * 0.12
	var t := Time.get_ticks_msec() * 0.001
	var jolt := Vector3(sin(t * 61.0) + sin(t * 97.0), sin(t * 71.0) + sin(t * 113.0), 0) * s * 0.5
	camera.position = _cam_at + Vector3(0, dist_lift(), 0) + jolt
	arena.follow(camera.position)
	camera.rotation = Vector3(-0.05, 0, sin(t * 83.0) * s * 0.018)


func dist_lift() -> float:
	return _cam_at.z * 0.05
