extends Node
## Screen shake, slow motion, particles and small floating notes. Autoloaded as Fx.

var shake := 0.0
## Whether blows draw blood on this computer.
var gore := true:
	set(on):
		gore = on
		if not on and is_instance_valid(stage) and stage.has_node("Blood"):
			(stage.get_node("Blood") as Blood).clear()
## 3D node that effects are added to. Set by the running match.
var stage: Node3D
var font: Font = preload("res://fonts/LilitaOne.ttf")

## The movement was tuned in steps of 1/120 s. set_speed() changes the clock and the number of steps together,
## so every step stays as it was, and fighters jump just as far at any speed.
const STEPS := 120.0
## Steps per second at the normal speed. The same as physics_ticks_per_second in project.godot.
const NORMAL := 106.0
## How long the last knockout of a round is stretched out, in real seconds.
const FINAL_S := 3.2

## How fast game time runs compared to real time.
var pace := NORMAL / STEPS

var _slow_until := 0
var _slow_scale := 1.0
var _slow_end := 1.0
var _slow_ms := 1.0
var _meshes := {}
var _mats := {}
var _star: ArrayMesh
var _lights := 0


func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * (1.2 + shake * 3.5))
	if get_tree().paused:
		return
	var left := _slow_until - Time.get_ticks_msec()
	Engine.time_scale = pace * (lerpf(_slow_scale, _slow_end, pow(1.0 - left / _slow_ms, 2.0)) if left > 0 else 1.0)


func add_shake(amount: float) -> void:
	Net.share(["shake", amount])
	shake = minf(1.6, shake + amount)


## Slows the whole game for a moment, measured in real seconds. With "end" it picks up speed on the way.
func slow(seconds: float, scale := 0.05, end := -1.0) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if Time.get_ticks_msec() < _slow_until and _slow_until > until:
		return
	_slow_until = until
	_slow_scale = scale
	_slow_end = end if end > 0.0 else scale
	_slow_ms = maxf(1.0, seconds * 1000.0)


## Sets how fast the whole game runs, where 100 is normal.
func set_speed(percent: int) -> void:
	var steps := roundi(NORMAL * percent / 100.0)
	pace = steps / STEPS
	Engine.physics_ticks_per_second = steps


func reset() -> void:
	_slow_until = 0
	Engine.time_scale = pace
	shake = 0.0


func flat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s%.1f" % [color.to_html(), glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color * (1.0 + glow)
		m.albedo_color.a = color.a
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]


func _particle_mesh(color: Color, size: float, round_shape: bool) -> Mesh:
	var key := "%s%.2f%s" % [color.to_html(), size, round_shape]
	if not _meshes.has(key):
		var m: PrimitiveMesh
		if round_shape:
			m = SphereMesh.new()
			m.radius = size
			m.height = size * 2.0
			m.radial_segments = 8
			m.rings = 4
		else:
			m = BoxMesh.new()
			m.size = Vector3.ONE * size
		m.material = flat(color, 0.4)
		_meshes[key] = m
	return _meshes[key]


func burst(pos: Vector3, color: Color, count := 12, speed := 7.0, size := 0.09,
		dir := Vector3.UP, spread := 180.0, life := 0.45, gravity := 14.0, round_shape := false) -> void:
	Net.share(["burst", pos, color, count, speed, size, dir, spread, life, gravity, round_shape])
	if not is_instance_valid(stage):
		return
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.mesh = _particle_mesh(color, size, round_shape)
	p.direction = dir
	p.spread = spread
	p.flatness = 0.6
	p.gravity = Vector3(0, -gravity, 0)
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	stage.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)


## A flash that swells and fades: impacts, muzzle flashes, explosions.
func flash(pos: Vector3, color: Color, radius: float, time := 0.12) -> void:
	Net.share(["flash", pos, color, radius, time])
	if not is_instance_valid(stage):
		return
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 10
	m.mesh = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	m.material_override = mat
	stage.add_child(m)
	m.global_position = pos
	m.scale = Vector3.ONE * radius * 0.4
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "scale", Vector3.ONE * radius, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, time * 1.4).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(m.queue_free)


