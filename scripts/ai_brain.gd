class_name AiBrain
extends RefCounted
## Computer fighter. Finds a path between platforms, then boxes or shoots.

## 0 is a punchbag, 1 blocks and reacts like a good player.
var skill := 0.6
var likes_weapons := true
var style := "brawler"  # brawler, kicker, grappler

var _target: Fighter
var _retarget := 0.0
var _wait := 0.6
var _combo_left := 0
var _combo_gap := 0.0
var _guard := 0.0
var _seen_attack := false
var _air_wait := 0.0
var _path_age := 0.0
var _next := {}
var _goal_surface := {}
var _aim_error := 0.0
var _stuck := 0.0
var _last_x := 0.0
var _weave := 0.0
var _committed := 0.0
var _pushing := false
## True while mid-jump toward a platform that is still within reach.
var _making_it := false
var _shop_time := 0.0
var _shop_ban := 0.0
## Ledge being aimed for while falling. Kept until landing, so as not to dither.
var _rescue := {}
var _epoch := 0
var _rope_time := 0.0
## How this bot came in: "ledge", "rope" or "", until it is properly in the fight.
var _arrive := ""
var _arrive_time := 0.0
## Decisions are made every few ticks, and held in between.
var _last := Ctl.new()
var _owed := 0.0
var _skipped := 0
var _was_state := -1
## A rope this bot has decided to swing on, and how long it still wants to.
var _rope := {}
var _rope_wish := 0.0
var _rope_ban := randf_range(1.0, 6.0)
## A switch this bot is on its way to throw, and when it next feels like it.
var _lever := {}
var _lever_ban := randf_range(4.0, 25.0)
## Above zero while lying flat to shoot.
var _duck := 0.0
var _burst := 0.0
var _rest := 0.0
var _seen_at := {}
var _seen_time := 0.0
## Where the platform it wants to reach is heading.
var _drift := Vector3.ZERO


func _init(how_good := 0.6, how := "brawler") -> void:
	skill = how_good
	style = how
	_wait = randf_range(0.3, 0.9)


## Tells a bot that it starts out of sight, on its way in.
func arrive(how: String) -> void:
	_arrive = how
	_arrive_time = 0.0


func think(f: Fighter, c: Ctl, dt: float) -> void:
	_owed += dt
	_skipped += 1
	var fight: Fight = f.match_node
	if fight and _skipped < fight.bot_pace() and f.state == _was_state:
		c.move = _last.move
		c.aim = _last.aim
		c.jump_held = _last.jump_held
		c.punch_held = _last.punch_held
		c.block = _last.block
		c.grab_held = _last.grab_held
		return
	_was_state = f.state
	_decide(f, c, _owed)
	if fight and fight.arena and f.state == Fighter.FREE and not f.on_floor and _rope.is_empty() and _arrive == "" and f.mover.velocity.y < 5.0 \
			and not fight.arena.surface_at(f.mover.global_position, 14.0).is_empty():
		# Hands off the ropes on the way past, unless there is nothing below.
		c.jump_held = false
	_owed = 0.0
	_skipped = 0
	_last.move = c.move
	_last.aim = c.aim
	_last.jump_held = c.jump_held
	_last.punch_held = c.punch_held
	_last.block = c.block
	_last.grab_held = c.grab_held


## A chance per tick, whatever number of ticks there are between decisions.
func _often(chance: float) -> bool:
	return randf() < chance * _owed * 120.0


