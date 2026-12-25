class_name ClimbMode
extends CoopMode
## A race up a tower with lava coming up behind. Resting floors bring back
## anyone who was knocked out. Each tower is taller and the lava is faster.

const HEIGHT := [36.0, 48.0, 60.0]

var level := 0
var _seed := 0
var _floor_at := 0.0
var _best := 0.0
var _below := 0.0  # metres climbed on earlier towers
var _wait := 5.0
var _leaving := false


func begin() -> void:
	_new_tower(true)


func _new_tower(first: bool) -> void:
	level += 1
	_seed = randi() % 100000
	fight.build_arena("tower:%d:%d" % [mini(level, HEIGHT.size()) - 1, _seed])
	_floor_at = 0.0
	_best = 0.0
	_wait = 5.0
	_leaving = false
	if first:
		fight.spawn_players()
	else:
		fight.sweep_enemies()
		fight.line_up_players()
		fight.bring_everyone_back(1.0)
	fight.say("CLIMB!" if first else "TOWER %d" % level, Color(1, 0.6, 0.2))
	Sound.say("fight")
	Sound.music("laser_floor" if level % 2 else "strobe")


func top() -> float:
	return fight.arena.def.tall


## The highest player still standing.
func leader() -> float:
	var y := -INF
	for p in fight.players:
		if p.alive():
			y = maxf(y, p.mover.global_position.y)
	return y


func tick(dt: float) -> void:
	if _leaving:
		return
	var arena := fight.arena
	var y := leader()
	if y == -INF:
		return
	if fight.round_time > 3.0:
		var rate := 0.55 + level * 0.13
		# Never lets a quick team get bored, and gives a slow one a chance.
		rate *= clampf((y - arena.lava_y - 3.0) / 6.0, 0.35, 2.6)
		arena.lava_y = minf(arena.lava_y + rate * dt, top() - 1.0)
	if y > _best:
		fight.score += int(y) * 10 - int(_best) * 10
		_best = y
	fight.hud_left = "%d m to go" % maxi(0, ceili(top() - y))
	fight.wave = int(_below + _best)
	for rest: float in arena.def.rests:
		if rest > _floor_at and y > rest - 0.2:
			_floor_at = rest
			fight.say("RESTING FLOOR!", Color(0.6, 1, 0.5))
			Sound.play("heal")
			fight.bring_everyone_back(0.6)
			fight.drop_item("heal", Vector3(randf_range(-3, 3), rest + 4.0, 0))
			fight.drop_item(Weapons.random_id(), Vector3(randf_range(-3, 3), rest + 5.0, 0))
	_wait -= dt
	if _wait <= 0.0 and fight.standing(false) < 1 + level * 2 + fight.players.size() and y < top() - 8.0:
		_wait = maxf(2.5, 5.5 - level)
		var kinds: Array[String] = ["thug", "runt", "ninja"]
		if level > 1: kinds.append("gunner")
		var kind: String = kinds.pick_random()
		for i in 3 if kind == "runt" else 1:
			fight.spawn_enemy(kind, level * 2, Vector3(randf_range(-5, 5), y + 9.0 + i, 0))
	_check_top()


func _check_top() -> void:
	var up := 0
	for p in fight.players:
		if p.alive():
			if p.mover.global_position.y < top() - 0.3 or not p.on_floor:
				return
			up += 1
	_leaving = true
	_below += top()
	fight.score += 1500 * level + 500 * up
	Sound.play("heal")
	if level == HEIGHT.size():
		fight.finish(true, "ESCAPED!", "You climbed %d metres of tower with the lava on your heels" % int(_below))
	else:
		fight.say("TOWER CLEARED!", Color(0.6, 1, 0.5))
		fight.wait(2.6, _new_tower.bind(false))


func way_back() -> Vector3:
	# Over the lowest thing to stand on that will stay clear of the lava for a while.
	var best := Vector3(0, fight.arena.lava_y + 8.0, 0)
	var low := INF
	for s in fight.arena.surfaces:
		var t := fight.arena.top_of(s)
		if t > fight.arena.lava_y + 5.0 and t < low:
			low = t
			best = Vector3(fight.arena.center_x(s), t + 1.5, 0)
	return best


func errand(f: Fighter) -> Variant:
	var me := f.mover.global_position
	# Wait for the slowest on a resting floor, but not once the lava is near.
	var slowest := INF
	for p in fight.players:
		if p.alive():
			slowest = minf(slowest, p.mover.global_position.y)
	if me.y > slowest + 9.0 and me.y > fight.arena.lava_y + 9.0:
		return null
	var best: Variant = null
	var best_y := INF
	for s in fight.arena.surfaces:
		var t := fight.arena.top_of(s)
		if t > me.y + 0.6 and t < best_y:
			best_y = t
			best = Vector3(clampf(me.x, fight.arena.center_x(s) - s.w * 0.3, fight.arena.center_x(s) + s.w * 0.3), t, 0)
	return best


func turns() -> int:
	return 1


func epitaph() -> String:
	return "The lava won after %d metres" % fight.wave
