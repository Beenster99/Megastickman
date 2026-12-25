class_name ChickenMode
extends CoopMode
## Foxes against a man in a golden chicken suit. He cannot fight, but he lays
## weapons. If he goes down, it is over.

const WAVES := 8

var bird: Fighter
var _lay := 4.0


func begin() -> void:
	fight.build_next_arena()
	fight.spawn_players()
	bird = Fighter.new()
	bird.title = "Golden Chicken"
	bird.color = Color(1, 0.8, 0.2)
	bird.accessory = "chicken"
	bird.index = 50
	bird.team = 0
	bird.size = 1.12
	bird.base_size = 1.12
	bird.max_hp = 220.0 + 40.0 * fight.players.size()
	bird.speed = 0.72
	bird.set_meta("no_orbs", true)
	bird.brain = ChickenBrain.new()
	fight.add_fighter(bird, fight.arena.spawn_points(3)[1] + Vector3(0, 3, 0))
	fight.guest = bird
	fight.say("GUARD THE CHICKEN!", Color(1, 0.85, 0.3))
	Sound.play("cluck", 2.0)
	Sound.music("basement")
	fight.wait(2.4, next_wave)


func tick(dt: float) -> void:
	if not bird.alive():
		return
	tick_waves(dt)
	fight.hud_left = "WAVE %d / %d" % [maxi(1, fight.wave), WAVES]
	_lay -= dt
	if _lay <= 0.0 and not bird.is_down():
		_lay = randf_range(5.0, 8.0)
		_lay_egg()


func _lay_egg() -> void:
	var at := bird.center() - Vector3(bird.face * 0.5, 0.2, 0)
	var roll := randf()
	var id := "heal" if roll < 0.18 else ("mega" if roll < 0.25 else Weapons.random_id())
	fight.drop_item(id, at, Vector2(-bird.face * randf_range(2, 5), 9.0))
	Fx.burst(at, Color(1, 0.98, 0.9), 14, 6.0, 0.13)
	Sound.play("cluck", 0.0, 0.2)
	Sound.play("squish", -4.0)


func bias(_by: Fighter, target: Fighter) -> float:
	return -4.0 if target == bird else 0.0


func line_up(n: int) -> Array[String]:
	var pool: Array[String] = ["fox", "fox", "fox"]
	if n >= 3: pool.append_array(["vixen", "vixen"])
	if n >= 5: pool.append("bigfox")
	var out: Array[String] = []
	for i in 2 + n + (fight.players.size() - 1) * 2:
		out.append(pool.pick_random())
	if n == WAVES:
		out.push_front("bigfox")
		out.push_front("bigfox")
	return out


func on_wave(n: int) -> void:
	if n == WAVES:
		fight.say("LAST WAVE!", Color(1, 0.4, 0.3))
		Sound.say("last")
	else:
		super(n)


func on_clear() -> void:
	bird.hp = minf(bird.max_hp, bird.hp + bird.max_hp * 0.25)
	if fight.wave >= WAVES:
		fight.score += 5000 + int(bird.hp) * 10
		Fx.burst(bird.center(), Color(1, 0.85, 0.3), 40, 14.0, 0.2, Vector3.UP, 180.0, 1.2, 8.0, true)
		fight.finish(true, "SAVED!", "The Golden Chicken lives to lay another day")
	else:
		super()


func died(f: Fighter, _killer: Fighter) -> void:
	if f == bird:
		Fx.burst(bird.center(), Color(1, 0.9, 0.5), 50, 12.0, 0.18, Vector3.UP, 180.0, 1.6, 3.0, true)
		Sound.play("cluck", 4.0, 0.0, 0.7)
		fight.finish(false, "FRIED!", "The foxes got the Golden Chicken on wave %d" % fight.wave)


## Runs about in a panic. Never fights back.
class ChickenBrain extends AiBrain:
	var _dir := 1.0
	var _turn := 0.0

	func think(f: Fighter, c: Ctl, dt: float) -> void:
		var fight: Fight = f.match_node
		if not fight or not fight.live:
			return
		_air_wait -= dt
		_turn -= dt
		_making_it = false
		if fight.epoch != _epoch:
			_epoch = fight.epoch
			_rescue = {}
		if f.state == Fighter.HELD:
			c.jump = randf() < 0.12
			return
		if f.state in [Fighter.HANG, Fighter.CLAMBER]:
			c.move.y = 1.0
			return
		if f.state == Fighter.SWING:
			_swing(f, c, Vector3.ZERO)
			return
		var scare := INF
		var from := 0.0
		for o in fight.fighters:
			if o.team != f.team and o.alive():
				var d := o.center().distance_to(f.center())
				if d < scare:
					scare = d
					from = o.center().x
		var x := f.mover.global_position.x
		if _turn <= 0.0:
			_turn = randf_range(0.5, 1.4)
			_dir = signf(x - from) if scare < 5.0 and randf() < 0.75 else (-signf(x) if absf(x) > 10.0 else [-1.0, 0.0, 1.0].pick_random())
			if scare < 3.0 and f.on_floor:
				c.jump = randf() < 0.5
		c.move.x = _dir * (1.0 if scare < 5.0 else 0.4)
		c.jump_held = true
		c.block = scare < 1.6 and fmod(_turn, 0.8) < 0.3
		_stay_safe(f, c, fight)