func _decide(f: Fighter, c: Ctl, dt: float) -> void:
	var fight: Fight = f.match_node
	if not fight or not fight.live:
		return
	_making_it = false
	if fight.epoch != _epoch:
		# New arena: forget every platform of the old one.
		_epoch = fight.epoch
		_next = {}
		_goal_surface = {}
		_rescue = {}
		_path_age = 0.0
		_rope = {}
		_lever = {}
		_seen_at = {}
	_retarget -= dt
	_wait -= dt
	_combo_gap -= dt
	_guard -= dt
	_air_wait -= dt
	_weave += dt
	_committed -= dt
	_rope_ban -= dt
	if _arrive != "" and _come_in(f, c, fight, dt):
		return
	if _retarget <= 0.0 or not is_instance_valid(_target) or not _target.alive():
		_retarget = randf_range(0.3, 0.6)
		_target = _pick_target(f)
		_aim_error = randfn(0.0, lerpf(0.22, 0.05, skill))
	var errand: Variant = fight.errand(f)
	if not _target and f.state in [Fighter.HANG, Fighter.CLAMBER, Fighter.SWING]:
		c.move.y = 1.0
		if f.state == Fighter.SWING:
			_swing(f, c, errand if errand != null else Vector3.ZERO, dt)
		return
	if not _target:
		if errand != null:
			_travel(f, c, fight, errand, dt)
			fight.rules.nudge(f, c)
			_stay_safe(f, c, fight)
		return
	if f.state == Fighter.HELD:
		c.punch = _often(0.02 + skill * 0.07)
		return
	if f.state == Fighter.HOLD:
		_grapple(f, c)
		return
	if f.state in [Fighter.HANG, Fighter.CLAMBER]:
		c.move.y = 1.0
		return
	if f.state == Fighter.SWING:
		_swing(f, c, _target.center(), dt)
		return

	var me := f.mover.global_position
	var foe := _target.center()
	foe.y -= _target.middle()
	var gap := foe - me
	var goal := foe
	var armed := f.weapon != ""
	var gun: bool = armed and not Weapons.DEFS[f.weapon].get("melee", false)

	if errand != null and (absf(gap.x) > 2.4 or absf(gap.y) > 1.6 or f.weapon == "loot" and absf(gap.x) > 1.4):
		_travel(f, c, fight, errand, dt)
		fight.rules.nudge(f, c)
		_stay_safe(f, c, fight)
		return

	_shop_ban -= dt
	if _shop_time > 5.0:
		# Been after that weapon for ages and it is clearly out of reach.
		_shop_time = 0.0
		_shop_ban = 5.0
	if likes_weapons and not armed and absf(gap.x) > 2.2 and _shop_ban <= 0.0:
		var w: Pickup = fight.nearest_pickup(f.center(), 12.0, false)
		if w and w.global_position.y < me.y + 9.0:
			goal = w.global_position
			_shop_time += dt
			if f.center().distance_to(w.global_position) < 1.5 * f.size:
				c.grab = _often(0.2)
	if gun and _can_see(f, _target.center()):
		_shoot(f, c, gap, dt)
		_stay_safe(f, c, fight)
		return
	if gun and f.ammo <= 0 and f.state == Fighter.FREE:
		# Empty, and nobody in sight to throw it at.
		c.grab = _often(0.1)

	if _tempted(f, fight.arena, absf(gap.x), dt):
		c.move.x = signf(_lever.at.x - me.x) if absf(_lever.at.x - me.x) > 0.5 else 0.0
		c.grab = c.move.x == 0.0 and _often(0.1)
		_stay_safe(f, c, fight)
		return
	_travel(f, c, fight, goal, dt)
	var close := 1.25 * f.size
	if absf(gap.y) < 1.5 * f.size and absf(gap.x) < close + 0.5:
		_brawl(f, c, gap, close)
	_stay_safe(f, c, fight)


## Over the edge of the ground, or down a rope. Returns true while still at it.
func _come_in(f: Fighter, c: Ctl, fight: Fight, dt: float) -> bool:
	_arrive_time += dt
	if f.on_floor and f.state == Fighter.FREE or _arrive_time > 4.0 or not f.state in [Fighter.FREE, Fighter.HANG, Fighter.CLAMBER, Fighter.SWING]:
		_arrive = ""
		return false
	if _arrive == "ledge":
		c.move = Vector2(-signf(f.center().x), 1.0)
		return true
	if f.state != Fighter.SWING:
		# Drop in once the rope has been let go of.
		c.jump_held = _arrive_time < 0.5
		return _arrive_time < 0.5
	c.move.y = -1.0
	var r := f.on_rope
	var feet := f.mover.global_position
	if f.grip > r.length - 0.4 or not fight.arena.surface_at(feet, 1.6).is_empty():
		if fight.arena.surface_at(feet, 11.0).is_empty():
			# Nothing down there, so swing across instead.
			_arrive = ""
			_rope_time = 0.0
			return false
		c.jump = true
	return true


