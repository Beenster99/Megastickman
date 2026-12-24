class_name HeistMode
extends CoopMode
## Bags of loot pile up by the vault. Carry or throw them to the van.
## A bag is also a very heavy thing to swing at a guard.

const JOBS := ["rooftop", "dojo", "sawmill", "ice", "factory"]
const TIME := 80.0

var job := 0
var need := 0
var got := 0
var left := TIME
var _bags := 0.0
var _guard := 0.0
var _between := true
var _beep := 11


func begin() -> void:
	_new_job()


func _new_job() -> void:
	job += 1
	fight.wave = job
	got = 0
	need = 3 + fight.players.size() + (job - 1) / 2
	left = TIME
	_beep = 11
	_between = false
	fight.build_arena("heist:%s:%d" % [JOBS[(job - 1) % JOBS.size()], job % 2])
	if job == 1:
		fight.spawn_players()
	else:
		fight.sweep_enemies()
		for p in fight.players:
			if p.weapon == "loot":
				p.lose_weapon()
		fight.line_up_players()
		fight.bring_everyone_back(1.0)
	_bags = 0.0
	_guard = 4.0
	fight.say("JOB %d: STEAL %d BAGS" % [job, need], Color(1, 0.85, 0.3))
	if job == 1:
		Sound.say("fight")
	Sound.music("elbow_drop" if job % 2 else "mob_rules")


func tick(dt: float) -> void:
	if _between:
		return
	left -= dt
	fight.hud_left = "%d:%02d   BAGS %d / %d" % [int(maxf(0, ceilf(left))) / 60, int(maxf(0, ceilf(left))) % 60, got, need]
	if left < _beep:
		_beep -= 1
		Sound.play("ui_move", 0.0, 0.0, 1.5)
	if left <= 0.0:
		fight.finish(false, "BUSTED!", "The van left without you on job %d" % job)
		return
	_tend_bags(dt)
	_guard -= dt
	if _guard <= 0.0 and fight.standing(false) < 2 + job / 2 + fight.players.size():
		_guard = maxf(1.6, 5.0 - job * 0.5 - fight.players.size() * 0.4)
		var kinds: Array[String] = ["guard", "guard", "guard"]
		if job >= 2: kinds.append("ninja")
		if job >= 3: kinds.append_array(["gunner", "guard"])
		if job >= 4: kinds.append("bruiser")
		fight.spawn_enemy(kinds.pick_random(), job * 2)


func _tend_bags(dt: float) -> void:
	var van: Vector3 = fight.arena.def.van
	var out := 0
	for p: Pickup in fight.get_tree().get_nodes_in_group("pickups"):
		if p.item != "loot" or p.is_queued_for_deletion():
			continue
		out += 1
		p.age = 0.0
		if p.global_position.y < fight.arena.def.bounds[2] - 3.0:
			p.queue_free()
		elif _at(p.global_position, van):
			p.queue_free()
			_bank(p.thrower, p.global_position)
	for f in fight.players:
		if f.weapon == "loot":
			out += 1
			if f.alive() and _at(f.center(), van):
				f.lose_weapon()
				_bank(f, f.center())
	_bags -= dt
	if _bags <= 0.0 and out < mini(need - got, 1 + fight.players.size()):
		_bags = 1.2
		var vault: Vector3 = fight.arena.def.vault
		fight.drop_item("loot", vault + Vector3(0, 1.4, 0), Vector2(-signf(vault.x) * randf_range(0.5, 3.0), 5.0))
		Fx.burst(vault + Vector3(0, 1.4, 0.4), Color(1, 0.85, 0.3), 8, 5.0, 0.1)


func _at(p: Vector3, spot: Vector3) -> bool:
	return absf(p.x - spot.x) < 1.7 and p.y > spot.y - 0.5 and p.y < spot.y + 2.8


func _bank(by: Fighter, at: Vector3) -> void:
	if _between:
		return
	got += 1
	fight.score += 500
	Fx.word(at, "KA-CHING!", Color(1, 0.9, 0.3), 1.2)
	Fx.burst(at, Color(0.4, 0.95, 0.45), 18, 9.0, 0.16, Vector3.UP, 70.0, 1.0, 12.0)
	Sound.play("bell", -4.0, 0.03, 1.6)
	if is_instance_valid(by):
		by.hp = minf(by.max_hp, by.hp + 10.0)
	if got < need:
		return
	_between = true
	fight.score += int(left) * 20
	if job == JOBS.size():
		fight.finish(true, "FILTHY RICH!", "Five jobs done and nobody caught")
	else:
		fight.say("GO GO GO!", Color(0.6, 1, 0.5))
		fight.wait(2.4, _new_job)


func errand(f: Fighter) -> Variant:
	if f.weapon == "loot":
		return fight.arena.def.van
	var best: Variant = null
	var best_d := 30.0
	for p: Pickup in fight.get_tree().get_nodes_in_group("pickups"):
		var d := p.global_position.distance_to(f.center())
		if p.item == "loot" and d < best_d and not p.is_queued_for_deletion():
			best = p.global_position
			best_d = d
	# Leave some muscle to deal with the guards.
	return best if f.index % 2 == 0 or fight.standing(false) < 2 else null


func nudge(f: Fighter, c: Ctl) -> void:
	if f.weapon == "loot":
		c.grab = false
		return
	for p: Pickup in fight.get_tree().get_nodes_in_group("pickups"):
		if p.item == "loot" and p.global_position.distance_to(f.center()) < 1.5 and f.state == Fighter.FREE:
			c.grab = randf() < 0.15
			c.punch = false
			c.kick = false


func epitaph() -> String:
	return "Everyone got caught on job %d" % job
