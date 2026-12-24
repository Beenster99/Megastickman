class_name BossRushMode
extends CoopMode
## Five bosses, one after another, against the clock.

const ORDER := ["bertha", "twins", "gunther", "void", "boss"]
const LINES := {
	"bertha": ["BIG BERTHA", "Jump when she lands!"],
	"twins": ["SALT & PEPPER", "Knock them both out together!"],
	"gunther": ["GUNTHER GATLING", "Block to send his bullets back!"],
	"void": ["DOCTOR VOID", "He is behind you!"],
	"boss": ["MEGA STICKMAN", "The more he hurts, the bigger he gets!"],
}

var _no := 0
var _clock := 0.0
var _fighting := false
var _nap := {}
var _stage := 0


func begin() -> void:
	fight.build_next_arena()
	fight.spawn_players()
	fight.say("BOSS RUSH!", Color(1, 0.4, 0.3))
	Sound.say("fight")
	Sound.music("big_room")
	fight.wait(2.2, _next_boss)


func _next_boss() -> void:
	if fight.over:
		return
	if _no > 0:
		fight.change_arena()
	_no += 1
	fight.wave = _no
	_stage = 0
	_nap.clear()
	fight.bring_everyone_back(0.7)
	var id: String = ORDER[_no - 1]
	fight.say(LINES[id][0] + "!", Color(1, 0.35, 0.3))
	Sound.say("mega" if id == "boss" else "boss")
	fight.hud_tip = LINES[id][1]
	if id == "twins":
		fight.spawn_enemy("salt", 1)
		fight.spawn_enemy("pepper", 1)
	else:
		fight.spawn_enemy(id, 1)
	for i in 1 + fight.players.size() / 2:
		fight.drop_item(Weapons.random_id(), Vector3(randf_range(-10, 10), fight.sky(), 0))
	_fighting = true


func tick(dt: float) -> void:
	if not _fighting:
		return
	_clock += dt
	fight.hud_left = "BOSS %d / %d   %d:%02d" % [_no, ORDER.size(), int(_clock) / 60, int(_clock) % 60]
	var up := 0
	for b in fight.bosses:
		if b.alive():
			up += 1
	if ORDER[_no - 1] == "twins" and up == 1:
		_wake_twin(dt)
	if ORDER[_no - 1] == "boss" and up == 1:
		_grow(fight.bosses[0])
	if up > 0:
		return
	_fighting = false
	fight.bosses.clear()
	fight.hud_tip = ""
	fight.score += 1500 + maxi(0, 1500 - int(_clock) * 5)
	Fx.slow(1.4, 0.2)
	Sound.say("ko")
	for f in fight.fighters:
		if f.team != 0 and f.alive():
			f.die()
	if _no == ORDER.size():
		fight.finish(true, "CHAMPIONS!", "All five bosses beaten in %d:%02d" % [int(_clock) / 60, int(_clock) % 60])
		return
	fight.say("BOSS DOWN!", Color(1, 0.85, 0.2))
	for i in 1 + fight.players.size() / 2:
		fight.drop_item("heal", Vector3(randf_range(-10, 10), fight.sky() - 2.0, 0))
	fight.wait(5.0, _next_boss)


## One twin down: the other shouts them awake unless they fall too.
func _wake_twin(dt: float) -> void:
	for b in fight.bosses:
		if b.alive():
			continue
		_nap[b] = _nap.get(b, 0.0) + dt
		if _nap[b] > 8.0:
			_nap.erase(b)
			fight.bring_back(b, 0.45)
			Fx.word(b.center(), "WAKEY WAKEY!", Color(0.9, 0.6, 1), 1.2)


func _grow(b: Fighter) -> void:
	var want := 0 if b.hp > b.max_hp * 0.66 else (1 if b.hp > b.max_hp * 0.33 else 2)
	if want <= _stage or b.state == Fighter.HOLD:
		return
	_stage = want
	b.base_size = [1.7, 2.1, 2.5][_stage]
	b.resize(b.base_size)
	b.power *= 1.15
	b.invincible = 1.0
	Fx.word(b.center(), "BIGGER!", Color(1, 0.3, 0.3), 2.0)
	Fx.flash(b.center(), Color(1, 0.4, 0.3, 0.9), 3.0, 0.3)
	Fx.slow(0.3, 0.2)
	Sound.play("mega")
	for i in 1 + fight.players.size() / 2:
		fight.spawn_enemy("thug", 3)


