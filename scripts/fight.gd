class_name Fight
extends Node3D
## Runs a match: rounds of last-stick-standing, or co-op waves.

signal finished(result: Dictionary)

const COLORS := [Color(1, 0.48, 0.1), Color(0.12, 0.72, 1), Color(0.45, 0.88, 0.2), Color(1, 0.32, 0.72)]
const BOT_NAMES := ["Noodle", "Sir Flops", "Twiggy", "Bendy Wendy", "Limbs McGee", "Captain Wobble", "Knees", "Spaghetti Steve"]
const TRACKS := ["knuckle_sandwich", "elbow_drop", "chicken_dinner"]
const ENEMIES := {
	"thug": {"name": "Thug", "hp": 42.0, "speed": 0.78, "power": 0.6, "skill": 0.15, "style": "brawler", "color": Color(0.5, 0.5, 0.58), "accessory": "band"},
	"ninja": {"name": "Ninja", "hp": 36.0, "speed": 1.08, "power": 0.65, "skill": 0.55, "style": "kicker", "color": Color(0.42, 0.28, 0.6), "accessory": "ninja"},
	"gunner": {"name": "Gunner", "hp": 38.0, "speed": 0.75, "power": 0.55, "skill": 0.25, "style": "brawler", "color": Color(0.55, 0.62, 0.35), "accessory": "helmet"},
	"bruiser": {"name": "Bruiser", "hp": 115.0, "speed": 0.62, "power": 0.8, "skill": 0.35, "style": "grappler", "color": Color(0.62, 0.25, 0.25), "accessory": "band", "size": 1.38},
	"boss": {"name": "MEGA STICKMAN", "hp": 260.0, "speed": 0.66, "power": 0.85, "skill": 0.55, "style": "kicker", "color": Color(0.24, 0.2, 0.3), "accessory": "crown", "size": 2.1, "toughness": 1.6},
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
var boss: Fighter

var _bag: Array = []
var _drop_wait := 3.0
var _to_spawn: Array[String] = []
var _spawn_wait := 0.0
var _over := false
var _reviving := {}
var _cam_at := Vector3(0, 3, 26)
var _elapsed := 0.0


func _ready() -> void:
	Fx.stage = self
	Fx.reset()
	wins.resize(roster.size())
	wins.fill(0)
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.far = 200.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 0.42
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity = 0.55
	add_child(sun)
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
	add_child(we)
	if mode == "coop":
		_build_arena(_next_arena())
		_spawn_players()
		_say("SURVIVE!", Color(1, 0.85, 0.3))
		Sound.say("fight")
		Sound.music("mob_rules")
		live = true
		_wait(2.0, _next_wave)
	else:
		_new_round()


func _wait(seconds: float, then: Callable) -> void:
	get_tree().create_timer(seconds, false, false, true).timeout.connect(func() -> void:
		if is_inside_tree() and not is_queued_for_deletion():
			then.call())


func _say(text: String, tint := Color.WHITE) -> void:
	banner = text
	banner_age = 0.0
	banner_color = tint


# ---- arenas ----------------------------------------------------------------

func _next_arena() -> String:
	if _bag.is_empty():
		for id: String in Arena.ARENAS:
			if mode != "coop" or Arena.ARENAS[id].get("wide", false):
				_bag.append(id)
		_bag.shuffle()
		if arena and _bag[0] == arena.id:
			_bag.reverse()
	return _bag.pop_front()


func _build_arena(id: String) -> void:
	if arena:
		remove_child(arena)
		arena.queue_free()
	for g in ["pickups", "props"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	for c in get_children():
		if c is Shot or c is Peel or c is BlackHole:
			c.queue_free()
	arena = Arena.create(id)
	add_child(arena)
	wipe = 1.0
	_drop_wait = 2.5


func one_way_platforms() -> Array[Dictionary]:
	return arena.thin


func is_icy(f: Fighter) -> bool:
	return arena.surface_under(f).get("type", "") == "ice"


func on_one_way(f: Fighter) -> bool:
	return arena.surface_under(f).get("thin", false)


# ---- fighters --------------------------------------------------------------

func _add_fighter(f: Fighter, at: Vector3) -> void:
	f.match_node = self
	add_child(f)
	f.spawn(at)
	f.face = -signf(at.x) if absf(at.x) > 0.1 else 1.0
	f.died.connect(_on_died)
	fighters.append(f)


func _spawn_players() -> void:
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
		if r.device == null:
			f.brain = AiBrain.new(r.get("skill", 0.6), ["brawler", "kicker", "grappler", "brawler"][i])
		else:
			var h := HumanBrain.new(r.device)
			f.brain = h
			f.hurt.connect(func(_v: Fighter, amount: float) -> void: h.rumble(clampf(amount / 20.0, 0.1, 1.0)))
		if mode == "coop":
			f.max_hp = 150.0
		_add_fighter(f, spots[i])
		players.append(f)


func _clear_fighters() -> void:
	for f in fighters:
		f.remove_from_group("fighters")
		f.queue_free()
	fighters.clear()
	players.clear()


func standing(side_of_players := true) -> int:
	var n := 0
	for f in fighters:
		if f.alive() and (f.team == 0) == side_of_players:
			n += 1
	return n


func _on_died(f: Fighter, killer: Fighter) -> void:
	Fx.word(f.center(), "K.O.!", f.color.lightened(0.3), 1.5)
	if mode == "coop":
		if f.team != 0:
			score += {"Thug": 100, "Ninja": 150, "Gunner": 150, "Bruiser": 300}.get(f.title, 2000)
			if f == boss:
				boss = null
				Fx.slow(1.4, 0.2)
				Sound.say("ko")
				_say("BOSS DOWN!", Color(1, 0.85, 0.2))
				drop_item("heal", Vector3(-3, 9, 0))
				drop_item("mega", Vector3(3, 9, 0))
			elif killer and randf() < 0.12:
				drop_item("heal", f.center() + Vector3(0, 1, 0))
		return
	if not live:
		return
	var left: Array[Fighter] = []
	for o in fighters:
		if o.alive():
			left.append(o)
	if left.size() <= 1:
		live = false
		Fx.slow(1.1, 0.22)
		# Give the survivor a moment: a double K.O. is still possible.
		_wait(1.1, _end_round)


# ---- versus ----------------------------------------------------------------

func _new_round() -> void:
	round_no += 1
	round_time = 0.0
	_clear_fighters()
	_build_arena(_next_arena())
	_spawn_players()
	Sound.music("warm_up" if mode == "demo" else TRACKS[(round_no - 1) / 2 % TRACKS.size()])
	if mode == "demo":
		live = true
		return
	var match_point: bool = wins.max() == target_wins - 1
	_say("FINAL ROUND?" if match_point else arena.def.name.to_upper(), Color(1, 0.95, 0.8))
	_wait(0.9, func() -> void:
		live = true
		_say("FIGHT!", Color(1, 0.8, 0.2))
		Sound.say("fight")
		Sound.play("bell", -4.0, 0.0))


func _end_round() -> void:
	var winner := -1
	for f in players:
		if f.alive():
			winner = f.index
	if mode != "demo":
		if winner >= 0:
			wins[winner] += 1
			_say("%s WINS" % players[winner].title.to_upper(), COLORS[winner].lightened(0.25))
			Sound.say("ko")
		else:
			_say("DOUBLE K.O.!", Color(1, 0.4, 0.4))
			Sound.say("double")
		if winner >= 0 and wins[winner] >= target_wins:
			_over = true
			_wait(2.2, func() -> void:
				Sound.say("win")
				finished.emit({"mode": mode, "winner": winner, "name": roster[winner].name, "wins": wins.duplicate()}))
			return
	_wait(1.7, _new_round)


# ---- co-op -----------------------------------------------------------------

func _next_wave() -> void:
	if _over:
		return
	wave += 1
	if wave > 1 and (wave - 1) % 5 == 0:
		_change_coop_arena()
	for f in players:
		if not f.alive():
			f.revive(0.6)
			f.limbs[0].linear_velocity.y = 6.0
	_to_spawn.clear()
	var crowd := 2 + wave + (players.size() - 1) * 2
	if wave % 5 == 0:
		_to_spawn.append("boss")
		crowd = int(crowd * 0.45)
		_say("MEGA STICKMAN!", Color(1, 0.3, 0.3))
		Sound.say("boss")
		Sound.music("mega")
	else:
		_say("WAVE %d" % wave, Color(1, 0.85, 0.3))
		if wave > 1:
			Sound.say("wave")
		Sound.music("mob_rules")
	Sound.play("wave", -2.0, 0.0)
	var pool: Array[String] = ["thug", "thug", "thug"]
	if wave >= 2: pool.append_array(["ninja", "thug"])
	if wave >= 3: pool.append_array(["gunner", "ninja"])
	if wave >= 4: pool.append_array(["bruiser", "gunner"])
	if wave >= 7: pool.append_array(["bruiser", "ninja", "gunner"])
	for i in crowd:
		_to_spawn.append(pool.pick_random())
	_spawn_wait = 0.8


## Bad guys take turns: only a couple may swing at the same player at once.
func may_attack(f: Fighter, target: Fighter) -> bool:
	if mode != "coop" or f.team == 0 or f == boss:
		return true
	var busy := 0
	for o in fighters:
		if o != f and o.team == f.team and o.alive() and (o.brain as AiBrain).is_attacking(target):
			busy += 1
	return busy < 1 + wave / 4


func _change_coop_arena() -> void:
	for f in fighters.duplicate():
		if f.team != 0:
			fighters.erase(f)
			f.remove_from_group("fighters")
			f.queue_free()
	_build_arena(_next_arena())
	var spots := arena.spawn_points(players.size())
	for i in players.size():
		var f := players[i]
		if f.is_down():
			for b in f.limbs:
				b.position += spots[i] + Vector3(0, 2, 0) - f.center()
				b.reset_physics_interpolation()
		else:
			f.mover.global_position = spots[i]
			f._snap_to_pose()
		f._oneway_ignored.clear()


func _tick_coop(dt: float) -> void:
	_spawn_wait -= dt
	var foes := standing(false)
	var cap := 4 + players.size()
	if not _to_spawn.is_empty() and _spawn_wait <= 0.0 and foes < cap:
		_spawn_enemy(_to_spawn.pop_front())
		_spawn_wait = maxf(0.35, 1.3 - wave * 0.06)
	for f in fighters.duplicate():
		# Sweep up knocked-out enemies so the floor stays clear.
		if f.team != 0 and f.state == Fighter.DEAD and f._state_time > 4.0:
			Fx.burst(f.center(), Color(1, 1, 1), 14, 4.0, 0.18, Vector3.UP, 180.0, 0.6, -2.0, true)
			fighters.erase(f)
			f.remove_from_group("fighters")
			f.queue_free()
	_tick_revives(dt)
	if standing(true) == 0:
		_over = true
		live = false
		Fx.slow(1.2, 0.25)
		_say("GAME OVER", Color(1, 0.35, 0.35))
		Sound.say("gameover")
		_wait(2.8, func() -> void: finished.emit({"mode": mode, "wave": wave, "score": score}))
	elif wave > 0 and _to_spawn.is_empty() and foes == 0 and _spawn_wait < 0.0:
		_spawn_wait = 999.0
		score += wave * 250
		_say("WAVE CLEAR!", Color(0.6, 1, 0.5))
		Sound.play("heal")
		drop_item("heal", Vector3(randf_range(-4, 4), 9, 0))
		_wait(3.0, _next_wave)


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
				Fx.word(d.center(), "BACK UP!", Color(0.5, 1, 0.6), 1.0)
		else:
			_reviving[d] = maxf(0.0, _reviving.get(d, 0.0) - dt)


func revive_progress(f: Fighter) -> float:
	return _reviving.get(f, 0.0)


func _spawn_enemy(kind: String) -> void:
	var e: Dictionary = ENEMIES[kind]
	var f := Fighter.new()
	f.title = e.name
	f.team = 1
	f.index = 10 + randi() % 90
	f.color = e.color
	f.accessory = e.accessory
	f.size = e.get("size", 1.0)
	f.base_size = f.size
	var tougher := 1.0 + (wave - 1) * 0.035
	f.max_hp = e.hp * tougher
	if kind == "boss":
		f.max_hp *= 0.6 + 0.25 * players.size()
		boss = f
	f.speed = e.speed
	f.power = e.power * (1.0 + (wave - 1) * 0.025)
	f.toughness = e.get("toughness", 1.0)
	f.set_meta("no_orbs", true)
	var b := AiBrain.new(minf(0.85, e.skill + wave * 0.02), e.style)
	b.likes_weapons = kind in ["thug", "gunner"] and wave > 1
	f.brain = b
	var spots := arena.spawn_points(6)
	var at: Vector3 = spots.pick_random()
	at.y += 6.5
	_add_fighter(f, at)
	Fx.flash(at + Vector3(0, 1, 0), Color(1, 1, 1, 0.8), 1.4 * f.size, 0.25)
	Sound.play("drop", -9.0)
	if kind == "gunner":
		f.equip(["pistol", "uzi", "shotgun", "banana"].pick_random())


# ---- drops -----------------------------------------------------------------

func drop_item(id: String, at: Vector3) -> void:
	var p := Pickup.make(id)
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


func nearest_pickup(at: Vector3, reach: float) -> Pickup:
	var best: Pickup = null
	var best_d := reach
	for p: Pickup in get_tree().get_nodes_in_group("pickups"):
		if p.is_queued_for_deletion() or not p.is_weapon() or int(p.get_meta("ammo")) <= 0:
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
	_drop_wait = randf_range(4.5, 7.5) if not rush else 1.6
	if get_tree().get_nodes_in_group("pickups").size() >= (5 if not rush else 9):
		return
	var spots := arena.spawn_points(7)
	var at: Vector3 = spots.pick_random()
	var roll := randf()
	var id := Weapons.random_id()
	if roll < 0.07:
		id = "mega"
	elif roll < 0.14:
		id = "heal"
	drop_item(id, Vector3(at.x + randf_range(-1, 1), arena.def.bounds[3] + 0.5, 0))
	Sound.play("drop", -6.0)


# ---- every tick ------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if live:
		round_time += dt
		_tick_drops(dt)
		if mode == "coop":
			_tick_coop(dt)
		elif round_time > 75.0:
			# Nobody gets to hide forever.
			for f in players:
				if f.alive():
					f._lose_hp(4.0 * dt, null)
	var b: Array = arena.def.bounds
	for f in fighters:
		var c := f.center()
		if c.y < b[2] - 6.0 or absf(c.x) > 27.0:
			if f.alive():
				if mode == "coop" and f.team == 0 and f.hp > 30.0:
					f.invincible = 0.0
					f._lose_hp(30.0, null)
					var spots := arena.spawn_points(5)
					f.respawn(spots[2] + Vector3(0, 6, 0))
					Fx.word(f.center(), "-30", Color(1, 0.4, 0.4), 1.0)
					continue
				Fx.burst(Vector3(clampf(c.x, -16, 16), maxf(c.y, b[2]), 0), f.color, 24, 16.0, 0.25, Vector3.UP, 35.0, 0.9, 14.0, true)
				f.die()
			else:
				for l in f.limbs:
					l.linear_velocity = Vector3.ZERO
					l.gravity_scale = 0.0


func _process(dt: float) -> void:
	banner_age += dt / maxf(0.05, Engine.time_scale)
	_elapsed += dt
	wipe = maxf(0.0, wipe - dt * 2.8)
	_aim_camera(dt)


func _aim_camera(dt: float) -> void:
	var b: Array = arena.def.bounds
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for f in fighters:
		if not f.alive() and not (f.team == 0 and mode == "coop") and live:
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
	var dist := clampf(need, 13.0, 31.0)
	mid = mid.lerp(Vector2((b[0] + b[1]) * 0.5, 2.6), 0.3)
	mid.y -= dist * 0.03
	var want := Vector3(mid.x, mid.y, dist)
	var k := 1.0 - exp(-dt / maxf(0.2, Engine.time_scale) * 4.5)
	_cam_at = _cam_at.lerp(want, k)
	var s := Fx.shake * Fx.shake * 0.55 + Fx.shake * 0.12
	var t := Time.get_ticks_msec() * 0.001
	var jolt := Vector3(sin(t * 61.0) + sin(t * 97.0), sin(t * 71.0) + sin(t * 113.0), 0) * s * 0.5
	camera.position = _cam_at + Vector3(0, dist_lift(), 0) + jolt
	camera.rotation = Vector3(-0.07, 0, sin(t * 83.0) * s * 0.018)


func dist_lift() -> float:
	return _cam_at.z * 0.07
