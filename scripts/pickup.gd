class_name Pickup
extends RigidBody3D
## A weapon or power-up lying in, falling into, or thrown across the arena.

var item := "pistol"
var thrower: Fighter
var age := 0.0
var _chute: Node3D
var _halo: MeshInstance3D


static func make(id: String, rounds := -1, falling := true) -> Pickup:
	var p := Pickup.new()
	p.item = id
	p.set_meta("weapon", id)
	p.collision_layer = Layers.PICKUP
	p.collision_mask = Layers.WORLD | Layers.PROP
	p.axis_lock_linear_z = true
	p.axis_lock_angular_x = true
	p.axis_lock_angular_y = true
	p.mass = 2.0
	p.angular_damp = 1.0
	var cs := CollisionShape3D.new()
	if id in ["heal", "mega"]:
		var s := SphereShape3D.new()
		s.radius = 0.35
		cs.shape = s
		p.set_meta("ammo", 0)
		p._orb(id)
	else:
		var b := BoxShape3D.new()
		b.size = Vector3(0.9, 0.25, 0.3)
		cs.shape = b
		cs.position.x = 0.25
		p.set_meta("ammo", Weapons.DEFS[id].ammo if rounds < 0 else rounds)
		p.add_child(Weapons.model(id))
	p.add_child(cs)
	if falling:
		p.gravity_scale = 0.16
		p.linear_damp = 0.6
		p._parachute()
	return p


func is_weapon() -> bool:
	return not item in ["heal", "mega"]


func _orb(id: String) -> void:
	if id == "heal":
		Weapons.ball(self, 0.34, Color(0.95, 0.97, 1), Vector3.ZERO)
		Weapons.box(self, Vector3(0.4, 0.13, 0.13), Color(0.95, 0.15, 0.25), Vector3(0, 0, 0.3))
		Weapons.box(self, Vector3(0.13, 0.4, 0.13), Color(0.95, 0.15, 0.25), Vector3(0, 0, 0.3))
	else:
		Weapons.ball(self, 0.4, Color(1, 0.25, 0.85), Vector3.ZERO, Vector3.ONE, 0.6)
		# A little strong man inside, arms up.
		var pale := Color(1, 0.95, 1)
		Weapons.ball(self, 0.09, pale, Vector3(0, 0.17, 0.4))
		for l: Array in [[Vector3(0, -0.02, 0.4), 0.2, 0.0], [Vector3(-0.13, 0.08, 0.4), 0.2, 50.0], [Vector3(0.13, 0.08, 0.4), 0.2, -50.0], [Vector3(-0.07, -0.18, 0.4), 0.18, -25.0], [Vector3(0.07, -0.18, 0.4), 0.18, 25.0]]:
			Weapons.box(self, Vector3(0.055, l[1], 0.05), pale, l[0], Vector3(0, 0, l[2]))


func _parachute() -> void:
	_chute = Node3D.new()
	add_child(_chute)
	Weapons.ball(_chute, 0.7, Color(1, 0.45, 0.3), Vector3(0.2, 1.5, 0), Vector3(1, 0.55, 1))
	for x in [-0.55, 0.2, 0.95]:
		var t := Weapons.box(_chute, Vector3(0.025, 1.45, 0.025), Color(0.95, 0.95, 0.95), Vector3(lerpf(0.2, x, 0.5), 0.75, 0))
		t.rotation.z = -(x - 0.2) * 0.5


func _ready() -> void:
	add_to_group("pickups")
	contact_monitor = true
	max_contacts_reported = 2
	_halo = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.62
	t.outer_radius = 0.68
	t.rings = 24
	t.ring_segments = 6
	_halo.mesh = t
	_halo.rotation.x = PI * 0.5
	_halo.position = Vector3(0.15, 0, -0.2)
	_halo.material_override = Fx.flat(Color(1, 1, 1, 0.55))
	add_child(_halo)


func _physics_process(dt: float) -> void:
	age += dt
	if not is_instance_valid(thrower):
		thrower = null
	_halo.scale = Vector3.ONE * (1.0 + sin(age * 5.0) * 0.12)
	if _chute:
		rotation.z = sin(age * 2.5) * 0.15
		if get_contact_count() > 0 or thrower:
			_cut_chute()
	if age > 22.0 or global_position.y < maxf(-14.0, Fx.stage.arena.lava_y - 0.5):
		queue_free()
		return
	if not is_weapon():
		_touch_orb()
	elif thrower and linear_velocity.length() > 9.0:
		_touch_thrown()
	elif thrower and age > 0.3:
		thrower = null


func falling() -> bool:
	return _chute != null


## Packs the parachute away, on a copy that only shows what another computer says.
func fold() -> void:
	if _chute:
		_chute.queue_free()
		_chute = null


func _cut_chute() -> void:
	gravity_scale = 1.0
	linear_damp = 0.1
	_chute.queue_free()
	_chute = null


func _touch_orb() -> void:
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if not f.alive() or f.has_meta("no_orbs") or f.center().distance_to(global_position) > 1.0 * f.size + 0.2:
			continue
		if item == "heal":
			f.hp = minf(f.max_hp, f.hp + 40.0)
			Sound.play("heal")
			Fx.burst(f.center(), Color(0.4, 1, 0.5), 14, 5.0, 0.13, Vector3.UP, 90.0, 0.7, -3.0)
		else:
			f.go_mega(9.0)
		queue_free()
		return


func _touch_thrown() -> void:
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if f == thrower or f.team == thrower.team or not f.alive():
			continue
		if f.center().distance_to(global_position) < 0.95 * f.size:
			f.take_hit({"from": thrower, "damage": 12.0, "knock": Vector2(signf(linear_velocity.x) * 8.0, 6.0),
				"launch": true, "pos": global_position, "kind": "shot", "sfx": "pan" if item == "pan" else "bat"})
			linear_velocity = Vector3(-linear_velocity.x * 0.2, 5.0, 0)
			thrower = null
			return