## Works up a swing and lets go on the way toward the target.
func _swing(f: Fighter, c: Ctl, goal: Vector3, dt: float) -> void:
	if f._state_time < 0.05:
		_rope_time = 0.0
		_rope = {}
		_rope_ban = randf_range(4.0, 10.0)
	_rope_time += dt
	var v: float = f.on_rope.v
	c.move.x = signf(v) if absf(v) > 0.15 else signf(goal.x - f.center().x)
	c.jump_held = true
	var on := v * (goal.x - f.center().x) > 0.0
	if on and absf(v) * f.grip > 5.0 and f.on_rope.a * v > 0.1 or _rope_time > 2.6:
		var way := signf(goal.x - f.center().x)
		# Hold on for the next swing rather than let go over a pit.
		if _rope_time < 5.0 and fight_floor(f, way).is_empty():
			return
		c.jump = true
		c.move.x = way


## What a jump off a rope would land on, roughly.
func fight_floor(f: Fighter, way: float) -> Dictionary:
	var arena: Arena = f.match_node.arena
	var from := f.mover.global_position
	for reach: float in [4.0, 6.5, 2.0]:
		var s := arena.surface_at(from + Vector3(way * reach, 0.5, 0), 12.0)
		if not s.is_empty():
			return s
	return {}


func is_attacking(who: Fighter) -> bool:
	return _committed > 0.0 and _target == who


func _pick_target(f: Fighter) -> Fighter:
	var best: Fighter = null
	var score := INF
	var rules: CoopMode = f.match_node.rules if f.team != 0 else null
	for o: Fighter in f.get_tree().get_nodes_in_group("fighters"):
		if o == f or o.team == f.team or not o.alive():
			continue
		var d := o.center() - f.center()
		var s := absf(d.x) + absf(d.y) * 1.7 + (0.0 if o != _target else -2.0) + randf() * 2.0
		if rules:
			s += rules.bias(f, o)
		if s < score:
			score = s
			best = o
	return best


func _can_see(f: Fighter, at: Vector3) -> bool:
	# Looking is a ray cast, so look about twelve times a second.
	if _weave - _seen_time < 0.08 and not _seen_at.is_empty() and _seen_at.who == _target:
		return _seen_at.yes
	var q := PhysicsRayQueryParameters3D.create(f.center() + Vector3(0, 0.2, 0), at, Layers.WORLD)
	var hit := f.get_world_3d().direct_space_state.intersect_ray(q)
	# Paper and glass walls are no protection: shoot straight through.
	var yes: bool = hit.is_empty() or hit.collider.has_meta("part") and hit.collider.get_meta("part").wall and hit.collider.get_meta("part").stuff in ["paper", "glass"]
	_seen_at = {"who": _target, "yes": yes}
	_seen_time = _weave
	return yes


## How far away each kind of shot is still worth its bullet.
const RANGE := {"shotgun": 7.5, "banana": 10.0, "chicken": 10.0, "blackhole": 7.0, "glove": 11.0, "uzi": 13.0, "pistol": 17.0}


## Every bullet counts: short bursts, only in range, and the empty gun gets thrown.
func _shoot(f: Fighter, c: Ctl, gap: Vector3, dt: float) -> void:
	var to := _target.center() - f.center() - Vector3(0, 0.0 if _target.prone else 0.2, 0)
	var a := atan2(to.y, to.x) + _aim_error * (1.0 + 0.4 * sin(_weave * 3.0))
	c.aim = Vector2(cos(a), sin(a))
	var dist := absf(gap.x)
	var reach: float = RANGE.get(f.weapon, 24.0)
	_burst -= dt
	_rest -= dt
	if style == "sniper" and dist > 4.0:
		c.move.x = 0.0
	elif dist < 3.0 and f.ammo > 0:
		c.move.x = -signf(gap.x)
	elif dist > minf(11.0, reach * 0.8) or f.ammo <= 0:
		c.move.x = signf(gap.x)
	else:
		c.move.x = 0.5 * signf(sin(_weave * 1.7))
	_duck -= dt
	if absf(gap.y) < 1.0 and dist > 5.0 and _target.weapon != "" and _duck < -3.0 and _often(0.004 + skill * 0.008):
		_duck = randf_range(0.7, 1.6)
	if _duck > 0.0:
		# Flat on the floor, under whatever is coming.
		c.move = Vector2(0, -1)
	if dist < 1.3 and absf(gap.y) < 1.5 and _wait <= 0.0:
		c.kick = true
		_wait = 0.6
		return
	if f.ammo <= 0:
		# Nothing left in it but the weight.
		c.punch = to.length() < 7.0 and _wait <= 0.0
		return
	if to.length() > reach or _target.is_down() and randf() < 0.9 or _target.invincible > 0.0:
		_wait = maxf(_wait, 0.1)
		return
	if Weapons.DEFS[f.weapon].get("auto", false):
		if _rest <= 0.0:
			_burst = lerpf(0.22, 0.45, skill) * randf_range(0.8, 1.3)
			_rest = _burst + lerpf(1.3, 0.55, skill) * randf_range(0.8, 1.3)
		c.punch_held = _burst > 0.0
	elif _wait <= 0.0:
		c.punch = true
		_wait = (2.2 if style == "sniper" else lerpf(0.95, 0.35, skill)) * randf_range(0.8, 1.3)


