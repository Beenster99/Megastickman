class_name Blood
extends Node3D
## A very fine mist of blood. Every speck falls where it falls and stays on the map until the map changes.
## Only for show, so every computer has its own.

## Specks lying around, and specks in the air. The oldest make way.
const MOST := 9000
const FLYING := 1500
const GRAVITY := 17.0
## Each speck looks where it is going only every so many ticks.
const TURNS := 3
## Just in front of the front side of every platform.
const FRONT := 1.0

var _lying: MultiMesh
var _flying: MultiMesh
## Specks in the air: {at, v, size, age}.
var _air: Array[Dictionary] = []
## What the specks lie on, by instance id: {body, was, slots}. "slots" says which speck is where on it.
var _beds := {}
## Which body each lying speck is on.
var _bed_of := PackedInt64Array()
var _next := 0
var _turn := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lying = _heap(MOST)
	_flying = _heap(FLYING, 1.35)
	_bed_of.resize(MOST)


func _heap(most: int, bright := 1.0) -> MultiMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	ball.material = paint
	var heap := MultiMesh.new()
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.use_colors = true
	heap.mesh = ball
	heap.instance_count = most
	heap.visible_instance_count = 0
	for i in most:
		heap.set_instance_color(i, Color(randf_range(0.42, 0.72) * bright, randf_range(0.0, 0.03), randf_range(0.01, 0.05)))
	var m := MultiMeshInstance3D.new()
	m.multimesh = heap
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-60, -60, -5), Vector3(120, 400, 10))
	add_child(m)
	return heap


## A puff of specks, most of them along "dir" and a few back the other way.
func spray(at: Vector3, dir: Vector3, count: int) -> void:
	for i in count:
		if _air.size() >= FLYING:
			return
		var back := randf() < 0.22
		var way := dir.rotated(Vector3.BACK, randfn(0.0, 0.62 if back else 0.34)) * (-0.45 if back else 1.0)
		# The finest drops are the fastest, and slow down the soonest.
		var fine := pow(randf(), 1.8)
		_air.append({"at": Vector3(at.x + randfn(0.0, 0.05), at.y + randfn(0.0, 0.05), randf_range(-0.2, 0.8)),
			"v": way * randf_range(1.5, 11.5) + Vector3(randfn(0.0, 0.7), randf_range(0.0, 2.6), 0),
			"size": lerpf(0.024, 0.062, fine), "age": 0.0})


func clear() -> void:
	_air.clear()
	_beds.clear()
	_bed_of.fill(0)
	_next = 0
	_lying.visible_instance_count = 0
	_flying.visible_instance_count = 0


## How many specks have landed.
func landed() -> int:
	return _lying.visible_instance_count


func _physics_process(dt: float) -> void:
	_carry()
	_turn += 1
	var space := get_world_3d().direct_space_state
	for i in range(_air.size() - 1, -1, -1):
		var s := _air[i]
		s.age += dt
		if (_turn + i) % TURNS != 0:
			continue
		var time: float = s.age
		s.age = 0.0
		s.v.y -= GRAVITY * time
		s.v *= exp(-2.4 * time)
		var step: Vector3 = s.v * time
		var from := Vector3(s.at.x, s.at.y, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + step, Layers.WORLD))
		# Thin platforms only stop what falls onto them.
		if hit and (hit.normal as Vector3).dot(s.v) < 0.0:
			_land(s, hit)
			_air.remove_at(i)
			continue
		s.at += step
		if s.at.y < -40.0:
			_air.remove_at(i)


func _process(_dt: float) -> void:
	# Drawn between the ticks too, or slow motion would show them jumping along.
	var part := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second * Engine.time_scale
	for i in _air.size():
		var s := _air[i]
		_flying.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s.size), s.at + s.v * (s.age + part)))
	_flying.visible_instance_count = _air.size()


## Sticks a speck to what it hit: on it, or running over its edge onto the side that faces the player.
func _land(s: Dictionary, hit: Dictionary) -> void:
	var body: Node3D = hit.collider
	var n: Vector3 = hit.normal
	var at := Vector3(hit.position.x, hit.position.y, clampf(s.at.z, -0.3, 0.9))
	var flat := Vector3(1.5, 0.6, 1.5) if absf(n.y) > 0.5 else Vector3(0.6, 1.5, 1.5)
	if randf() < 0.6:
		var deep := 0.3
		var shape: Shape3D = body.shape_owner_get_shape(body.shape_find_owner(hit.shape), 0) if body is CollisionObject3D else null
		if shape is BoxShape3D:
			deep = minf(0.55, (shape.size.y if absf(n.y) > 0.5 else shape.size.x) - 0.05)
		at -= n * maxf(0.0, deep) * pow(randf(), 2.2)
		at.z = FRONT
		flat = Vector3(1.0, 1.0, 0.4)
	var id := body.get_instance_id()
	if not _beds.has(id):
		_beds[id] = {"body": body, "was": body.global_transform, "slots": {}}
	var bed: Dictionary = _beds[id]
	var slot := _next
	_next = (_next + 1) % MOST
	if _bed_of[slot] != 0 and _beds.has(_bed_of[slot]):
		_beds[_bed_of[slot]].slots.erase(slot)
	_bed_of[slot] = id
	var spot := Transform3D(Basis.from_scale(flat * s.size), at)
	bed.slots[slot] = (bed.was as Transform3D).affine_inverse() * spot
	_lying.set_instance_transform(slot, spot)
	_lying.visible_instance_count = maxi(_lying.visible_instance_count, slot + 1)


## Moves the specks along with moving platforms, and drops them when what they were on breaks.
func _carry() -> void:
	for id: int in _beds.keys():
		var bed: Dictionary = _beds[id]
		if not is_instance_valid(bed.body) or not bed.body.is_inside_tree() or not bed.body.collision_layer & Layers.WORLD:
			for slot: int in bed.slots:
				var spot: Transform3D = bed.was * bed.slots[slot]
				if _air.size() < FLYING:
					_air.append({"at": spot.origin, "v": Vector3(randfn(0.0, 0.6), 0, 0), "size": spot.basis.get_scale().x, "age": 0.0})
				_bed_of[slot] = 0
				_lying.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			_beds.erase(id)
			continue
		var now: Transform3D = bed.body.global_transform
		if now.is_equal_approx(bed.was):
			continue
		bed.was = now
		for slot: int in bed.slots:
			_lying.set_instance_transform(slot, now * bed.slots[slot])
