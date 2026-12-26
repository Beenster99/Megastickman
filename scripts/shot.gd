class_name Shot
extends Node3D
## Anything a gun fires. Moves by ray casts so fast shots never tunnel.

var kind := "bullet"
var def: Dictionary
var shooter: Fighter
var team := -1
var vel := Vector3.ZERO
var life := 1.6
var age := 0.0
var bounces := 0
var _model: Node3D
var _hit := {}
var _last_target: Fighter


static func launch(who: Fighter, d: Dictionary, at: Vector3, dir: Vector2) -> void:
	if d.shot == "rail":
		_rail(who, d, at, dir)
		return
	var s := Shot.new()
	s.kind = d.shot
	s.def = d
	s.shooter = who
	s.team = who.team
	s.vel = Vector3(dir.x, dir.y, 0) * d.speed
	s.life = d.get("life", 1.6)
	s.position = at
	Fx.stage.add_child(s)


static func _rail(who: Fighter, d: Dictionary, at: Vector3, dir: Vector2) -> void:
	var space := who.get_world_3d().direct_space_state
	var dir3 := Vector3(dir.x, dir.y, 0)
	var end := at + dir3 * 60.0
	var q := PhysicsRayQueryParameters3D.create(at, end, Layers.WORLD)
	var wall := space.intersect_ray(q)
	if wall:
		end = wall.position
	for f: Fighter in who.get_tree().get_nodes_in_group("fighters"):
		if f == who or f.team == who.team:
			continue
		var near := Geometry3D.get_closest_point_to_segment(f.center(), at, end)
		if near.distance_to(f.center()) < 0.75 * f.size:
			f.take_hit({"from": who, "damage": d.damage * who.power, "knock": Vector2(dir.x * d.knock, dir.y * d.knock + 4.0),
				"launch": true, "pos": near, "kind": "shot", "sfx": "kick"})
	if wall and wall.collider.has_meta("part"):
		Fx.stage.arena.hurt_part(wall.collider.get_meta("part"), d.damage * 2.0, end, dir3 * 10.0)
	Fx.beam(at, end)
	Fx.flash(end, Color(0.5, 0.95, 1, 0.9), 0.9, 0.2)
	Fx.burst(end, Color(0.6, 0.95, 1), 16, 12.0, 0.09)
	Fx.add_shake(0.5)


func _ready() -> void:
	_model = Node3D.new()
	add_child(_model)
	match kind:
		"bullet":
			Weapons.box(_model, Vector3(0.75, 0.085, 0.085), Color(1, 0.93, 0.6), Vector3(-0.2, 0, 0), Vector3.ZERO, 1.8)
			Weapons.box(_model, Vector3(1.1, 0.04, 0.04), Color(1, 0.6, 0.2), Vector3(-1.0, 0, 0), Vector3.ZERO, 1.2)
		"rocket":
			Weapons.tube(_model, 0.1, 0.5, Color(0.9, 0.9, 0.95), Vector3.ZERO)
			Weapons.tube(_model, 0.1, 0.2, Color(0.95, 0.2, 0.2), Vector3(0.34, 0, 0), 0.0)
			Weapons.ball(_model, 0.13, Color(1, 0.6, 0.1), Vector3(-0.32, 0, 0), Vector3(1.8, 0.8, 0.8), 1.5)
		"glove":
			Weapons.ball(_model, 0.36, Color(0.95, 0.16, 0.2), Vector3.ZERO, Vector3(1.15, 1, 1))
			Weapons.ball(_model, 0.15, Color(0.95, 0.16, 0.2), Vector3(-0.05, 0.3, 0.1))
			Weapons.tube(_model, 0.24, 0.22, Color.WHITE, Vector3(-0.38, 0, 0))
			life = 0.9
		"chicken":
			Weapons.ball(_model, 0.27, Color.WHITE, Vector3.ZERO, Vector3(1.2, 1, 1))
			Weapons.ball(_model, 0.16, Color.WHITE, Vector3(0.26, 0.24, 0))
			Weapons.ball(_model, 0.06, Color(0.95, 0.15, 0.15), Vector3(0.26, 0.42, 0))
			Weapons.tube(_model, 0.05, 0.13, Color(1, 0.6, 0.1), Vector3(0.46, 0.23, 0), 0.0)
			Weapons.ball(_model, 0.03, Color.BLACK, Vector3(0.33, 0.28, 0.14))
			life = 2.4
			bounces = 6
		"banana":
			for i in 3:
				var a := -0.6 + i * 0.6
				Weapons.tube(_model, 0.09, 0.22, Color(1, 0.88, 0.2), Vector3(a * 0.26, -absf(a) * 0.14, 0)).rotation_degrees.z = -90 - a * 55
			life = 2.5
		"blackhole":
			Weapons.ball(_model, 0.3, Color(0.03, 0.0, 0.07), Vector3.ZERO)
			life = 0.75
		"saw":
			Weapons.saw_disc(_model, 0.34, Vector3.ZERO)
			life = 2.6
			bounces = 7
	_model.rotation.z = atan2(vel.y, vel.x) if kind in ["bullet", "rocket", "glove"] else 0.0
	if kind == "chicken" and vel.x < 0:
		_model.rotation.y = PI