func _grapple(f: Fighter, c: Ctl) -> void:
	c.move.x = f.face * 0.5
	if _wait > 0.0:
		return
	_wait = 0.25
	if randf() < 0.55:
		c.punch = true
	else:
		c.move = [Vector2(f.face, 0.2), Vector2(-f.face, 0.2), Vector2(0, 1)].pick_random()
		c.kick = true


func _brawl(f: Fighter, c: Ctl, gap: Vector3, close: float) -> void:
	# React to an incoming swing by covering up.
	var swinging := _target.state == Fighter.ATTACK and _target.face * gap.x < 0.0
	if swinging and not _seen_attack and randf() < skill * 0.75:
		_guard = randf_range(0.25, 0.5)
	_seen_attack = swinging
	if _guard > 0.0 and _combo_left == 0:
		c.block = true
		c.move = Vector2(signf(gap.x) * 0.2, 0)
		return
	if absf(gap.x) < close * 0.6:
		c.move.x = 0.0
	if _combo_left > 0:
		c.move.x = signf(gap.x) * 0.4
		if _combo_gap <= 0.0:
			_combo_left -= 1
			_combo_gap = 0.17
			if _combo_left == 0 and style == "kicker":
				c.kick = true
			else:
				c.punch = true
		return
	if _wait > 0.0:
		# Circle just outside range between attacks.
		if absf(gap.x) < close * 1.1:
			c.move.x = -signf(gap.x) * (0.5 + 0.4 * sin(_weave * 5.0))
		return
	if not (f.match_node as Fight).may_attack(f, _target):
		# Not this one's turn: give the others room, and crowd round at a distance.
		c.move.x = -signf(gap.x) * (0.8 if absf(gap.x) < close * (1.2 + 0.25 * (f.index % 4)) else 0.0)
		_wait = 0.2
		return
	_committed = 0.7
	_wait = lerpf(1.3, 0.32, skill) * randf_range(0.7, 1.4)
	c.move.x = signf(gap.x) * 0.4
	var roll := randf()
	if _target.prone and not f.prone:
		# Down there only a low kick or a hammer blow gets to them.
		if roll < 0.5:
			c.move = Vector2(0, -1)
			c.kick = true
		else:
			c.punch = true
	elif _target.blocking and roll < 0.55:
		c.grab = f.weapon == ""
		c.punch = f.weapon != ""
	elif style == "grappler" and roll < 0.45 and f.weapon == "":
		c.grab = true
	elif style == "kicker" and roll < 0.7:
		_random_kick(f, c)
	elif roll < 0.55:
		_combo_left = randi_range(1, 3)
		_combo_gap = 0.0
	elif roll < 0.85:
		_random_kick(f, c)
	elif roll < 0.93:
		c.move = Vector2(0, 1)
		c.punch = true
	else:
		c.grab = f.weapon == ""


func _random_kick(f: Fighter, c: Ctl) -> void:
	c.kick = true
	var r := randf()
	if r < 0.25:
		c.move = Vector2(0, -1)
	elif r < 0.5:
		c.move = Vector2(0, 1)
	elif r < 0.65 and f.on_floor:
		c.kick = false
		c.jump = true
		_combo_left = 1
		_combo_gap = 0.16