## Fire, light and smoke at the end of a barrel.
func muzzle(pos: Vector3, angle: float, size: float, tint: Color, who := 0) -> void:
	Net.share(["muzzle", pos, angle, size, tint, who])
	if not is_instance_valid(stage):
		return
	if stage is Fight and stage.remote:
		for f: Fighter in stage.fighters:
			if f.net_id == who:
				f.kick_back()
	if size <= 0.0:
		return
	var dir := Vector3(cos(angle), sin(angle), 0)
	var n := Node3D.new()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(n)
	n.global_position = Vector3(pos.x, pos.y, 0.35)
	n.rotation.z = angle
	n.scale = Vector3.ONE * size * randf_range(1.15, 1.6)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = _flash_mesh()
		m.material_override = flat(tint if i == 0 else Color(1, 1, 0.92), 0.9)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.scale = Vector3(1, [1, -1].pick_random(), 1) * (1.0 if i == 0 else 0.55)
		m.position.z = i * 0.05
		m.rotation.z = randf_range(-0.08, 0.08)
		n.add_child(m)
	if _lights < 6:
		_lights += 1
		var l := OmniLight3D.new()
		l.light_color = tint
		l.light_energy = 5.0 + size * 2.0
		l.omni_range = 5.0 + size * 3.5
		l.position = Vector3(0.3, 0, 1.2)
		n.add_child(l)
		n.tree_exited.connect(func() -> void: _lights -= 1)
	var tw := n.create_tween()
	tw.tween_interval(0.04)
	tw.tween_property(n, "scale", n.scale * Vector3(0.6, 0.12, 1), 0.05)
	tw.tween_callback(n.queue_free)
	Net.hold_fx()
	# A round glow, so the shot lights up the air around it.
	flash(n.global_position + dir * 0.25 * size, Color(tint.lightened(0.3), 0.55), 0.55 * size, 0.07)
	spark(n.global_position, dir, 5 + int(size * 9.0), 15.0 + size * 9.0, 17.0, tint.lightened(0.35))
	Net.free_fx()
	_puff(n.global_position + dir * 0.35 * size, dir, size)


