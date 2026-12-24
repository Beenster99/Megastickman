extends Node
## Screen shake, slow motion, particles and small floating notes. Autoloaded as Fx.

var shake := 0.0
## 3D node that effects are added to. Set by the running match.
var stage: Node3D
var font: Font = preload("res://fonts/LilitaOne.ttf")

var _slow_until := 0
var _slow_scale := 1.0
var _meshes := {}
var _mats := {}


func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * (1.2 + shake * 3.5))
	if get_tree().paused:
		return
	Engine.time_scale = _slow_scale if Time.get_ticks_msec() < _slow_until else 1.0


func add_shake(amount: float) -> void:
	Net.share(["shake", amount])
	shake = minf(1.6, shake + amount)


## Slows the whole game for a moment, measured in real seconds.
func slow(seconds: float, scale := 0.05) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if Time.get_ticks_msec() < _slow_until and _slow_until > until:
		return
	_slow_until = until
	_slow_scale = scale


func reset() -> void:
	_slow_until = 0
	Engine.time_scale = 1.0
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


## A small note that drifts up, for the co-op modes.
func word(pos: Vector3, text: String, color: Color, size := 1.0) -> void:
	Net.share(["word", pos, text, color, size])
	if not is_instance_valid(stage):
		return
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = 0.0034 * minf(size, 1.4)
	l.modulate = color
	l.outline_modulate = Color(0.06, 0.04, 0.1)
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.6, 1.2)
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.8, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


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
	Sound.play("boom", 1.0)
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
		if d.length() < radius * 1.3:
			b.sleeping = false
			b.linear_velocity += (d.normalized() + Vector3(0, 0.4, 0)) * force * 0.7
			b.angular_velocity.z += randf_range(-9, 9)