## Walks and jumps toward a point, going platform by platform.
func _travel(f: Fighter, c: Ctl, fight: Fight, goal: Vector3, dt: float) -> void:
	var arena := fight.arena
	var me := f.mover.global_position
	var here := arena.surface_under(f, 0.6)
	_path_age -= dt
	if not here.is_empty() and (f.on_floor or here.type == "bounce") and _path_age <= 0.0:
		_path_age = 0.25
		_goal_surface = arena.surface_at(goal + Vector3(0, 0.3, 0), 12.0)
		if _goal_surface.is_empty():
			# Someone is teetering on an edge, or out over a pit.
			_goal_surface = _landing(arena, goal)
		_next = _step_toward(arena, here, _goal_surface, f.size < 1.5)
		_track(arena)
	if _ride(f, c, arena, goal, dt):
		return
	if f.on_floor:
		_stuck = _stuck + dt if absf(me.x - _last_x) < 0.02 and _pushing else 0.0
		_last_x = me.x
		_rescue = {}
	if here.is_empty() and f.on_floor:
		var ledge := _landing(arena, me)
		c.move.x = signf((arena.center_x(ledge) if not ledge.is_empty() else goal.x) - me.x)
		return
	if _next.is_empty() or (f.on_floor and _next.body == here.get("body")):
		# Same platform: just walk over.
		var dx := goal.x - me.x
		c.move.x = signf(dx) if absf(dx) > 0.7 else 0.0
		if _stuck > 0.25 and f.on_floor:
			# Something is in the way: go through a wall, hop over or boot anything else.
			if _wall_ahead(arena, me, c.move.x):
				c.punch = true
				_stuck = 0.1
				return
			if randf() < 0.6:
				c.jump = true
			else:
				c.kick = true
			_stuck = -0.3
		return
	if _stuck > 0.25 and f.on_floor and _wall_ahead(arena, me, _last.move.x):
		c.move.x = _last.move.x
		c.punch = true
		_stuck = 0.1
		return
	# Aim for where a moving platform is going to be.
	var top := arena.top_of(_next) + clampf(_drift.y, -4.0, 4.0) * 0.2
	var cx := arena.center_x(_next) + clampf(_drift.x, -5.0, 5.0) * 0.4
	var half: float = _next.w * 0.5
	var over := absf(me.x - cx) < half - 0.3
	var toward := signf(cx - me.x)
	if f.on_floor:
		var rise := top - me.y
		if rise > 0.5:
			if _next.thin:
				# Get underneath and jump up through it.
				c.move.x = 0.0 if over else toward
				if absf(me.x - cx) < half + 1.6:
					c.jump = _air_wait <= 0.0
			else:
				c.move.x = toward
				var edge_gap := absf(me.x - cx) - half
				if edge_gap < 2.6 or _at_edge(arena, here, me.x, toward):
					c.jump = _air_wait <= 0.0
		elif over:
			if here.get("thin", false):
				c.jump = _air_wait <= 0.0
				c.move.y = -1.0 if c.jump else 0.0
			else:
				c.move.x = signf(goal.x - me.x + 0.01)
		else:
			c.move.x = toward
			var level_gap := absf(me.x - cx) - half
			if _at_edge(arena, here, me.x, toward) and level_gap > 1.0:
				c.jump = _air_wait <= 0.0
		if c.jump:
			_air_wait = 0.35
			c.jump_held = true
	elif not _rescue.is_empty():
		var lx := arena.center_x(_rescue)
		c.jump_held = true
		c.move.x = signf(lx - me.x) if absf(me.x - lx) > _rescue.w * 0.5 - 0.8 else 0.0
	else:
		c.jump_held = true
		c.move.x = 0.0 if over and me.y > top - 0.5 and absf(me.x - cx) < half - 0.6 else toward
		var lift := maxf(0.0, f.mover.velocity.y)
		var reach := me.y + lift * lift / (52.0 * arena.gravity) + (2.5 / arena.gravity if f._air_jumps > 0 else 0.0)
		_making_it = reach >= top - 0.2
		if not _making_it:
			# That jump is not going to make it, so land on whatever is nearest.
			var land := _landing(arena, me)
			if not land.is_empty():
				_rescue = land
				var lx := arena.center_x(land)
				c.move.x = signf(lx - me.x) if absf(me.x - lx) > land.w * 0.5 - 0.8 else 0.0
				_air_wait = 0.1
		if f.mover.velocity.y < 0.5 and _air_wait <= 0.0 and (me.y < top + 0.1 or not over and me.y < top + 1.0):
			c.jump = true
			_air_wait = 0.5


