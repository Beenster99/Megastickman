class_name BlackHole
extends Node3D
## Drags in every fighter and loose object, then bursts.

const REACH := 9.0

var owner_fighter: Fighter
var damage := 30.0
var age := 0.0
var _core: Node3D
var _rings: Array[Node3D] = []


func _ready() -> void:
	_core = Weapons.ball(self, 0.7, Color(0.02, 0.0, 0.05), Vector3.ZERO)
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.95 + i * 0.35
		t.outer_radius = 1.05 + i * 0.35
		t.material = Fx.flat([Color(0.8, 0.3, 1), Color(0.4, 0.5, 1), Color(1, 0.4, 0.7)][i], 0.6)
		var m := MeshInstance3D.new()
		m.mesh = t
		m.rotation = Vector3(1.1 + i * 0.3, i * 0.7, 0)
		add_child(m)
		_rings.append(m)
	scale = Vector3.ONE * 0.1
	if process_mode != PROCESS_MODE_DISABLED:
		Sound.play("blackhole", 2.0, 0.0)


func spin(dt: float) -> void:
	for i in _rings.size():
		_rings[i].rotate_object_local(Vector3.UP, dt * (5.0 + i * 2.0))
		_rings[i].rotate_z(dt * (2.0 - i * 1.5))


func _physics_process(dt: float) -> void:
	age += dt
	if not is_instance_valid(owner_fighter):
		owner_fighter = null
	scale = Vector3.ONE * minf(1.0, 0.1 + age * 3.0) * (1.0 + sin(age * 20.0) * 0.05)
	spin(dt)
	Fx.add_shake(dt * 1.5)
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		var d := global_position - f.center()
		d.z = 0
		var r := d.length()
		if r > REACH or r < 0.05 or f.invincible > 0.0:
			continue
		if f.state != Fighter.DEAD and f.state != Fighter.RAGDOLL and r < REACH * 0.62 and age > 0.2 and f != owner_fighter:
			f.ragdoll(Vector2.ZERO, f.center(), 0.6)
		var pull := d / r * (1.0 - r / REACH * 0.6) * 70.0 * dt
		if f.is_down():
			for b in f.limbs:
				b.linear_velocity = (b.linear_velocity + pull * 1.6) * (1.0 - dt * 1.5)
		else:
			f.mover.velocity += pull
	for b: RigidBody3D in get_tree().get_nodes_in_group("props"):
		var d := global_position - b.global_position
		if d.length() < REACH and not b.freeze:
			b.sleeping = false
			b.linear_velocity += d.normalized() * 55.0 * dt
	if age > 2.3:
		Fx.explode(global_position, 3.4, damage, owner_fighter, 20.0)
		Fx.flash(global_position, Color(0.8, 0.4, 1, 0.9), 4.0, 0.35)
		queue_free()
