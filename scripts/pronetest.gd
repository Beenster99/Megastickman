extends Node
## Lies down in all sorts of places, and checks that blood lands and stays:
##   godot --headless --path . --fixed-fps 120 -- --autotest --pronetest=1

var main: Node
var fight: Fight
var problems := 0


## Holds down the same buttons all the time, and presses "tap" once.
class Steady extends RefCounted:
	var move := Vector2.ZERO
	var jump := false
	var tap := ""

	func think(_f: Fighter, c: Ctl, _dt: float) -> void:
		c.move = move
		c.jump_held = jump
		if tap != "":
			c.set(tap, true)
			tap = ""


func _ready() -> void:
	main = get_node("/root/Main")
	seed(3)
	Fx.gore = true
	main.start_fight("versus", main._bots(2), 99)
	fight = main.fight
	fight.build_arena("dojo")
	fight.line_up_players()
	fight._drop_wait = 9999.0
	for p in fight.players:
		p.brain = Steady.new()
	await _wait(0.5)
	await _on_the_ground()
	await _low_ceiling()
	await _through_the_floor()
	await _blood()
	print("PRONETEST ", "ok" if problems == 0 else "%d PROBLEMS" % problems)
	get_tree().quit(1 if problems else 0)


func _check(what: String, good: bool, seen: Variant = "") -> void:
	problems += int(not good)
	print("%s %s %s" % ["ok  " if good else "FAIL", what, seen])


func _wait(seconds: float) -> void:
	for i in int(seconds * 120.0):
		await get_tree().physics_frame


func _top(f: Fighter) -> float:
	var top := -INF
	for b in f.limbs:
		top = maxf(top, b.global_position.y)
	return top - f.mover.global_position.y


func _on_the_ground() -> void:
	var a := fight.players[0]
	var b := fight.players[1]
	a.respawn(Vector3(-3, 0.05, 0))
	b.respawn(Vector3(2, 0.05, 0))
	await _wait(0.4)
	_check("stands", not a.prone and _top(a) > 1.3, _top(a))
	a.brain.move = Vector2(0, -1)
	await _wait(0.6)
	_check("down lies flat", a.prone and _top(a) < 0.62, _top(a))
	b.face = -1.0
	b._aim = Vector2.LEFT
	var hp := a.hp
	a.invincible = 0.0
	for i in 5:
		Shot.launch(b, Weapons.DEFS.pistol, Vector3(1, 1.15, 0), Vector2.LEFT)
		await _wait(0.15)
	_check("bullets pass over", a.hp == hp, a.hp)
	Shot.launch(b, Weapons.DEFS.pistol, Vector3(1, 0.3, 0), Vector2.LEFT)
	await _wait(0.4)
	_check("low ones do not", a.hp < hp, a.hp)
	_check("and it is still lying", a.prone, [a.state, a.on_floor, a._low_time, a.mover.global_position])
	var x := a.mover.global_position.x
	a.brain.move = Vector2(-1, -1)
	await _wait(0.8)
	_check("crawls", a.prone and x - a.mover.global_position.x > 1.2, x - a.mover.global_position.x)
	a.brain.move = Vector2(0, -1)
	b.respawn(a.mover.global_position + Vector3(1.0, 0.05, 0))
	a.face = 1.0
	await _wait(0.3)
	b.invincible = 0.0
	hp = b.hp
	a.brain.tap = "punch"
	await _wait(0.25)
	_check("punches ankles", b.hp < hp, b.hp)
	await _wait(0.4)
	_check("goes on lying there", a.prone)
	a.brain.move = Vector2.ZERO
	await _wait(0.6)
	_check("gets up again", not a.prone and _top(a) > 1.3 and not a._low_shape, _top(a))
	a.brain.move = Vector2(-1, 0)
	await _wait(0.4)
	a.brain.move = Vector2(0, -1)
	await _wait(0.12)
	_check("slides from a run", a.prone and a.mover.velocity.x < -4.0, a.mover.velocity.x)
	a.brain.move = Vector2.ZERO
	await _wait(0.3)
	a.brain.move = Vector2(0, -1)
	a.brain.tap = "kick"
	await _wait(0.1)
	_check("down and kick sweeps", a.state == Fighter.ATTACK and a._move_name == "sweep", a._move_name)
	a.brain.move = Vector2.ZERO
	await _wait(0.6)