## Whether to go and throw a switch on this floor, for the mischief of it.
func _tempted(f: Fighter, arena: Arena, foe_away: float, dt: float) -> bool:
	_lever_ban -= dt
	if not _lever.is_empty():
		if _lever.wait <= 0.0 and _lever_ban > 0.0 and f.state == Fighter.FREE and absf(_lever.at.y - f.mover.global_position.y) < 0.8:
			return true
		_lever = {}
		_lever_ban = randf_range(15.0, 40.0)
		return false
	if _lever_ban > 0.0 or skill < 0.2 or f.weapon != "" or not f.on_floor or foe_away < 3.0:
		return false
	_lever_ban = 1.0
	for w in arena.switches:
		var d: Vector3 = w.at - f.mover.global_position
		if w.wait <= 0.0 and absf(d.y) < 0.6 and absf(d.x) < 8.0 and not arena.surface_at(f.mover.global_position + d * 0.5, 0.6).is_empty():
			_lever = w
			# Gives up after this long.
			_lever_ban = 3.0
			return true
	return false


## Works out how fast the next platform is moving.
func _track(arena: Arena) -> void:
	_drift = Vector3.ZERO
	if _next.is_empty():
		return
	var opt: Dictionary = _next.opt
	if not (_next.type in ["move", "swing", "orbit"] or opt.has("by")):
		return
	var v := PhysicsServer3D.body_get_state(_next.body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY) as Vector3
	_drift = Vector3(v.x, v.y, 0)


## Whether a wall that can be broken is right in front.
func _wall_ahead(arena: Arena, me: Vector3, way: float) -> bool:
	for part in arena.parts:
		if part.wall and part.gone <= 0.0:
			var at: Vector3 = part.body.global_position
			if absf(at.y - me.y - 1.0) < part.size.y * 0.5 + 0.8 and (at.x - me.x) * way > 0.0 and absf(at.x - me.x) < 1.2:
				return true
	return false


## Now and then the quickest way across is on a rope. Returns true while going for one.
func _ride(f: Fighter, c: Ctl, arena: Arena, goal: Vector3, dt: float) -> bool:
	var me := f.mover.global_position
	if _rope.is_empty():
		if _rope_ban > 0.0 or not f.on_floor or f.size > 1.5 or arena.ropes.is_empty():
			return false
		_rope_ban = randf_range(1.0, 3.0)
		var lost: bool = _next.is_empty() and not _goal_surface.is_empty() and _goal_surface.body != arena.surface_under(f, 0.6).get("body")
		if not lost and (absf(goal.x - me.x) < 7.0 or randf() > 0.35):
			return false
		for r in arena.ropes:
			var dx: float = r.at.x - me.x
			var low: float = r.at.y - r.length
			if dx * (goal.x - me.x) > 0.0 and absf(dx) < 5.0 and low > me.y - 1.0 and low < me.y + 4.6 and r.at.y > me.y + 4.0 and r.riders.size() < 2:
				_rope = r
				_rope_wish = 2.0
				break
		if _rope.is_empty():
			return false
	_rope_wish -= dt
	if _rope_wish <= 0.0:
		_rope = {}
		_rope_ban = 5.0
		return false
	var tail := arena.rope_point(_rope, _rope.length - 0.2)
	var dx := tail.x - me.x
	c.move.x = clampf(dx * 1.5, -1.0, 1.0)
	c.jump_held = true
	if f.on_floor:
		var edge := _at_edge(arena, arena.surface_under(f, 0.6), me.x, signf(dx))
		c.jump = _air_wait <= 0.0 and (absf(dx) < 1.6 or edge)
	else:
		_making_it = true
		c.jump = _air_wait <= 0.0 and f.mover.velocity.y < 1.0 and me.y + 1.5 < tail.y + 0.4
	if c.jump:
		_air_wait = 0.35
	return true


