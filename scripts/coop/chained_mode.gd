class_name ChainedMode
extends CoopMode
## Everyone is tied to the next player with stretchy rope. A rope pulled tight
## at speed trips whoever it sweeps across.

const WAVES := 8
const SLACK := 5.0

var _tripped := {}
var _was := {}
var _streak := 0
var _streak_age := 0.0


func begin() -> void:
	if fight.roster.size() < 2:
		# Nobody to be tied to, so a bot steps in.
		fight.roster.append({"device": null, "name": "Buddy", "skill": 0.75})
	fight.roped = true
	fight.build_next_arena()
	fight.spawn_players()
	fight.say("TIED TOGETHER!", Color(1, 0.85, 0.3))
	Sound.say("fight")
	Sound.music("strobe")
	fight.wait(2.4, next_wave)


func tick(dt: float) -> void:
	tick_waves(dt)
	fight.hud_left = "WAVE %d / %d" % [maxi(1, fight.wave), WAVES]
	for i in fight.players.size() - 1:
		var a := fight.players[i]
		var b := fight.players[i + 1]
		_pull(a, b, dt)
		_trip(i, a, b, dt)
	_streak_age += dt
	if _streak_age > 1.2:
		_streak = 0


func next_wave() -> void:
	if fight.wave == 4:
		fight.change_arena()
	super()


func _shift(f: Fighter, dv: Vector3) -> void:
	if f.is_down() or f.state == Fighter.HELD:
		for l in f.limbs:
			l.linear_velocity += dv
	elif f.state == Fighter.SWING:
		f.on_rope.v += Vector2(dv.x, dv.y).dot(Vector2(cos(f.on_rope.a), sin(f.on_rope.a))) / f.grip
	elif not f.state in [Fighter.HANG, Fighter.CLAMBER]:
		f.mover.velocity += dv
		if dv.y > 0.0 and f.mover.velocity.y > 2.0:
			f.on_floor = false


## Stretchy, but it always wins in the end. Feet on the ground pull hardest.
func _pull(a: Fighter, b: Fighter, dt: float) -> void:
	var d := b.center() - a.center()
	d.z = 0
	var gap := d.length()
	if gap <= SLACK:
		return
	var dir := d / gap
	var tug := (gap - SLACK) * 34.0
	var apart := (b.velocity() - a.velocity()).dot(Vector2(dir.x, dir.y))
	tug = minf(150.0, tug + maxf(0.0, apart) * 5.0) * dt
	var firm := lerpf(0.35, 1.0, clampf((gap - SLACK) / 4.0, 0.0, 1.0))
	var ka := firm if a.on_floor and a.alive() else 1.0
	var kb := firm if b.on_floor and b.alive() else 1.0
	for f: Fighter in [a, b]:
		# Nobody can hold on to a ledge or a rope with that much pulling at them.
		if gap > SLACK * 1.9 and f.state in [Fighter.HANG, Fighter.CLAMBER, Fighter.SWING]:
			f._leave_rope(Vector2.ZERO)
	_shift(a, dir * tug * ka)
	_shift(b, -dir * tug * kb)


func _trip(i: int, a: Fighter, b: Fighter, dt: float) -> void:
	var from := a.center()
	var to := b.center()
	var mid := (from + to) * 0.5
	var pace: Vector3 = (mid - _was.get(i, mid)) / dt
	_was[i] = mid
	for f: Fighter in _tripped.keys():
		if not is_instance_valid(f) or _tripped[f] < fight.round_time:
			_tripped.erase(f)
	if not a.alive() or not b.alive() or from.distance_to(to) < SLACK * 0.55:
		return
	for f in fight.fighters:
		if f.team == 0 or not f.alive() or f.is_down() or _tripped.has(f):
			continue
		var c := f.center()
		var near := Geometry3D.get_closest_point_to_segment(c, from, to)
		if near.distance_to(c) > 0.75 * f.size or near.distance_to(from) < 0.9 or near.distance_to(to) < 0.9:
			continue
		var rel := Vector2(pace.x, pace.y) - f.velocity()
		if rel.length() < 5.0:
			continue
		_tripped[f] = fight.round_time + 1.0
		_streak += 1
		_streak_age = 0.0
		f.take_hit({"from": a if a.velocity().length() > b.velocity().length() else b, "damage": 16.0,
			"knock": Vector2(clampf(rel.x, -9, 9), 10.0), "launch": true, "pos": near, "kind": "blast", "sfx": "bat"})
		fight.score += 50 * _streak


func on_wave(n: int) -> void:
	if n == WAVES:
		fight.say("LAST WAVE!", Color(1, 0.4, 0.3))
		Sound.say("last")
	else:
		super(n)


func on_clear() -> void:
	if fight.wave >= WAVES:
		fight.score += 5000
		fight.finish(true, "UNTIED!", "Eight waves, one rope, no hard feelings")
	else:
		super()


func way_back() -> Vector3:
	# Beside a friend who is still up there, so the rope does not throw them both off.
	for p in fight.players:
		if p.alive() and p.on_floor:
			return p.mover.global_position + Vector3(0, 4, 0)
	return super()