func _low_ceiling() -> void:
	var a := fight.players[0]
	a.respawn(Vector3(-3, 0.05, 0))
	a.brain.move = Vector2(0, -1)
	await _wait(0.4)
	var roof := StaticBody3D.new()
	roof.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.3, 4)
	cs.shape = box
	roof.add_child(cs)
	roof.position = Vector3(-3, 0.95, 0)
	fight.add_child(roof)
	await _wait(0.1)
	a.brain.move = Vector2.ZERO
	await _wait(0.4)
	_check("stays down under a low ceiling", a.prone and absf(a.mover.global_position.y) < 0.15, a.mover.global_position)
	a.brain.move = Vector2(1, 0)
	await _wait(1.0)
	_check("crawls out and stands", not a.prone and a.mover.global_position.x > -2.0, a.mover.global_position)
	a.brain.move = Vector2.ZERO
	roof.queue_free()


func _through_the_floor() -> void:
	var a := fight.players[0]
	var s: Dictionary = fight.arena.thin.filter(func(o: Dictionary) -> bool: return o.type == "thin" and fight.arena.top_of(o) > 2.0)[0]
	var top := fight.arena.top_of(s)
	a.respawn(Vector3(fight.arena.center_x(s), top + 0.05, 0))
	await _wait(0.3)
	a.brain.move = Vector2(0, -1)
	await _wait(0.4)
	_check("lies on a thin platform", a.prone and absf(a.mover.global_position.y - top) < 0.1, a.mover.global_position.y - top)
	a.brain.jump = true
	a.brain.tap = "jump"
	await _wait(0.25)
	_check("down and jump drops through", a.mover.global_position.y < top - 0.3 and not a.prone, a.mover.global_position.y - top)
	a.brain.jump = false
	a.brain.move = Vector2.ZERO
	await _wait(0.6)


func _blood() -> void:
	var a := fight.players[0]
	var b := fight.players[1]
	var pool := fight.get_node("Blood") as Blood
	pool.clear()
	a.respawn(Vector3(-3, 0.05, 0))
	b.respawn(Vector3(1, 0.05, 0))
	await _wait(1.3)
	a.invincible = 0.0
	Shot.launch(b, Weapons.DEFS.pistol, a.limbs[Pose.HEAD].global_position + Vector3(1.5, 0, 0), Vector2.LEFT)
	await _wait(1.5)
	var landed := pool.landed()
	_check("a head shot leaves specks", landed > 40, landed)
	await _wait(3.0)
	_check("which stay", pool.landed() >= landed and pool._air.is_empty(), pool.landed())
	Fx.gore = false
	_check("gore off wipes them", pool.landed() == 0)
	Fx.blood(Vector3(0, 1, 0), Vector3.UP, 50)
	await _wait(0.5)
	_check("and draws no more", pool.landed() == 0 and pool._air.is_empty())
	Fx.gore = true
	# How long a tick takes with the air full of specks.
	pool.spray(Vector3(0, 5, 0), Vector3.UP, 1500)
	var most := 0.0
	for i in 40:
		var from := Time.get_ticks_usec()
		pool._physics_process(1.0 / 120.0)
		pool._process(0.0)
		most = maxf(most, (Time.get_ticks_usec() - from) / 1000.0)
	print("     1500 specks in the air take at most %.2f ms" % most)
	fight.build_arena("dojo")
	_check("a new map is clean", pool.landed() == 0 and pool._air.is_empty())
