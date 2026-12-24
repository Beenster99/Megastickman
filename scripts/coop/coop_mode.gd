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
	return 1 + fight.wave / 4


func on_wave(n: int) -> void:
	fight.say("WAVE %d" % n, Color(1, 0.85, 0.3))
	if n > 1:
		Sound.say("wave")


func on_clear() -> void:
	fight.say("WAVE CLEAR!", Color(0.6, 1, 0.5))
	fight.drop_item("heal", Vector3(randf_range(-4, 4), fight.sky() - 2.0, 0))


func line_up(n: int) -> Array[String]:
	return crowd(2 + n + (fight.players.size() - 1) * 2, n)


## What the results screen says when everyone is down.
func epitaph() -> String:
	return "You reached wave %d" % fight.wave


# ---- waves -----------------------------------------------------------------

func crowd(count: int, n: int) -> Array[String]:
	var pool: Array[String] = ["thug", "thug", "thug"]
	if n >= 2: pool.append_array(["ninja", "thug"])
	if n >= 3: pool.append_array(["gunner", "ninja"])
	if n >= 4: pool.append_array(["bruiser", "gunner"])
	if n >= 7: pool.append_array(["bruiser", "ninja", "gunner"])
	var out: Array[String] = []
	for i in count:
		out.append(pool.pick_random())
	return out


func next_wave() -> void:
	if fight.over:
		return
	fight.wave += 1
	fight.bring_everyone_back(0.6)
	_to_spawn = line_up(fight.wave)
	_spawn_wait = 0.8
	Sound.play("wave", -2.0, 0.0)
	on_wave(fight.wave)


func tick_waves(dt: float) -> void:
	_spawn_wait -= dt
	var foes := fight.standing(false)
	if not _to_spawn.is_empty() and _spawn_wait <= 0.0 and foes < 4 + fight.players.size():
		fight.spawn_enemy(_to_spawn.pop_front(), fight.wave)
		_spawn_wait = maxf(0.35, 1.3 - fight.wave * 0.06)
	elif fight.wave > 0 and _to_spawn.is_empty() and foes == 0 and _spawn_wait < 0.0:
		_spawn_wait = 999.0
		fight.score += fight.wave * 250
		Sound.play("heal")
		on_clear()
		if not fight.over:
			fight.wait(3.0, next_wave)