func _landing(arena: Arena, at: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for s in arena.surfaces:
		if arena.top_of(s) > at.y + 0.9:
			continue
		var d := maxf(0.0, absf(arena.center_x(s) - at.x) - s.w * 0.5) + (at.y - arena.top_of(s)) * 0.2
		if d < best_d:
			best_d = d
			best = s
	return best


func _at_edge(arena: Arena, s: Dictionary, x: float, dir: float) -> bool:
	if s.is_empty():
		return false
	return (x - arena.center_x(s)) * dir > s.w * 0.5 - 0.75


## Breadth-first search over platforms that can be reached by a jump or drop.
func _step_toward(arena: Arena, from: Dictionary, to: Dictionary, nimble := true) -> Dictionary:
	if to.is_empty() or from.body == to.body:
		return {}
	var queue: Array[Dictionary] = [from]
	var came := {from.body: {}}
	while not queue.is_empty():
		var s: Dictionary = queue.pop_front()
		if s.body == to.body:
			while came[s.body].body != from.body:
				s = came[s.body]
			return s
		for n in arena.surfaces:
			if came.has(n.body):
				continue
			var rise := arena.top_of(n) - arena.top_of(s)
			var gap: float = absf(arena.center_x(n) - arena.center_x(s)) - (n.w + s.w) * 0.5
			# Hands reach a good way higher than feet, but giants cannot climb.
			if rise < (5.8 if nimble else 4.9) / arena.gravity and gap < 7.5 - maxf(0.0, rise) * 0.7:
				came[n.body] = s
				queue.append(n)
	return {}


## Overrides everything else to avoid pits, lava and saws.
func _stay_safe(f: Fighter, c: Ctl, fight: Fight) -> void:
	var arena := fight.arena
	var me := f.mover.global_position
	if f.on_floor:
		var ahead := me + Vector3(signf(c.move.x) * 0.9 + f.mover.velocity.x * 0.1, 0.2, 0)
		if absf(c.move.x) > 0.1 and not c.jump and arena.surface_at(ahead, 9.0).is_empty():
			c.move.x = 0.0
			if absf(f.mover.velocity.x) > 3.0:
				c.move.x = -signf(f.mover.velocity.x)
	elif not _making_it and arena.surface_at(me + Vector3(f.mover.velocity.x * 0.15, 0.2, 0), 14.0).is_empty():
		# Over a pit: head for the closest ledge and save the double jump.
		var best := _rescue
		var best_d := INF if best.is_empty() else -INF
		for s in arena.surfaces:
			var d := maxf(0.0, absf(arena.center_x(s) - me.x) - s.w * 0.5) + maxf(0.0, arena.top_of(s) - me.y) * 0.8
			if d < best_d:
				best_d = d
				best = s
		_rescue = best
		if not best.is_empty():
			c.move.x = signf(arena.center_x(best) - me.x)
			c.jump_held = true
			if f.mover.velocity.y < -2.0 and me.y < arena.top_of(best) + 0.6 and _air_wait <= 0.0:
				c.jump = true
				_air_wait = 0.4
			if c.kick:
				c.kick = false
	_pushing = absf(c.move.x) > 0.5
	if f.on_floor and absf(c.move.x) < 0.3 and not c.jump:
		# Do not dawdle on a floor that is about to give way.
		var under := arena.surface_under(f)
		if under.has("part") and under.part.hp < under.part.max * 0.35:
			c.move.x = signf(me.x - arena.center_x(under) + 0.01)
	if f.on_floor and arena.press_over(me + Vector3(signf(c.move.x) * 0.6, 0, 0)):
		# Not under there, not now.
		if arena.press_over(me):
			c.move.x = signf(c.move.x) if absf(c.move.x) > 0.1 else 1.0
		else:
			c.move.x = 0.0
	# Now and then a bot cannot resist a switch.
	if skill > 0.2 and _often(0.004) and f.state == Fighter.FREE and f.weapon == "":
		for w in arena.switches:
			if absf(w.at.x - me.x) < 0.9 and absf(w.at.y - me.y) < 0.6 and not c.punch and not c.kick:
				c.grab = true
	for s in arena.saw_positions():
		var d: Vector3 = s - f.center()
		if absf(d.x) > 3.2 or d.y > 1.9 or d.y < -4.0:
			continue
		if f.on_floor:
			if d.y < -1.9:
				continue
			# Hop over it, on toward wherever this bot was going.
			var on := signf(c.move.x) if absf(c.move.x) > 0.1 else -signf(d.x)
			c.move.x = on
			if (absf(d.x) < 2.4 or on == signf(d.x)) and _air_wait <= 0.0:
				c.jump = true
				_air_wait = 0.4
			c.jump_held = true
		elif f.mover.velocity.y < 0.0 and d.y > -2.2 and _air_wait <= 0.0:
			# Coming down on top of it.
			c.jump = true
			_air_wait = 0.4
