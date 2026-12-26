class_name Shells
extends Node3D
## Spent cartridges: they tumble, bounce, roll to a stop and lie around for a while.
## Only for show, so every computer has its own.

const MOST := 110
const LIFE := 6.0

var _list: Array[Dictionary] = []
var _heaps := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for kind: String in ["brass", "red"]:
		var c := CylinderMesh.new()
		c.top_radius = 0.06 if kind == "brass" else 0.08
		c.bottom_radius = c.top_radius
		c.height = 0.28 if kind == "brass" else 0.32
		c.radial_segments = 8
		c.rings = 1
		c.material = Toon.make(Color(1, 0.74, 0.25) if kind == "brass" else Color(0.9, 0.14, 0.12), 0.012, 0.25)
		var heap := MultiMesh.new()
		heap.transform_format = MultiMesh.TRANSFORM_3D
		heap.mesh = c
		heap.instance_count = MOST
		heap.visible_instance_count = 0
		var m := MultiMeshInstance3D.new()
		m.multimesh = heap
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-60, -60, -5), Vector3(120, 400, 10))
		add_child(m)
		_heaps[kind] = heap


func add(at: Vector3, back: float, kind: String) -> void:
	if _list.size() >= MOST:
		_list.pop_front()
	_list.append({"at": Vector3(at.x, at.y, randf_range(0.25, 0.6)), "v": Vector3(back * randf_range(2.0, 5.5), randf_range(4.5, 8.0), 0),
		"a": randf() * TAU, "spin": randf_range(-24.0, 24.0), "kind": kind, "age": 0.0, "on": null, "off": Vector3.ZERO, "rang": false})


func clear() -> void:
	_list.clear()


func _physics_process(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var shown := {"brass": 0, "red": 0}
	for i in range(_list.size() - 1, -1, -1):
		var s: Dictionary = _list[i]
		s.age += dt
		if s.age > LIFE:
			_list.remove_at(i)
			continue
		if s.on != null:
			# Lying on something, which may move or break.
			if is_instance_valid(s.on) and s.on.collision_layer & Layers.WORLD:
				s.at = s.on.global_position + s.off
			else:
				s.on = null
		else:
			_fly(s, dt, space)
		var heap: MultiMesh = _heaps[s.kind]
		var b := Basis(Vector3.BACK, s.a).scaled(Vector3.ONE * clampf((LIFE - s.age) * 2.0, 0.01, 1.0))
		heap.set_instance_transform(shown[s.kind], Transform3D(b, s.at))
		shown[s.kind] += 1
	for kind: String in shown:
		_heaps[kind].visible_instance_count = shown[kind]


func _fly(s: Dictionary, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	s.v.y -= 26.0 * dt
	s.a += s.spin * dt
	var step: Vector3 = s.v * dt
	var from := Vector3(s.at.x, s.at.y, 0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + step + step.normalized() * 0.05, Layers.WORLD))
	# Thin platforms only stop what falls onto them.
	if hit.is_empty() or (hit.normal as Vector3).dot(s.v) >= 0.0:
		s.at += step
		return
	var n: Vector3 = hit.normal
	s.at = Vector3(hit.position.x, hit.position.y, s.at.z) + n * 0.07
	if not s.rang:
		s.rang = true
		Net.hold_fx()
		Sound.play("casing", -15.0 if s.kind == "brass" else -11.0, 0.12, 1.0 if s.kind == "brass" else 0.6, s.at.x)
		Net.free_fx()
	if n.y > 0.5 and absf(s.v.y) < 2.6:
		s.on = hit.collider
		s.off = s.at - (hit.collider as Node3D).global_position
		s.a = PI * 0.5 + randf_range(-0.08, 0.08)
		return
	s.v = s.v.bounce(n) * Vector3(0.6, 0.42, 0)
	s.spin = randf_range(-26.0, 26.0)
