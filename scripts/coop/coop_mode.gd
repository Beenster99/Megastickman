class_name CoopMode
extends RefCounted
## The rules of one co-op mode. The base class knows how to run waves of bad
## guys; each mode changes the parts that make it different.

## In menu order. "blurb" is shown in the lobby.
const MODES := {
	"survival": {"name": "Survival", "blurb": "Endless waves of bad guys, with a giant boss every fifth wave"},
	"chicken": {"name": "Golden Chicken", "blurb": "Foxes want the Golden Chicken. Guard it for eight waves and it lays weapons for you"},
	"climb": {"name": "Lava Climb", "blurb": "The lava is rising. Fight your way up to the helicopter, and bring your friends"},
	"chained": {"name": "Chained Together", "blurb": "You are tied together with stretchy rope. Pull it tight and trip up a whole gang"},
	"heist": {"name": "Stick Heist", "blurb": "Grab the loot, whack the guards with it and get it to the van before time runs out"},
	"bossrush": {"name": "Boss Rush", "blurb": "Five big bosses in a row, each with a nasty trick. Beat the clock"},
}

var fight: Fight
var _to_spawn: Array[String] = []
var _spawn_wait := 0.0
var _gang := 0
var _gang_how := ""


static func make(id: String) -> CoopMode:
	match id:
		"chicken": return ChickenMode.new()
		"climb": return ClimbMode.new()
		"chained": return ChainedMode.new()
		"heist": return HeistMode.new()
		"bossrush": return BossRushMode.new()
	return SurvivalMode.new()


# ---- what a mode can change ------------------------------------------------

## Builds the first arena, brings the players in and starts the action.
func begin() -> void:
	pass


func tick(dt: float) -> void:
	tick_waves(dt)


## A fighter was knocked out. The score has already been counted.
func died(_f: Fighter, _killer: Fighter) -> void:
	pass


## Someone who fell out of the arena is about to be put back.
func way_back() -> Vector3:
	return fight.arena.spawn_points(5)[2] + Vector3(0, 6, 0)


## Added to how attractive a target looks to a bad guy. Lower is tastier.
func bias(_by: Fighter, _target: Fighter) -> float:
	return 0.0


## Somewhere a friendly bot should go instead of chasing, or null.
func errand(_f: Fighter) -> Variant:
	return null


## Called after a friendly bot has decided what to do, to add the job of the mode.
func nudge(_f: Fighter, _c: Ctl) -> void:
	pass


## How many bad guys may swing at the same player at once.
func turns() -> int:
	return mini(4, 1 + fight.wave / 4)


func on_wave(n: int) -> void:
	fight.say("WAVE %d" % n, Color(1, 0.85, 0.3))
	if n > 1:
		Sound.say("wave")


func on_clear() -> void:
	fight.say("WAVE CLEAR!", Color(0.6, 1, 0.5))
	fight.drop_item("heal", Vector3(randf_range(-8, 8), fight.sky() - 2.0, 0))


func line_up(n: int) -> Array[String]:
	return crowd(budget(n), n)


## What the results screen says when everyone is down.
func epitaph() -> String:
	return "You reached wave %d" % fight.wave


# ---- waves -----------------------------------------------------------------

## What each kind of bad guy costs. Waves are bought with a budget, so a horde
## of runts is about as hard as a few bruisers.
const COST := {"runt": 0.5, "cub": 0.5, "thug": 1.0, "fox": 1.0, "guard": 1.0, "batter": 1.4, "ninja": 1.5, "vixen": 1.5, "gunner": 1.7, "sniper": 2.0, "bruiser": 2.8, "bigfox": 2.8}
## Kinds of wave: the wave they start at, who comes, and how they like to come in.
const FLAVOURS := {
	"mixed": {"from": 1, "who": ["thug", "thug", "runt", "runt", "batter", "ninja", "gunner", "bruiser"], "how": ["", "ledge", "rope"]},
	"swarm": {"from": 2, "who": ["runt", "runt", "runt", "runt", "runt", "thug"], "how": ["ledge", ""]},
	"ninjas": {"from": 4, "who": ["ninja", "ninja", "ninja", "runt"], "how": ["rope"]},
	"brawl": {"from": 3, "who": ["batter", "batter", "thug", "thug"], "how": ["ledge", "ledge", ""]},
	"firing squad": {"from": 6, "who": ["gunner", "gunner", "sniper", "runt", "runt"], "how": ["", "rope"]},
	"heavies": {"from": 7, "who": ["bruiser", "bruiser", "runt", "runt", "runt"], "how": [""]},
}
const FIRST_SEEN := {"batter": 2, "ninja": 2, "gunner": 3, "bruiser": 4, "sniper": 6}