func _physics_process(dt: float) -> void:
	age += dt
	if not is_instance_valid(shooter):
		shooter = null
	if kind in ["chicken", "banana"]:
		vel.y -= 24.0 * dt
	if kind == "rocket":
		vel *= 1.0 + 0.9 * dt
		if int(age * 60.0) % 3 == 0:
			Fx.burst(global_position - vel.normalized() * 0.4, Color(0.75, 0.75, 0.8), 1, 1.0, 0.14, Vector3.UP, 180.0, 0.5, -1.0, true)
	if kind == "saw" or kind == "banana":
		_model.rotation.z -= signf(vel.x) * 24.0 * dt
	if kind == "chicken":
		_model.rotation.z = sin(age * 26.0) * 0.35
	if age > life:
		_expire()
		return
	var step := vel * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + vel.normalized() * 0.1)
	q.collision_mask = Layers.WORLD | Layers.PROP
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	var end := global_position + step
	if wall:
		end = wall.position
	if _touch_fighters(global_position, end):
		return
	if age > 0.03 and Fx.stage.arena.hit_switch((global_position + end) * 0.5, 0.2 + step.length() * 0.5):
		_expire()
		return
	if wall:
		_touch_wall(wall)
		return
	global_position = end
	if absf(end.x) > 48.0 or absf(end.y - Fx.stage.camera.position.y) > 34.0:
		queue_free()


func _radius() -> float:
	return {"bullet": 0.28, "rocket": 0.45, "glove": 0.6, "chicken": 0.5, "banana": 0.42, "blackhole": 0.3, "saw": 0.5}[kind]


func _touch_fighters(a: Vector3, b: Vector3) -> bool:
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if f.team == team and not (f == shooter and bounces > 0 and age > 0.35 and kind == "saw"):
			continue
		if _hit.has(f) or f.state == Fighter.DEAD and kind in ["blackhole", "chicken", "rocket"]:
			continue
		# Test the shot's path against the fighter's body line, hip to head.
		var base := f.limbs[0].global_position
		var head := f.limbs[1].global_position
		var foot := (f.limbs[7].global_position + f.limbs[9].global_position) * 0.5
		var best := INF
		var limb := 0
		var spot := base
		for seg: Array in [[head, base, 1], [base, foot, 0]]:
			var pts := Geometry3D.get_closest_points_between_segments(Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0),
				Vector3(seg[0].x, seg[0].y, 0), Vector3(seg[1].x, seg[1].y, 0))
			var d := pts[0].distance_to(pts[1])
			if d < best:
				best = d
				spot = pts[1]
				limb = 1 if seg[2] == 1 and spot.distance_to(Vector3(head.x, head.y, 0)) < 0.24 * f.size else 0
		if best > _radius() * lerpf(1.0, f.size, 0.6):
			continue
		if _strike(f, spot, limb):
			return true
	return false