func turns() -> int:
	return 2


func epitaph() -> String:
	return "%s finished you off" % LINES[ORDER[maxi(0, _no - 1)]][0].capitalize()


## Fights like any bot, and pulls a special trick every few seconds.
class BossBrain extends AiBrain:
	var trick := ""
	var _next_trick := 4.0
	var _leaping := false
	var _last_hp := 0.0
	var _sore := 0.0
	var _guns := ["minigun", "rocket", "shotgun"]

	func _init(how_good: float, how: String, what: String) -> void:
		super(how_good, how)
		trick = what

	func think(f: Fighter, c: Ctl, dt: float) -> void:
		super(f, c, dt)
		if not f.match_node.live or not is_instance_valid(_target):
			return
		_next_trick -= dt
		if _last_hp > f.hp:
			_sore += _last_hp - f.hp
		_last_hp = f.hp
		match trick:
			"bertha": _bertha(f, c)
			"gunther": _gunther(f)
			"void": _void(f)

	func _bertha(f: Fighter, c: Ctl) -> void:
		if _leaping:
			c.clear()
			if f.on_floor and f.mover.velocity.y <= 0.1 and _next_trick < 4.6:
				_leaping = false
				_slam(f)
			elif f.state != Fighter.FREE:
				_leaping = false
			return
		if _next_trick <= 0.0 and f.on_floor and f.state == Fighter.FREE:
			_next_trick = 5.0
			_leaping = true
			f.mover.velocity = Vector3(clampf((_target.center().x - f.center().x) * 0.9, -9, 9), 16.5, 0)
			f.on_floor = false
			Fx.word(f.center(), "HUP!", Color(1, 0.8, 0.4), 1.4)
			Sound.play("whoosh2", 0.0, 0.0, 0.6)

	func _slam(f: Fighter) -> void:
		var at := f.mover.global_position
		Fx.add_shake(1.0)
		Sound.play("boom", 0.0)
		for dir: float in [-1.0, 1.0]:
			Fx.burst(at + Vector3(dir, 0.2, 0.4), Color(1, 0.95, 0.85), 22, 17.0, 0.24, Vector3(dir, 0.25, 0), 14.0, 0.6, 8.0, true)
		for o: Fighter in f.get_tree().get_nodes_in_group("fighters"):
			var d := o.center().x - at.x
			if o.team == f.team or not o.on_floor or absf(d) > 7.0 or absf(o.mover.global_position.y - at.y) > 1.2:
				continue
			o.blocking = false
			o.take_hit({"from": f, "damage": 17.0, "knock": Vector2(signf(d) * 7.0, 13.0), "launch": true,
				"pos": o.center() - Vector3(0, 0.7, 0), "kind": "blast"})

	func _gunther(f: Fighter) -> void:
		if f.state != Fighter.FREE or (f.weapon != "" and _next_trick > 0.0):
			return
		_next_trick = 7.0
		if f.weapon != "":
			f.lose_weapon()
		_guns.push_back(_guns.pop_front())
		f.equip(_guns[0])

	func _void(f: Fighter) -> void:
		if f.state in [Fighter.HOLD, Fighter.DEAD] or (_next_trick > 0.0 and _sore < 34.0):
			return
		_sore = 0.0
		_next_trick = randf_range(3.5, 5.5)
		var tint := Color(0.7, 0.3, 1, 0.9)
		Fx.flash(f.center(), tint, 1.6, 0.25)
		if randf() < 0.35 and f.state == Fighter.FREE:
			var d := _target.center() - f.center()
			Shot.launch(f, Weapons.DEFS.blackhole, f.center() + Vector3(signf(d.x) * 0.8, 0.3, 0), Vector2(d.x, d.y + 1.0).normalized())
			Fx.word(f.center(), "VOID!", tint, 1.3)
			return
		var spot := _target.mover.global_position + Vector3(-_target.face * 1.3, 0.4, 0)
		if f.match_node.arena.surface_at(spot, 4.0).is_empty():
			return
		f.respawn(spot)
		f.invincible = 0.25
		f.face = _target.face
		Fx.flash(f.center(), tint, 1.6, 0.25)
		Sound.play("blackhole", -8.0, 0.1, 2.0)
		_wait = 0.25
