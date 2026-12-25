extends Node
## Puts players in awkward spots in the co-op modes and checks that they come out well:
##   godot --headless --path . --fixed-fps 120 -- --autotest --cooptest=1

var main: Node
var fight: Fight
var problems := 0


## Holds down the same buttons all the time.
class Steady extends RefCounted:
	var move := Vector2.ZERO
	var jump := false

	func think(_f: Fighter, c: Ctl, _dt: float) -> void:
		c.move = move
		c.jump_held = jump


func _ready() -> void:
	main = get_node("/root/Main")
	seed(3)
	await _leave_rope_behind()
	await _chicken_climbs()
	await _tied_together()
	await _loot_on_a_rope()
	await _way_back_up()
	await _out_before_the_start()
	print("COOPTEST ", "ok" if problems == 0 else "%d PROBLEMS" % problems)
	get_tree().quit(1 if problems else 0)


func _check(what: String, good: bool, seen: Variant = "") -> void:
	problems += int(not good)
	print("%s %s %s" % ["ok  " if good else "FAIL", what, seen])


func _start(mode: String, arena: String) -> void:
	main.start_fight("coop", main._bots(2), 99, mode)
	fight = main.fight
	if arena != "":
		fight.build_arena(arena)
		fight.line_up_players()
	for f in fight.players:
		f.brain = Steady.new()
	# No bad guys to get in the way.
	fight.rules._spawn_wait = 9999.0
	await _wait(0.3)


func _wait(seconds: float) -> void:
	for i in int(seconds * 120.0):
		await get_tree().physics_frame


func _hang_on_rope(f: Fighter) -> void:
	var r: Dictionary = fight.arena.ropes[0]
	f.respawn(fight.arena.rope_point(r, r.length * 0.7) - Vector3(0, Fighter.REACH_UP * 0.86 * f.size, 0))
	var brain := f.brain
	f._jump_buffer = 0.0
	var s := Steady.new()
	s.jump = true
	f.brain = s
	await _wait(0.1)
	f.brain = brain


func _hang_on_ledge(f: Fighter) -> void:
	var s: Dictionary = fight.arena.thin.filter(func(o: Dictionary) -> bool: return o.type == "thin" and fight.arena.top_of(o) > 7.0)[0]
	f.respawn(Vector3(fight.arena.center_x(s), fight.arena.top_of(s) - 1.7 * f.size, 0))
	var brain := f.brain
	f._jump_buffer = 0.0
	var up := Steady.new()
	up.move = Vector2(0, 1)
	f.brain = up
	await _wait(0.03)
	f.brain = brain


func _leave_rope_behind() -> void:
	await _start("survival", "dojo")
	var a := fight.players[0]
	var b := fight.players[1]
	await _hang_on_rope(a)
	await _hang_on_ledge(b)
	_check("one swings and one hangs", a.state == Fighter.SWING and b.state == Fighter.HANG, [a.state, b.state])
	fight.change_arena()
	await _wait(1.0)
	_check("both stand in the next arena", a.state == Fighter.FREE and b.state == Fighter.FREE and a.on_floor and b.on_floor, [a.state, b.state, a.on_floor, b.on_floor])

	# The freeze this is about shows up more surely in the online test new_arena.
	for id: String in ["factory", "moon", "rooftop", "cranes", "factory", "moon", "ice", "bridge", "factory", "moon"]:
		fight.build_arena(id)
		await _wait(0.6)
		for f in fight.players:
			f.respawn(Vector3(randf_range(-8, 8), 1.0, 0))
		await _wait(0.4)
	_check("coming back in after a new arena", true)


func _chicken_climbs() -> void:
	await _start("chicken", "dojo")
	var bird := (fight.rules as ChickenMode).bird
	await _hang_on_rope(bird)
	_check("the chicken swings", bird.state == Fighter.SWING, bird.state)
	await _wait(4.0)
	_check("and gets off again", bird.state != Fighter.SWING, bird.state)
	await _hang_on_ledge(bird)
	_check("the chicken hangs", bird.state in [Fighter.HANG, Fighter.CLAMBER], [bird.state, bird.mover.global_position, bird.mover.velocity])
	await _wait(1.0)
	_check("and climbs up", not bird.state in [Fighter.HANG, Fighter.CLAMBER], bird.state)


func _tied_together() -> void:
	await _start("chained", "dojo")
	var a := fight.players[0]
	var b := fight.players[1]
	a.respawn(Vector3(-2, 0.05, 0))
	b.respawn(Vector3(2, 0.05, 0))
	a.brain.move.x = -1
	b.brain.move.x = 1
	var most := 0.0
	for i in 40:
		await _wait(0.1)
		most = maxf(most, a.center().distance_to(b.center()))
	_check("running apart, the rope holds", most < 9.0, snappedf(most, 0.1))
	a.brain.move.x = 0
	b.brain.move.x = 0
	await _hang_on_ledge(a)
	b.respawn(a.mover.global_position + Vector3(4, -1, 0))
	await _wait(1.5)
	_check("one hangs and holds the other", a.state == Fighter.HANG and a.center().distance_to(b.center()) < 9.0,
		[a.state, snappedf(a.center().distance_to(b.center()), 0.1)])
	b.respawn(Vector3(-4, 14, 0))
	await _hang_on_rope(a)
	_check("one swings", a.state == Fighter.SWING, [a.state, a.mover.global_position, fight.arena.ropes[0].a])
	b.respawn(a.mover.global_position + Vector3(6, -1, 0))
	most = 0.0
	for i in 20:
		await _wait(0.1)
		most = maxf(most, absf(a.on_rope.a) if a.state == Fighter.SWING else 0.0)
	_check("a friend's weight swings the rope", most > 0.1, snappedf(most, 0.01))


func _loot_on_a_rope() -> void:
	await _start("heist", "")
	var a := fight.players[0]
	a.equip("loot")
	await _hang_on_rope(a)
	await _wait(0.5)
	_check("swings with the loot", a.state == Fighter.SWING and a.weapon == "loot", [a.state, a.weapon])

	var b := fight.players[1]
	b.respawn(Vector3(0, 0.05, 0))
	a.respawn(Vector3(-1, 0.05, 0))
	b.team = 1
	a.face = 1.0
	a._start("swing")
	a.lose_weapon()
	var before := b.hp
	await _wait(0.6)
	_check("a swing whose loot is gone hits nobody", b.hp == before and a.state == Fighter.FREE, [before - b.hp, a.state])


func _way_back_up() -> void:
	await _start("climb", "")
	fight.round_time = -999.0  # the lava waits
	fight.arena.lava_y = 9.0
	var a := fight.players[0]
	fight.players[1].respawn(Vector3(0, 30, 0))
	a.respawn(fight.rules.way_back())
	await _wait(1.0)
	_check("comes back onto something above the lava", a.on_floor and a.mover.global_position.y > 12.0, a.mover.global_position)


## Versus, but it needs the same helpers.
func _out_before_the_start() -> void:
	main.start_fight("versus", main._bots(3), 99)
	fight = main.fight
	for f in fight.players:
		f.brain = Steady.new()
	await _wait(0.1)
	fight.players[1].die()
	fight.players[2].die()
	await _wait(2.0)
	_check("a round ends when the others are out before it starts", fight.wins[0] == 1, fight.wins)