var _flavour := "mixed"
var _hows := ["", "ledge", "rope"]
var _far := {}


func budget(n: int) -> float:
	return minf(4.0 + n * 1.9, 32.0) * (0.55 + 0.45 * fight.players.size())


func crowd(money: float, n: int) -> Array[String]:
	var last := _flavour
	_flavour = "mixed"
	if n % 2 == 0 or n > 8:
		var choice := FLAVOURS.keys().filter(func(k: String) -> bool: return FLAVOURS[k].from <= n and k != last)
		_flavour = choice.pick_random()
	_hows = FLAVOURS[_flavour].how
	return shop(FLAVOURS[_flavour].who, money, n)


## Fills a wave from a list of kinds until the money is gone.
func shop(who: Array, money: float, n: int) -> Array[String]:
	var pool := who.filter(func(k: String) -> bool: return FIRST_SEEN.get(k, 0) <= n)
	var out: Array[String] = []
	var snipers := 0
	while money > 0.0 and out.size() < 60:
		var kind: String = pool.pick_random()
		if kind == "sniper":
			snipers += 1
			if snipers > 2:
				continue
		out.append(kind)
		money -= COST[kind]
	return out


## How many may be on their feet at once.
func room() -> int:
	return mini(Fight.MAX_FOES, 5 + fight.wave / 2 + fight.players.size() * 2)


func next_wave() -> void:
	if fight.over:
		return
	fight.wave += 1
	fight.bring_everyone_back(0.6)
	_to_spawn = line_up(fight.wave)
	_spawn_wait = 0.8
	_gang = 0
	_far.clear()
	Sound.play("wave", -2.0, 0.0)
	on_wave(fight.wave)


func tick_waves(dt: float) -> void:
	_spawn_wait -= dt
	var foes := fight.standing(false)
	_chase_stragglers(dt)
	if not _to_spawn.is_empty() and _spawn_wait <= 0.0 and foes < room() and fight.fighters.size() < Fight.MAX_BODIES:
		# They come in gangs, by the same way, one hard on the heels of another.
		if _gang <= 0:
			_gang = randi_range(2, 5)
			_gang_how = _hows.pick_random()
		_gang -= 1
		enter(_to_spawn.pop_front(), fight.wave, _gang_how)
		_spawn_wait = randf_range(0.15, 0.35) if _gang > 0 else maxf(0.5, 1.8 - fight.wave * 0.08)
	elif fight.wave > 0 and _to_spawn.is_empty() and foes == 0 and _spawn_wait < 0.0:
		_spawn_wait = 999.0
		fight.score += fight.wave * 250
		Sound.play("heal")
		on_clear()
		if not fight.over:
			fight.wait(3.0, next_wave)


func enter(kind: String, level: int, how: String) -> Fighter:
	var size: float = Fight.ENEMIES[kind].get("size", 1.0)
	if size > 1.3:
		# Too heavy for ropes and ledges.
		how = ""
	var way := fight.way_in(how, size)
	return fight.spawn_enemy(kind, level, way.at, way.how)


## Nobody should have to go looking for the last one. Whoever has been far from
## every player for a while, with nothing to shoot, comes back in closer by.
func _chase_stragglers(dt: float) -> void:
	for f in fight.fighters:
		if f.team == 0 or not f.alive() or f in fight.bosses:
			continue
		var near := INF
		for p in fight.players:
			if p.alive():
				near = minf(near, p.center().distance_to(f.center()))
		if near < 7.0 or near == INF or f.weapon != "" and f.ammo > 0 and near < 22.0 or f.state != Fighter.FREE:
			_far[f] = maxf(0.0, _far.get(f, 0.0) - dt)
			continue
		_far[f] = _far.get(f, 0.0) + dt
		if _far[f] > 9.0:
			_far[f] = 0.0
			Fx.burst(f.center(), Color.WHITE, 14, 4.0, 0.18, Vector3.UP, 180.0, 0.6, -2.0, true)
			f.respawn(_near_players())


func _near_players() -> Vector3:
	var alive := fight.players.filter(func(p: Fighter) -> bool: return p.alive())
	var p: Fighter = alive.pick_random()
	var best := way_back()
	var least := INF
	for at in fight.arena.spawn_points(12):
		var d := absf(at.distance_to(p.center()) - 4.0)
		if d < least:
			least = d
			best = at + Vector3(0, 4.0, 0)
	return best