## A star of flame that reaches forward.
func _flash_mesh() -> ArrayMesh:
	if _star:
		return _star
	var rim := [Vector2(-0.12, 0.0), Vector2(0.0, 0.12), Vector2(0.1, 0.52), Vector2(0.26, 0.16), Vector2(0.62, 0.34), Vector2(0.6, 0.1),
		Vector2(1.35, 0.0), Vector2(0.62, -0.12), Vector2(0.7, -0.4), Vector2(0.28, -0.15), Vector2(0.06, -0.46), Vector2(0.0, -0.12)]
	var verts := PackedVector3Array()
	for i in rim.size():
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % rim.size()]
		verts.append_array([Vector3(0.18, 0, 0), Vector3(b.x, b.y, 0), Vector3(a.x, a.y, 0)])
		verts.append_array([Vector3(0.18, 0, 0), Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	_star = ArrayMesh.new()
	_star.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _star


func _puff(pos: Vector3, dir: Vector3, size: float) -> void:
	Net.hold_fx()
	burst(pos, Color(0.72, 0.72, 0.76, 0.35), 3 + int(size * 3.0), 3.6, 0.17 * size, dir, 24.0, 0.75, -1.5, true)
	# Gas out of both sides of the barrel.
	for side: float in [-1.0, 1.0]:
		burst(pos, Color(1, 0.62, 0.2, 0.8), 1 + int(size * 2.0), 6.0, 0.07 * size, Vector3(-dir.y, dir.x, 0) * side, 14.0, 0.12, 0.0, true)
	Net.free_fx()


## Streaks of hot metal.
func spark(pos: Vector3, dir: Vector3, count: int, speed: float, spread := 35.0, tint := Color(1, 0.85, 0.5)) -> void:
	Net.share(["spark", pos, dir, count, speed, spread, tint])
	if not is_instance_valid(stage):
		return
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.34
	p.lifetime_randomness = 0.6
	var key := "spark" + tint.to_html()
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = Vector3(0.035, 0.42, 0.035)
		m.material = flat(tint, 1.0)
		_meshes[key] = m
	p.mesh = _meshes[key]
	p.particle_flag_align_y = true
	p.direction = dir
	p.spread = spread
	p.flatness = 0.8
	p.gravity = Vector3(0, -30, 0)
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(p)
	p.global_position = Vector3(pos.x, pos.y, 0.4)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)


## An empty cartridge hopping out of the side of a gun.
func shell(pos: Vector3, back: float, kind: String) -> void:
	Net.share(["shell", pos, back, kind])
	if not is_instance_valid(stage):
		return
	var heap := stage.get_node_or_null("Shells") as Shells
	if heap == null:
		heap = Shells.new()
		heap.name = "Shells"
		stage.add_child(heap)
	heap.add(pos, back, kind)


## A fine red mist that settles on the map. Friends are told of it even with gore off here, as they choose for themselves.
func blood(pos: Vector3, dir: Vector3, count: int) -> void:
	Net.share(["blood", pos, dir, count])
	if not gore or not is_instance_valid(stage):
		return
	var pool := stage.get_node_or_null("Blood") as Blood
	if pool == null:
		pool = Blood.new()
		pool.name = "Blood"
		stage.add_child(pool)
	pool.spray(pos, dir, count)
	Net.hold_fx()
	burst(Vector3(pos.x, pos.y, 0.45), Color(0.6, 0.02, 0.04, 0.4), count / 5, 5.0, 0.05, dir, 32.0, 0.32, 3.0, true)
	Net.free_fx()


## Shows where something is about to turn up.
func arrive(pos: Vector3, tint: Color) -> void:
	Net.share(["arrive", pos, tint])
	if not is_instance_valid(stage):
		return
	Net.hold_fx()
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.rings = 28
	t.ring_segments = 5
	ring.mesh = t
	ring.material_override = flat(tint, 0.8)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ring.rotation.x = PI * 0.5
	stage.add_child(ring)
	ring.global_position = Vector3(pos.x, pos.y, 0.3)
	ring.scale = Vector3.ONE * 2.4
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 0.12, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func() -> void:
		Net.hold_fx()
		flash(ring.global_position, Color(1, 1, 0.92, 0.95), 0.95, 0.14)
		spark(ring.global_position, Vector3.UP, 16, 13.0, 180.0, tint)
		Sound.play("arrive", -4.0, 0.05, 1.0, pos.x)
		Net.free_fx()
		ring.queue_free())
	Net.free_fx()


## The last knockout of a round: seconds of super slow motion, close up.
func final_kill(who: int) -> void:
	Net.share(["final", who])
	if not stage is Fight:
		return
	for f: Fighter in stage.fighters:
		if f.net_id == who:
			stage.focus = f
			Net.hold_fx()
			flash(f.center(), Color(1, 1, 1, 0.9), 1.9, 0.06)
			spark(f.center(), Vector3.UP, 26, 17.0, 180.0, f.color.lightened(0.4))
			Net.free_fx()
	slow(FINAL_S, 0.09, 0.3)


## Pieces of something that broke: "wood", "glass", "stone", "metal", "ice", "paper" or "candy".
func debris(pos: Vector3, stuff: String, area: Vector2, tint: Color, push := Vector3.ZERO) -> void:
	Net.share(["debris", pos, stuff, area, tint, push])
	Net.hold_fx()
	var shape: Vector3 = {"wood": Vector3(0.62, 0.11, 0.1), "glass": Vector3(0.24, 0.3, 0.02), "stone": Vector3(0.32, 0.26, 0.26), "metal": Vector3(0.4, 0.24, 0.04),
		"ice": Vector3(0.3, 0.26, 0.2), "paper": Vector3(0.34, 0.26, 0.01), "candy": Vector3(0.28, 0.24, 0.24)}.get(stuff, Vector3.ONE * 0.25)
	var many := clampi(int(area.x * area.y * 3.0) + 8, 8, 34)
	for k in 2:
		var p := _throw_bits(pos, shape * (1.0 if k == 0 else 0.5), tint.lightened(0.12 * k), many if k == 0 else many, 7.0 + k * 3.0,
			(Vector3.UP * 0.7 + push * 0.12).normalized(), 75.0, 1.4 if stuff != "paper" else 2.2)
		if p:
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(area.x * 0.5, area.y * 0.5, 0.5)
			if stuff == "paper":
				p.gravity = Vector3(0, -5, 0)
	burst(pos, Color(tint.lightened(0.4), 0.4), 8, 3.0, 0.3, Vector3.UP, 180.0, 0.8, -0.5, true)
	Net.free_fx()