## Returns true if the shot is used up or redirected.
func _strike(f: Fighter, at: Vector3, limb: int) -> bool:
	if f.state != Fighter.DEAD and f.invincible > 0.0:
		return false
	if kind == "rocket" or kind == "chicken":
		_blow_up()
		return true
	if kind == "blackhole":
		_open_hole()
		return true
	_hit[f] = true
	var dir := vel.normalized()
	var k: float = def.knock
	var verdict := f.take_hit({"from": shooter, "damage": def.damage * (shooter.power if shooter else 1.0),
		"knock": Vector2(dir.x * k, dir.y * k + k * 0.35), "launch": kind in ["glove", "saw", "banana"],
		"pos": at, "limb": limb, "kind": "shot", "sfx": {"glove": "bat", "saw": "fish", "banana": "slip"}.get(kind, "hit_body")})
	if kind == "bullet" and verdict == "hit":
		# Out of the other side.
		Fx.burst(Vector3(at.x, at.y, 0.4), f.color, 3 + int(def.damage * 0.35), 9.0 + k * 0.6, 0.085, dir, 24.0, 0.5, 20.0, true)
		Fx.spark(at, -dir, 3, 9.0, 40.0)
	if verdict == "parry":
		# Send it back where it came from.
		team = f.team
		shooter = f
		vel = -vel * 1.15
		_model.rotation.z += PI
		age = 0.0
		_hit.clear()
		return true
	if kind == "saw":
		return false
	queue_free()
	return true


func _touch_wall(wall: Dictionary) -> void:
	var n: Vector3 = wall.normal
	n.z = 0
	var arena: Arena = Fx.stage.arena
	var body := wall.collider as RigidBody3D
	if body and body.collision_layer & Layers.PROP:
		arena.hurt_box(body, def.damage, shooter)
	if wall.collider.has_meta("part"):
		arena.hurt_part(wall.collider.get_meta("part"), def.damage * (1.0 if kind == "bullet" else 1.6), wall.position, vel.normalized() * 8.0)
	if body:
		body.sleeping = false
		body.linear_velocity += vel.normalized() * def.knock * 0.4
	match kind:
		"rocket":
			_blow_up()
		"blackhole":
			_open_hole()
		"banana":
			Peel.place(wall.position, n, shooter, team)
			queue_free()
		"chicken", "saw":
			bounces -= 1
			if bounces < 0:
				_expire()
				return
			vel = vel.bounce(n.normalized()) * (0.85 if kind == "chicken" else 1.0)
			if kind == "chicken" and n.y > 0.5:
				vel.y = maxf(vel.y, 8.0)
				Sound.play("cluck", -8.0, 0.25)
			elif kind == "saw":
				_hit.clear()
				Sound.play("saw", -12.0, 0.2)
				Fx.burst(wall.position, Color(1, 0.8, 0.3), 6, 8.0, 0.05, n, 60.0)
			global_position = wall.position + n * 0.12
		_:
			_dent(wall, n)
			queue_free()


## A bullet's end: sparks off metal, splinters off wood, chips off stone.
func _dent(wall: Dictionary, n: Vector3) -> void:
	var stuff := "wood" if wall.collider is RigidBody3D else "stone"
	stuff = wall.collider.get_meta("stuff", stuff)
	if wall.collider.has_meta("barrel"):
		stuff = "metal"
	Fx.spark(wall.position, n, 9 if stuff == "metal" else 5, 14.0 if stuff == "metal" else 9.0, 48.0)
	if stuff != "metal":
		Fx.burst(wall.position, Color(Fx.stage.arena.scenery.tint(stuff), 0.7), 4, 3.0, 0.11, n, 50.0, 0.5, 4.0, true)
	if stuff == "metal" and randf() < 0.3:
		Sound.play("ricochet", -10.0, 0.12, 1.0, wall.position.x)
	else:
		Sound.play({"metal": "hit_metal", "wood": "hit_wood", "candy": "hit_wood", "paper": "hit_wood"}.get(stuff, "hit_stone"), -11.0, 0.1, 1.0, wall.position.x)


func _blow_up() -> void:
	if kind == "chicken":
		Fx.burst(global_position, Color.WHITE, 24, 9.0, 0.15, Vector3.UP, 180.0, 1.3, 3.0, true)
		Sound.play("cluck", 2.0)
	Fx.explode(global_position, 2.9 if kind == "rocket" else 2.4, def.damage, shooter)
	queue_free()


func _open_hole() -> void:
	var h := BlackHole.new()
	h.owner_fighter = shooter
	h.damage = def.damage
	h.position = global_position - vel.normalized() * 0.6
	Fx.stage.add_child(h)
	queue_free()


func _expire() -> void:
	if kind == "chicken" or kind == "rocket":
		_blow_up()
	elif kind == "blackhole":
		_open_hole()
	else:
		queue_free()