func _throw_bits(pos: Vector3, shape: Vector3, tint: Color, many: int, speed: float, dir: Vector3, spread: float, life: float) -> CPUParticles3D:
	if not is_instance_valid(stage):
		return null
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = many
	p.lifetime = life
	var key := "bit%s%s" % [tint.to_html(), shape]
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = shape
		m.material = Toon.make(tint, 0.0, 0.0)
		_meshes[key] = m
	p.mesh = _meshes[key]
	p.direction = dir
	p.spread = spread
	p.flatness = 0.7
	p.gravity = Vector3(0, -24, 0)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.particle_flag_rotate_y = false
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -900.0
	p.angular_velocity_max = 900.0
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.75, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
	return p


func impact(pos: Vector3, power: float, color: Color) -> void:
	Net.share(["impact", pos, power, color])
	Net.hold_fx()
	var p := Vector3(pos.x, pos.y, 0.5)
	burst(p, color, 5 + int(power * 9), 5.0 + power * 7.0, 0.06 + power * 0.03, Vector3.UP, 140.0, 0.6, 20.0, true)
	add_shake(0.06 + power * 0.25)
	if power > 0.5 and not (stage is Fight and stage.remote):
		slow(0.05, 0.2)
	Net.free_fx()


## The streak a rail gun leaves.
func beam(at: Vector3, end: Vector3) -> void:
	Net.share(["beam", at, end])
	if not is_instance_valid(stage):
		return
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(at.distance_to(end), 0.16, 0.16)
	b.material = flat(Color(0.45, 0.95, 1), 0.8)
	m.mesh = b
	m.position = (at + end) * 0.5
	m.rotation.z = atan2(end.y - at.y, end.x - at.x)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(1, 0.01, 0.01), 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)


## Damages, launches and shakes everything within the radius.
func explode(pos: Vector3, radius: float, damage: float, source: Fighter, force := 17.0) -> void:
	flash(pos, Color(1, 0.75, 0.25, 0.95), radius * 0.8, 0.2)
	flash(pos, Color(1, 1, 0.9, 1), radius * 0.45, 0.12)
	burst(pos, Color(1, 0.55, 0.15), 26, 15.0, 0.2, Vector3.UP, 180.0, 0.6, 5.0, true)
	burst(pos, Color(0.25, 0.22, 0.3), 18, 9.0, 0.28, Vector3.UP, 180.0, 0.9, -2.0, true)
	add_shake(0.9)
	slow(0.05, 0.1)
	burst(pos, Color(0.35, 0.33, 0.38, 0.5), 14, 5.0, 0.5, Vector3.UP, 180.0, 1.5, -2.5, true)
	Sound.play("boom", 1.0, 0.06, 1.0, pos.x)
	if stage is Fight and stage.arena:
		stage.arena.shake_apart(pos, radius, damage, source)
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		var d := f.center() - pos
		d.z = 0
		var reach := radius + 0.4 * f.size
		if d.length() < reach:
			var k := 1.0 - 0.55 * d.length() / reach
			var push := (d.normalized() + Vector3(0, 0.55, 0)).normalized() * force * k
			f.take_hit({"from": source, "damage": damage * k, "knock": Vector2(push.x, push.y),
				"launch": true, "pos": f.center(), "kind": "blast", "quiet": true})
	for b: RigidBody3D in get_tree().get_nodes_in_group("props"):
		var d := b.global_position - pos
		if d.length() < radius * 1.3 and not b.freeze:
			b.sleeping = false
			b.linear_velocity += (d.normalized() + Vector3(0, 0.4, 0)) * force * 0.7
			b.angular_velocity.z += randf_range(-9, 9)
