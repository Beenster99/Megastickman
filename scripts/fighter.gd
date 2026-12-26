class_name Fighter
extends Node3D
## A stick fighter made of ten jointed Jolt rigid bodies.
##
## A CharacterBody3D ("mover") handles running, jumping and landing. Every tick
## the limbs are driven toward an animated pose by setting their velocities,
## scaled by a per-limb muscle strength. A hit drops the muscle of whatever it
## struck, so that limb flops and recovers. At zero muscle the same bodies are
## a plain ragdoll, so there is never a switch between "animated" and "physics".

signal died(victim: Fighter, killer: Fighter)
signal hurt(victim: Fighter, amount: float)

enum { FREE, ATTACK, STUN, RAGDOLL, HOLD, HELD, DODGE, DEAD, HANG, CLAMBER, SWING }

const RUN := 10.0
const JUMP := 13.2
## How fast someone lying down gets along.
const CRAWL := 2.6
const GRAVITY := 26.0
const PARENTS := [-1, 0, 0, 2, 0, 4, 0, 6, 0, 8]
const LENGTHS := [Pose.SPINE, Pose.NECK, Pose.ARM, Pose.FORE, Pose.ARM, Pose.FORE,
	Pose.THIGH, Pose.SHIN, Pose.THIGH, Pose.SHIN]
## How far above the feet the hands are when both arms are stretched up.
const REACH_UP := 1.8
const HEAD_R := 0.185
## How far each joint may bend while limp, in degrees relative to its parent,
## for a fighter facing right. Torso-relative limits for shoulders are wide.
const LIMITS := [[0, 0], [-40, 40], [-170, 170], [0, 145], [-170, 170], [0, 145],
	[-45, 125], [-140, 0], [-45, 125], [-140, 0]]
## How stiff and how damped the spring of each limb is.
const SPRING := [4.5, 3.4, 3.6, 3.2, 3.6, 3.2, 6.5, 6.5, 6.5, 6.5]
const DAMPING := [0.5, 0.2, 0.26, 0.22, 0.26, 0.22, 0.5, 0.5, 0.5, 0.5]

var index := 0
var title := "P1"
var color := Color.ORANGE
var team := 0
var size := 1.0
var base_size := 1.0
var max_hp := 100.0
var hp := 100.0
var guard := 100.0
var power := 1.0
var speed := 1.0
var toughness := 1.0
var accessory := ""
var ctl := Ctl.new()
var brain: RefCounted
var state := FREE
var face := 1.0
var weapon := ""
var ammo := 0
var kills := 0
var invincible := 0.0
var mega_time := 0.0
var blocking := false
var on_floor := false
## Lying flat on the ground, for as long as down is held.
var prone := false
var last_attacker: Fighter
var match_node: Node
## Identifies this fighter to the other computers in an online game.
var net_id := 0
## True for a copy that only shows what the host's computer says.
var puppet := false
## Whether it is showing white this instant, because nothing can touch it.
var blinking := false

var mover: CharacterBody3D
var limbs: Array[RigidBody3D] = []

var _shape: CollisionShape3D
var _joints: Array[Joint3D] = []
var _muscle := PackedFloat32Array()
var _pose := Pose.guard()
## The angle of every limb in the pose that _solve() last worked out.
var _angles := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var _own: Array[RID] = []
var _weapon_node: Node3D
var _phase := 0.0
var _spin := 0.0
## Loose balance: how far the body leans off its pose, and how squashed it is.
var _lean := 0.0
var _sway := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _last_v := Vector3.ZERO
var _time := 0.0
var _state_time := 0.0
var _move_name := ""
var _move: Dictionary = {}
var _hit_set := {}
var _combo := 0
var _combo_time := 0.0
var _queued := ""
var _queue_time := 0.0
var _aim := Vector2.RIGHT
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps := 1
var _stun := 0.0
var _down := 0.0
var _poise := 0
var _poise_time := 0.0
var _block_time := 0.0
var _flick := false
var _fire_wait := 0.0
var _kick_back := 0.0
var _hold: Fighter
var _holder: Fighter
var _hold_hits := 0
var _last_hit_time := -10.0
var _dropping := 0.0
## How long down has been held while standing on something.
var _low_time := 0.0
## True while the body that bumps into things is as low as someone lying down.
var _low_shape := false
var _throw_plan := Vector2.ZERO
var _oneway_ignored := {}
var _prev_tip := Vector3.ZERO
var _parts: Array[MeshInstance3D] = []
var _fired_at := -10000
var _spun := 0.0
## The ledge being held: {s, x, dir}. "x" is how far along the platform it is.
var _ledge := {}
var _let_go := 0.0
var _climb_from := Vector3.ZERO
## The rope being swung on, and how far down it the hands are.
var on_rope := {}
var grip := 0.0
var _step_at := 0.0
var _wall_at := 0.0
## How far a body lying down is moved along to stay out of a wall.
var _shift := 0.0
var _voice_at := 0.0
var _foot := 0


func _ready() -> void:
	add_to_group("fighters")


func spawn(at: Vector3) -> void:
	hp = max_hp
	mover = CharacterBody3D.new()
	mover.collision_layer = Layers.MOVER
	mover.collision_mask = Layers.WORLD | Layers.PROP
	mover.axis_lock_linear_z = true
	mover.floor_snap_length = 0.25
	mover.floor_max_angle = deg_to_rad(50)
	mover.position = at
	mover.set_meta("fighter", self)
	if puppet:
		mover.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
		mover.process_mode = Node.PROCESS_MODE_DISABLED
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shape = CollisionShape3D.new()
	mover.add_child(_shape)
	add_child(mover)
	_build()


func center() -> Vector3:
	if (puppet or state in [RAGDOLL, DEAD, HELD]) and not limbs.is_empty():
		return limbs[0].global_position
	return mover.global_position + Vector3(0, middle(), 0)


## How far the middle of the body is above the feet.
func middle() -> float:
	return (0.25 if prone else 0.95) * size


## Where a rope is tied on, as drawn this frame.
func waist() -> Vector3:
	return limbs[0].get_global_transform_interpolated().origin if not puppet else limbs[0].global_position


func alive() -> bool:
	return state != DEAD


func is_down() -> bool:
	return state == RAGDOLL or state == DEAD


func velocity() -> Vector2:
	var v := limbs[0].linear_velocity if is_down() else mover.velocity
	return Vector2(v.x, v.y)


func holding() -> bool:
	return state == HOLD


# ---- body ------------------------------------------------------------------

func _build() -> void:
	for j in _joints:
		j.free()
	for b in limbs:
		b.free()
	_joints.clear()
	limbs.clear()
	_parts.clear()
	_own = [mover.get_rid()]
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24 * size
	cap.height = 1.72 * size
	_shape.shape = cap
	_shape.position = Vector3(0, 0.86 * size, 0)
	_low_shape = false
	var hip := mover.position + Vector3(0, Pose.STAND * size, 0)
	var masses := [3.0, 1.4, 0.7, 0.6, 0.7, 0.6, 1.1, 0.9, 1.1, 0.9]
	for i in 10:
		var b := RigidBody3D.new()
		var length: float = LENGTHS[i] * size
		var radius := 0.048 * size
		b.collision_layer = Layers.LIMB
		b.collision_mask = 0
		b.mass = masses[i] * size * size
		b.axis_lock_linear_z = true
		b.axis_lock_angular_x = true
		b.axis_lock_angular_y = true
		b.can_sleep = false
		b.continuous_cd = i < 2
		b.linear_damp = 0.05
		b.angular_damp = 0.6
		var pm := PhysicsMaterial.new()
		pm.friction = 0.55
		pm.bounce = 0.25
		b.physics_material_override = pm
		b.set_meta("fighter", self)
		b.set_meta("limb", i)
		var cs := CollisionShape3D.new()
		if i == Pose.HEAD:
			var s := SphereShape3D.new()
			s.radius = HEAD_R * size
			cs.shape = s
			cs.position.y = 0.06 * size
		else:
			var c := CapsuleShape3D.new()
			c.radius = radius
			c.height = length + radius * 2.0
			cs.shape = c
		b.add_child(cs)
		var root := _root_of(i, hip)
		var up := 1.0 if i < 2 else -1.0
		b.position = root + Vector3(0, up * length * 0.5, 0)
		if puppet:
			b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
			b.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(b)
		limbs.append(b)
		_own.append(b.get_rid())
		_skin(b, i, length, radius)
		if i > 0 and not puppet:
			var j := PinJoint3D.new()
			j.position = root
			add_child(j)
			j.node_a = j.get_path_to(limbs[PARENTS[i]])
			j.node_b = j.get_path_to(b)
			_joints.append(j)
	_muscle.resize(10)
	_muscle.fill(1.0)
	_snap_to_pose()


func _depth(i: int) -> float:
	# Front limbs sit nearer the camera than the body, back limbs further away.
	return (0.0 if i < 2 else (0.13 if i in [2, 3, 6, 7] else -0.13)) * size


func _root_of(i: int, hip: Vector3) -> Vector3:
	var z := Vector3(0, 0, _depth(i))
	match i:
		0: return hip
		1: return hip + Vector3(0, Pose.SPINE * size, 0)
		2, 4: return hip + Vector3(0, Pose.SPINE * 0.94 * size, 0) + z
		3, 5: return hip + Vector3(0, (Pose.SPINE * 0.94 - Pose.ARM) * size, 0) + z
		6, 8: return hip + z
	return hip + Vector3(0, -Pose.THIGH * size, 0) + z


## Plain sticks and a ball for a head, all one flat colour.
func _skin(b: RigidBody3D, i: int, length: float, radius: float) -> void:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = length + radius * 2.0
	c.radial_segments = 12
	c.rings = 4
	c.material = Fx.flat(color)
	m.mesh = c
	b.add_child(m)
	_parts.append(m)
	if i == Pose.HEAD:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = HEAD_R * size
		s.height = HEAD_R * 2.0 * size
		s.material = Fx.flat(color)
		ball.mesh = s
		ball.position.y = 0.06 * size
		b.add_child(ball)
		_parts.append(ball)
		_dress(b)


## Something small on the head, to tell the bad guys apart.
func _dress(head: RigidBody3D) -> void:
	if accessory == "":
		return
	if accessory == "chicken":
		_chicken_suit(head)
		return
	var band := CylinderMesh.new()
	band.top_radius = 0.185 * size
	band.bottom_radius = 0.205 * size
	band.height = 0.07 * size
	var tint := Color(0.85, 0.12, 0.16)
	var mi := MeshInstance3D.new()
	match accessory:
		"crown":
			tint = Color(1, 0.8, 0.15)
			for i in 6:
				var spike := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.05 * size
				cone.height = 0.14 * size
				cone.material = Toon.make(tint, 0.015 * size)
				spike.mesh = cone
				spike.position = Vector3(cos(i * TAU / 6) * 0.15, 0.3, sin(i * TAU / 6) * 0.15) * size
				head.add_child(spike)
		"ninja":
			tint = Color(0.12, 0.12, 0.18)
			band.height = 0.1 * size
		"fox":
			tint = Color(0.98, 0.96, 0.92)
			for x: float in [-1.0, 1.0]:
				var ear := Weapons.tube(head, 0.09 * size, 0.24 * size, color.darkened(0.15), Vector3(x * 0.12, 0.3, 0) * size, 0.0)
				ear.rotation_degrees = Vector3(0, 0, -x * 18.0)
			Weapons.ball(limbs[0], 0.13 * size, color, Vector3(-0.02, -0.34, -0.22) * size, Vector3(1, 1.9, 1))
			Weapons.ball(limbs[0], 0.09 * size, tint, Vector3(-0.02, -0.6, -0.24) * size)
		"cap":
			tint = Color(0.12, 0.16, 0.32)
			band.top_radius = 0.24 * size
			band.height = 0.12 * size
			Weapons.ball(head, 0.05 * size, Color(1, 0.85, 0.3), Vector3(0, 0.25, 0.22) * size)
		"helmet":
			tint = Color(0.35, 0.42, 0.28)
			band.top_radius = 0.1 * size
			band.height = 0.16 * size
	band.material = Toon.make(tint, 0.015 * size)
	mi.mesh = band
	mi.position.y = (0.2 if accessory != "helmet" else 0.23) * size
	head.add_child(mi)


func _chicken_suit(head: RigidBody3D) -> void:
	var torso := limbs[0]
	Weapons.ball(torso, 0.36 * size, color, Vector3(0, -0.05, 0) * size, Vector3(1.05, 1.0, 0.8))
	Weapons.ball(torso, 0.2 * size, Color(1, 0.93, 0.6), Vector3(0, -0.08, 0.17) * size, Vector3(1, 1.2, 0.8))
	for x: float in [-1.0, 1.0]:
		Weapons.ball(torso, 0.16 * size, color.darkened(0.12), Vector3(x * 0.34, 0.02, 0) * size, Vector3(0.6, 1.3, 0.8)).rotation_degrees.z = x * 25.0
	for i in 3:
		Weapons.ball(head, 0.07 * size, Color(0.92, 0.15, 0.15), Vector3(-0.1 + i * 0.1, 0.26 + (0.03 if i == 1 else 0.0), 0) * size, Vector3(0.8, 1.4, 0.8))
	var beak := Weapons.tube(head, 0.07 * size, 0.18 * size, Color(1, 0.5, 0.1), Vector3.ZERO, 0.0)
	beak.position = Vector3(0, -0.07, HEAD_R * 1.25) * size
	beak.rotation_degrees = Vector3(90, 0, 0)


## Rebuilds the body at a new size, keeping position, health and momentum.
func resize(new_size: float) -> void:
	if is_equal_approx(new_size, size):
		return
	size = new_size
	_build()
	if not puppet and (state == RAGDOLL or state == DEAD):
		_go_limp()


func _snap_to_pose() -> void:
	var t := _solve()
	for i in 10:
		limbs[i].position = t[i].origin
		limbs[i].rotation = Vector3(0, 0, t[i].basis.get_euler().z)
		limbs[i].linear_velocity = Vector3.ZERO
		limbs[i].angular_velocity = Vector3.ZERO
		limbs[i].reset_physics_interpolation()


## Forward kinematics: world transform for each limb in the current pose.
func _solve() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	out.resize(10)
	var spin := deg_to_rad(_pose[Pose.SPIN] + _spin) * -face
	# There is nowhere to sway to on the floor.
	var lean := _lean * (0.12 if prone else 1.0)
	var hip := mover.global_position + Vector3(_pose[Pose.OFF_X] * face, Pose.STAND + _pose[Pose.OFF_Y] + (maxf(_squash, -0.05) if prone else _squash), 0) * size
	if spin != 0.0:
		# Spin about the belly instead of the hip.
		var mid := Vector3(0, 0.25 * size, 0)
		hip += mid - mid.rotated(Vector3.BACK, spin)
	var tips: Array[Vector3] = []
	tips.resize(10)
	for i in 10:
		var a := deg_to_rad(_pose[i] + (lean if i < 2 else lean * 0.35 if i < 6 else 0.0))
		var theta := (-a if i < 2 else a) * face + spin
		_angles[i] = theta
		var basis_z := Basis(Vector3.BACK, theta)
		var up := basis_z.y
		var root := hip
		match i:
			1: root = tips[0]
			2, 4: root = hip + (tips[0] - hip) * 0.94
			3, 5, 7, 9: root = tips[i - 1]
		var length: float = LENGTHS[i] * size
		var dir := up if i < 2 else -up
		tips[i] = root + dir * length
		var mid_point := root + dir * length * 0.5
		mid_point.z = _depth(i)
		out[i] = Transform3D(basis_z, mid_point)
	return out


func _drive(dt: float) -> void:
	var targets := _solve()
	# Something wrenched the body apart (a crusher, a teleport): start clean.
	if limbs[0].global_position.distance_to(limbs[1].global_position) > 1.1 * size:
		_snap_to_pose()
		return
	# Only the torso is carried along. Everything else hangs off it on springs
	# that are slow and badly damped, so limbs lag, swing past and wobble.
	var strike := -1
	if state == ATTACK:
		strike = _move.part
	var tense := state in [HOLD, DODGE, HANG, CLAMBER, SWING]
	var armed := weapon != ""
	for i in 10:
		var m := _muscle[i]
		if m <= 0.0:
			continue
		var b := limbs[i]
		var hz: float = SPRING[i]
		var damp: float = DAMPING[i]
		var carry := 0.02
		if i == 0:
			carry = 0.42
		elif i >= 6:
			carry = 0.16 if on_floor else 0.05
		if i == strike or i == PARENTS[maxi(0, strike)] and strike > 0 or (armed and (i == 2 or i == 3)) or tense:
			hz = 15.0
			damp = 0.8
			carry = maxf(carry, 0.35)
		var now := b.global_transform
		var want := (targets[i].origin - now.origin) * (0.6 / dt)
		want.z = 0
		b.linear_velocity = b.linear_velocity.lerp(want.limit_length(60.0), carry * m)
		var w := TAU * hz
		var err := wrapf(_angles[i] - atan2(now.basis.x.y, now.basis.x.x), -PI, PI)
		var turn := b.angular_velocity
		var push := (err * w * w - turn.z * 2.0 * damp * w) * dt
		turn.z = clampf(turn.z + push * m, -45.0, 45.0)
		b.angular_velocity = turn


## Joint limits for limp bodies, as a soft push back into range.
func _limit_joints() -> void:
	for i in range(1, 10):
		var child := limbs[i]
		var parent := limbs[PARENTS[i]]
		var gap := child.global_position - parent.global_position
		if gap.length() > 0.95 * size:
			# A limb got caught on the scenery: pull it back to the body.
			child.global_position = parent.global_position + gap.normalized() * 0.4 * size
			child.linear_velocity = parent.linear_velocity
		var rel := rad_to_deg(wrapf(child.global_rotation.z - parent.global_rotation.z, -PI, PI)) * face
		var lo: float = LIMITS[i][0]
		var hi: float = LIMITS[i][1]
		if rel >= lo and rel <= hi:
			continue
		var over := rel - hi if rel > hi else rel - lo
		var want := clampf(-deg_to_rad(over) * 25.0, -20, 20) * face
		var have := child.angular_velocity.z - parent.angular_velocity.z
		if absf(over) > 1.0 and (want > 0) == (have > want):
			continue
		var fix := (want - have) * 0.5
		child.angular_velocity.z += fix * 0.7
		parent.angular_velocity.z -= fix * 0.3


func tip(i: int) -> Vector3:
	return limbs[i].global_transform * Vector3(0, -LENGTHS[i] * 0.5 * size, 0)


# ---- main loop -------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if puppet:
		return
	_time += dt
	_state_time += dt
	invincible = maxf(0.0, invincible - dt)
	_fire_wait -= dt
	_kick_back = maxf(0.0, _kick_back - dt * 4.6)
	_queue_time -= dt
	_combo_time -= dt
	_poise_time -= dt
	_dropping -= dt
	_let_go -= dt
	if _poise_time <= 0.0:
		_poise = 0
	if not blocking:
		guard = minf(100.0, guard + 28.0 * dt)
	if mega_time > 0.0:
		mega_time -= dt
		if mega_time <= 0.0 and alive():
			resize(base_size)
			Sound.play("mega", -4.0, 0.0, 1.5)

	ctl.clear()
	if brain and alive() and not (match_node is Fight and match_node.countdown > 0.0):
		brain.think(self, ctl, dt)
	if ctl.punch: _buffer("punch")
	if ctl.kick: _buffer("kick")
	if ctl.grab: _buffer("grab")
	_jump_buffer = 0.12 if ctl.jump else _jump_buffer - dt

	match state:
		FREE: _tick_free(dt)
		ATTACK: _tick_attack(dt)
		STUN: _tick_stun(dt)
		RAGDOLL, DEAD: _tick_ragdoll(dt)
		HOLD: _tick_hold(dt)
		HELD: _tick_held(dt)
		DODGE: _tick_dodge(dt)
		HANG: _tick_hang(dt)
		CLAMBER: _tick_clamber(dt)
		SWING: _tick_swing(dt)

	_fit()
	if state in [RAGDOLL, DEAD]:
		_limit_joints()
	else:
		_animate(dt)
		for i in 10:
			_muscle[i] = minf(1.0, _muscle[i] + dt * (1.5 if _muscle[i] < 0.3 else 2.6))
		_drive(dt)
		if state == HELD:
			_limit_joints()
	_place_weapon()
	_blink()


func _buffer(what: String) -> void:
	_queued = what
	_queue_time = 0.2


func _take(what: String) -> bool:
	if _queue_time > 0.0 and _queued == what:
		_queue_time = 0.0
		return true
	return false


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	if s != FREE:
		blocking = false
		if s != ATTACK or not _move_name in ["ankle", "sweep"]:
			prone = false
			_low_time = 0.0


func _update_aim() -> void:
	if ctl.aim.length_squared() > 0.04:
		_aim = ctl.aim.normalized()
		if absf(_aim.x) > 0.12 and state != ATTACK:
			face = signf(_aim.x)
	else:
		if absf(ctl.move.x) > 0.3 and state != ATTACK:
			face = signf(ctl.move.x)
		_aim = Vector2(face, 0)
		if weapon != "" and absf(ctl.move.y) > 0.5 and not (on_floor and ctl.move.y < 0.0):
			_aim = Vector2(face if absf(ctl.move.x) > 0.3 else face * 0.35, signf(ctl.move.y)).normalized()


func _run(dt: float, top: float, accel := 75.0) -> void:
	var want := ctl.move.x * top * speed * (1.0 + (size - 1.0) * 0.35)
	var rate := accel if on_floor else accel * 0.55
	# Knockback faster than running speed bleeds off instead of stopping dead.
	if absf(mover.velocity.x) > absf(want) + 1.0 and absf(mover.velocity.x) > top:
		rate = 22.0 if on_floor else 9.0
	if on_floor and match_node and match_node.is_icy(self):
		rate *= 0.16
	mover.velocity.x = move_toward(mover.velocity.x, want, rate * dt)


func _physics_move(dt: float, gravity := GRAVITY) -> void:
	var was := on_floor
	var fall := mover.velocity.y
	if match_node:
		gravity *= match_node.arena.gravity
	mover.velocity.y = maxf(mover.velocity.y - gravity * dt, -26.0)
	_one_way()
	mover.move_and_slide()
	mover.position.z = 0
	on_floor = mover.is_on_floor()
	for i in mover.get_slide_collision_count():
		var c := mover.get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb and absf(c.get_normal().x) > 0.6:
			rb.sleeping = false
			rb.linear_velocity.x = move_toward(rb.linear_velocity.x, -c.get_normal().x * 5.0, 1.2)
	if on_floor:
		_coyote = 0.1
		_air_jumps = 1
		if not was and fall < -6.0:
			Sound.play("land", -10.0 + minf(8.0, -fall * 0.3), 0.06, 1.0, mover.position.x)
			if fall < -17.0 and match_node:
				var s: Dictionary = match_node.arena.surface_under(self)
				if s.has("part"):
					match_node.arena.hurt_part(s.part, 9.0 * size, mover.global_position)
			Fx.burst(mover.global_position + Vector3(0, 0.1, 0.4), Color(1, 1, 1, 0.8), 5, 3.0, 0.1, Vector3.UP, 85.0, 0.3, 3.0, true)
	else:
		_coyote -= dt


## Lies down while down is held, and gets up again after, if there is room to.
func _lie(dt: float) -> void:
	var down := ctl.move.y < (-0.4 if prone else -0.6) and absf(ctl.move.x) < absf(ctl.move.y) * 1.5
	_low_time = _low_time + dt if down and (on_floor or prone and _coyote > 0.0) and not blocking and _dropping <= 0.0 else 0.0
	# A moment's wait, so that a sweep or a drop through the floor does not start with a belly flop.
	var flat := _low_time > 0.06 and size < 1.4 or _low_shape and on_floor and not _room_above()
	if flat and not prone:
		prone = true
		_sway = 0.0
		Sound.play("land", -13.0, 0.1, 1.2, mover.position.x)
	elif not flat:
		prone = false


func _room_above() -> bool:
	return not mover.test_move(mover.global_transform, Vector3(0, 1.1 * size, 0))


## Makes the body that bumps into things as tall as the pose.
func _fit() -> void:
	if prone == _low_shape or _shape.disabled or _low_shape and not _room_above():
		return
	_low_shape = prone
	(_shape.shape as CapsuleShape3D).height = (0.52 if prone else 1.72) * size
	_shape.position.y = (0.26 if prone else 0.86) * size


## Thin platforms can be jumped through from below and dropped through.
func _one_way() -> void:
	if not match_node:
		return
	var feet := mover.global_position.y
	for p: Dictionary in match_node.one_way_platforms():
		var body: PhysicsBody3D = p.body
		var top: float = body.global_position.y + p.half
		var ignore := feet < top - 0.12 or (_dropping > 0.0 and feet < top + 0.3)
		if ignore != _oneway_ignored.get(body, false):
			_oneway_ignored[body] = ignore
			if ignore:
				mover.add_collision_exception_with(body)
			else:
				mover.remove_collision_exception_with(body)


func _try_jump() -> void:
	if _jump_buffer <= 0.0:
		if not ctl.jump_held and mover.velocity.y > 5.0 and state == FREE and not on_floor:
			mover.velocity.y *= 0.86
		return
	if ctl.move.y < -0.6 and on_floor and match_node and match_node.on_one_way(self):
		_dropping = 0.25
		_jump_buffer = 0.0
		return
	var leap := JUMP * (1.0 + (size - 1.0) * 0.3)
	if _coyote > 0.0:
		mover.velocity.y = leap
	elif mover.is_on_wall():
		var n := mover.get_wall_normal()
		mover.velocity = Vector3(n.x * 8.5, leap * 0.95, 0)
		face = signf(n.x)
		_spin = -300.0
	elif _air_jumps > 0:
		_air_jumps -= 1
		mover.velocity.y = leap * 0.9
		_spin = -360.0
		Fx.burst(mover.global_position, Color(1, 1, 1, 0.8), 6, 3.0, 0.09, Vector3.DOWN, 50.0, 0.3, 0.0, true)
	else:
		return
	_jump_buffer = 0.0
	_coyote = 0.0
	on_floor = false
	Sound.play("jump", -9.0)


## Hauls a fighter up onto a ledge they are pushing against at chest height.
func _mantle() -> void:
	if not mover.is_on_wall_only() or absf(ctl.move.x) < 0.4 or mover.velocity.y > 6.0:
		return
	var dir := signf(ctl.move.x)
	if mover.get_wall_normal().x * dir > -0.5:
		return
	var from := mover.global_position + Vector3(dir * 0.5 * size, 1.5 * size, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.5 * size, 0), Layers.WORLD)
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.normal.y > 0.7:
		var climb: float = hit.position.y - mover.global_position.y
		mover.velocity.y = sqrt(2.0 * GRAVITY * (climb + 0.35))
		_air_jumps = 1


func _tick_free(dt: float) -> void:
	_update_aim()
	if ctl.move.y < -0.75 and on_floor and match_node and match_node.on_one_way(self) and ctl.jump_held:
		_dropping = 0.25
	# Guarding, with a parry window right after it is raised.
	var flick := absf(ctl.move.x) > 0.6
	if ctl.block and guard > 0.0:
		if not blocking:
			blocking = true
			_block_time = 0.0
		elif flick and not _flick and on_floor:
			_dodge(signf(ctl.move.x))
			return
		_block_time += dt
		guard = minf(100.0, guard + 6.0 * dt)
	else:
		blocking = false
	_flick = flick
	_lie(dt)
	if prone and absf(mover.velocity.x) > CRAWL + 0.5:
		# Down at a run: slide on the belly.
		mover.velocity.x = move_toward(mover.velocity.x, 0.0, (3.0 if match_node and match_node.is_icy(self) else 15.0) * dt)
	else:
		_run(dt, CRAWL if prone else 2.4 if blocking else (RUN * (0.72 if weapon in ["minigun", "loot"] else 1.0)))
	if mover.is_on_wall_only() and mover.velocity.y < -3.0 and absf(ctl.move.x) > 0.4:
		mover.velocity.y = -3.0
	_mantle()
	_try_jump()
	_physics_move(dt, GRAVITY * (1.35 if mover.velocity.y < 0 else 1.0))
	if not on_floor and _let_go <= 0.0 and not blocking and match_node and (_catch_rope() or _catch_ledge()):
		return
	if blocking:
		return
	if _take("grab"):
		_do_grab()
	elif _take("kick"):
		_do_kick()
	elif weapon != "" and not Weapons.DEFS[weapon].get("melee", false):
		var auto: bool = Weapons.DEFS[weapon].get("auto", false)
		if _take("punch") or (auto and ctl.punch_held):
			_fire()
	elif _take("punch") or (ctl.punch_held and _state_time > 0.08 and weapon == ""):
		_do_punch()


# ---- climbing and swinging -------------------------------------------------

## Grabs the edge of a platform while passing it, or the underside of a thin one.
func _catch_ledge() -> bool:
	if mover.velocity.y > 3.0 or size > 1.6 or ctl.move.y < -0.4:
		return false
	var me := mover.global_position
	for s: Dictionary in match_node.arena.surfaces:
		if s.type in ["bounce", "bridge"]:
			continue
		var rise: float = match_node.arena.top_of(s) - me.y
		if rise < 0.8 * size or rise > 2.05 * size:
			continue
		var x: float = me.x - match_node.arena.center_x(s)
		var half: float = s.w * 0.5
		var dir := -signf(x)
		if absf(x) > half - 0.15:
			if absf(x) > half + 0.6 * size or ctl.move.x * dir < 0.3 and ctl.move.y < 0.5:
				continue
			_grab_ledge(s, -dir * (half + 0.27 * size), dir)
			return true
		if s.thin and ctl.move.y > 0.5 and rise > 1.3 * size:
			_grab_ledge(s, x, face)
			return true
	return false


func _grab_ledge(s: Dictionary, x: float, dir: float) -> void:
	_ledge = {"s": s, "x": x, "dir": dir}
	_climb_from = mover.global_position
	mover.velocity = Vector3.ZERO
	face = dir
	_spin = 0.0
	_air_jumps = 1
	_set_state(HANG)
	Sound.play("rope", -7.0, 0.1, 1.2, mover.position.x)


func _ledge_spot() -> Vector3:
	var arena: Arena = match_node.arena
	return Vector3(arena.center_x(_ledge.s) + _ledge.x, arena.top_of(_ledge.s) - REACH_UP * size, 0)


func _tick_hang(dt: float) -> void:
	if not match_node.arena.surfaces.has(_ledge.s):
		# It broke off.
		_let_go = 0.3
		_set_state(FREE)
		return
	_update_aim()
	face = _ledge.dir if weapon == "" else face
	mover.global_position = _climb_from.lerp(_ledge_spot(), minf(1.0, _state_time / 0.08))
	mover.velocity = Vector3.ZERO
	on_floor = false
	if weapon != "" and not Weapons.DEFS[weapon].get("melee", false) and (_take("punch") or (Weapons.DEFS[weapon].get("auto", false) and ctl.punch_held)):
		_fire()
	if _state_time < 0.09:
		return
	if ctl.move.y < -0.5:
		_let_go = 0.35
		_dropping = 0.2
		_jump_buffer = 0.0
		_set_state(FREE)
	elif _jump_buffer > 0.0 and ctl.move.x * _ledge.dir < -0.3:
		# Kick off, away from it.
		_let_go = 0.3
		_jump_buffer = 0.0
		mover.velocity = Vector3(-_ledge.dir * 8.0, JUMP * 0.95, 0)
		_spin = -300.0
		_set_state(FREE)
		Sound.play("jump", -9.0, 0.06, 1.0, mover.position.x)
	elif _jump_buffer > 0.0 or ctl.move.y > 0.4 or ctl.move.x * _ledge.dir > 0.4 and _state_time > 0.16:
		_jump_buffer = 0.0
		_climb_from = mover.global_position
		_set_state(CLAMBER)
		Sound.play("heave", -11.0, 0.1, 1.0, mover.position.x)


## Up with the elbows, then a knee, then over.
func _tick_clamber(_dt: float) -> void:
	if not match_node.arena.surfaces.has(_ledge.s):
		_set_state(FREE)
		return
	var base := _ledge_spot()
	var k := clampf(_state_time / 0.3, 0.0, 1.0)
	var up := smoothstep(0.0, 0.72, k)
	var over := smoothstep(0.5, 1.0, k)
	var inward: float = _ledge.dir * 0.62 * size if absf(_ledge.x) > _ledge.s.w * 0.5 else 0.0
	mover.global_position = base + Vector3(inward * over, (REACH_UP * size + 0.05) * up, 0)
	mover.velocity = Vector3.ZERO
	if k >= 1.0:
		_oneway_ignored.erase(_ledge.s.body)
		mover.remove_collision_exception_with(_ledge.s.body)
		mover.velocity = Vector3(ctl.move.x * 5.0, 0, 0)
		on_floor = true
		_coyote = 0.1
		_let_go = 0.15
		_set_state(FREE)


func _catch_rope() -> bool:
	if size > 1.6 or ctl.move.y < -0.4 or not (ctl.jump_held or ctl.move.y > 0.4 or _queued == "grab" and _queue_time > 0.0):
		return false
	var hands := mover.global_position + Vector3(0, REACH_UP * size * 0.86, 0)
	var near: Dictionary = match_node.arena.rope_near(hands, 0.62 * size)
	if near.is_empty():
		return false
	_queue_time = 0.0
	on_rope = near.rope
	grip = near.d
	_climb_from = mover.global_position
	var r := on_rope
	var along := Vector2(cos(r.a), sin(r.a))
	var push := Vector2(mover.velocity.x, mover.velocity.y).dot(along) / grip
	r.v = push if absf(push) > absf(r.v) else lerpf(r.v, push, 0.5)
	r.riders.append(self)
	_spin = 0.0
	_air_jumps = 1
	_set_state(SWING)
	Sound.play("rope", -2.0, 0.08, 1.0, mover.position.x)
	return true


func _tick_swing(dt: float) -> void:
	_update_aim()
	var arena: Arena = match_node.arena
	var r := on_rope
	on_floor = false
	grip = clampf(grip - ctl.move.y * 3.4 * dt, 1.3, r.length - 0.1)
	if absf(ctl.move.y) > 0.4 and _time > _step_at:
		_step_at = _time + 0.3
		Sound.play("rope", -12.0, 0.15, 1.1, mover.position.x)
	elif absf(r.v) > 1.3 and _time > _step_at:
		_step_at = _time + 0.9
		Sound.play("creak", -13.0, 0.15, 1.0, mover.position.x)
	var hands := arena.rope_point(r, grip)
	var lean: float = clampf(r.a * 0.75 + r.v * 0.08, -1.1, 1.1)
	var want := hands - Vector3(sin(-lean), cos(lean), 0) * REACH_UP * size
	want = _climb_from.lerp(want, minf(1.0, _state_time / 0.1)) if _state_time < 0.1 else want
	_one_way()
	mover.velocity = ((want - mover.global_position) / dt).limit_length(34.0)
	mover.move_and_slide()
	mover.position.z = 0
	if mover.get_slide_collision_count() > 0 and mover.global_position.distance_to(want) > 0.35 * size:
		r.v *= 0.9
		if mover.global_position.distance_to(want) > 1.6 * size:
			_leave_rope(Vector2.ZERO)
			return
	if mover.is_on_floor() and _state_time > 0.3 and ctl.move.y <= 0.4:
		# Standing on something, so there is no need for the rope.
		_leave_rope(Vector2(mover.velocity.x, 0))
		return
	var pace: float = r.v * grip
	var fling := Vector2(cos(r.a), sin(r.a)) * pace
	if absf(pace) > 6.0:
		_boot_from_rope(signf(pace))
	if weapon != "" and not Weapons.DEFS[weapon].get("melee", false) and (_take("punch") or (Weapons.DEFS[weapon].get("auto", false) and ctl.punch_held)):
		_fire()
	if _jump_buffer > 0.0 and _state_time > 0.12:
		_jump_buffer = 0.0
		if ctl.move.y < -0.5:
			_leave_rope(Vector2.ZERO)
		else:
			_leave_rope(Vector2(fling.x * 1.15 + ctl.move.x * 2.5, maxf(0.0, fling.y) + 9.5))
			_spin = -360.0
			Sound.play("whoosh", -4.0, 0.08, 1.0, mover.position.x)


func _leave_rope(v: Vector2) -> void:
	_let_go = 0.45
	mover.velocity = Vector3(v.x, v.y, 0)
	_set_state(FREE)


## Anyone in the way of a fast swing gets both feet.
func _boot_from_rope(way: float) -> void:
	var feet := (tip(Pose.SHIN_F) + tip(Pose.SHIN_B)) * 0.5
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if f == self or f.team == team or not f.alive() or f.is_down() or f.invincible > 0.0:
			continue
		if f.center().distance_to(feet) < 1.0 * f.size and Time.get_ticks_msec() > int(f.get_meta("booted", 0)):
			f.set_meta("booted", Time.get_ticks_msec() + 700)
			f.take_hit({"from": self, "damage": 14.0 * power, "knock": Vector2(way * 13.0, 7.0), "launch": true, "pos": feet, "kind": "melee", "sfx": "kick"})


# ---- attacks ---------------------------------------------------------------

func _start(move_name: String) -> void:
	_move_name = move_name
	_move = Pose.MOVES[move_name]
	_hit_set.clear()
	_prev_tip = Vector3.INF
	_set_state(ATTACK)
	Sound.play(_move.sfx, -7.0)
	var foe := _nearest_foe(3.2 * size)
	if foe and ctl.aim.length_squared() < 0.04 and absf(ctl.move.x) < 0.3:
		face = signf(foe.center().x - center().x + 0.001)
	var lunge: float = _move.get("lunge", 0.0)
	# Step in to range, but do not run through someone already close.
	if foe and absf(foe.center().x - center().x) < 0.7 * size:
		lunge *= 0.15
	if absf(mover.velocity.x * face) < lunge or mover.velocity.x * face < 0:
		mover.velocity.x = face * lunge
	if _move.get("aimed", false):
		# The fist drags the body after it, up included.
		mover.velocity.y += maxf(0.0, _aim.y) * 4.5
		_sway += _aim.x * face * 14.0
	if _move.has("dive"):
		mover.velocity = Vector3(face * 3.0, -_move.dive, 0)
	if _move.has("hop") and on_floor:
		mover.velocity.y = _move.hop


func _do_punch() -> void:
	if weapon != "":
		_start("swing")
		return
	if prone:
		_start("ankle")
		return
	if not on_floor:
		_start("superman")
		return
	var foe := _nearest_foe(1.5 * size)
	if foe and (foe.is_down() or foe.prone) and foe.alive() and foe.center().y < center().y:
		_start("hammer")
		return
	if ctl.move.y > 0.6:
		_combo = 0
		_start("uppercut")
		return
	if _combo_time <= 0.0:
		_combo = 0
	_start(["jab", "cross"][_combo])
	_combo = (_combo + 1) % 2
	_combo_time = 0.6


func _do_kick() -> void:
	if not on_floor:
		_start("stomp" if ctl.move.y < -0.5 else "dropkick")
	elif ctl.move.y > 0.6:
		_start("headkick")
	elif ctl.move.y < -0.5:
		_start("sweep")
	elif absf(mover.velocity.x) > RUN * 0.75 and mover.velocity.x * face > 0:
		_start("teep")
	else:
		_start("roundhouse")


func _do_grab() -> void:
	if weapon != "":
		throw_weapon()
		return
	if match_node:
		var w: RigidBody3D = match_node.nearest_pickup(center(), 1.7 * size, team == 0)
		if w:
			equip(w.get_meta("weapon"), w.get_meta("ammo"))
			w.queue_free()
			return
		if match_node.arena.hit_switch(center(), 0.7 * size):
			return
	_start("grab")


func _nearest_foe(reach: float) -> Fighter:
	var best: Fighter = null
	var best_d := reach
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if f == self or not f.alive() or (f.team == team):
			continue
		var d := f.center().distance_to(center())
		if d < best_d:
			best = f
			best_d = d
	return best


func _tick_attack(dt: float) -> void:
	var t := _state_time / (0.9 if size < 1.3 else 1.25)
	if on_floor and not _move.has("air"):
		mover.velocity.x = move_toward(mover.velocity.x, 0, 24.0 * dt)
	elif not on_floor:
		_run(dt, RUN, 25.0)
	_physics_move(dt)
	var window: Array = _move.active
	if t >= window[0] and t <= window[1]:
		_sweep_hit()
	# A landed blow can be cancelled into the next one for fast combos.
	var cancel: bool = not _hit_set.is_empty() and t > window[1] - 0.02
	if _move.has("air") and on_floor and t > 0.12:
		t = _move.time
	if t >= _move.time or (cancel and _queue_time > 0.0) or (cancel and _jump_buffer > 0.0):
		if _move.get("weapon", false) and ammo <= 0:
			_drop_weapon(true)
		_set_state(FREE)


func _sweep_hit() -> void:
	var points: Array[Vector3] = []
	var radius: float = _move.radius * size
	var end := tip(_move.part)
	points.append(end)
	if _move.get("weapon", false) and _weapon_node:
		var length: float = Weapons.DEFS[weapon].length * size
		points.append(_weapon_node.global_transform * Vector3(length * 0.5, 0, 0))
		points.append(_weapon_node.global_transform * Vector3(length, 0, 0))
		end = points[2]
	if _prev_tip != Vector3.INF:
		points.append((_prev_tip + end) * 0.5)
	_prev_tip = end
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	q.shape = s
	q.exclude = _own
	q.collision_mask = Layers.LIMB | Layers.MOVER | Layers.PROP | Layers.WORLD
	if match_node and not _hit_set.has("switch") and match_node.arena.hit_switch(end, radius):
		_hit_set["switch"] = true
	for p in points:
		q.transform = Transform3D(Basis(), Vector3(p.x, p.y, 0))
		for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
			var o: CollisionObject3D = r.collider
			if o.has_meta("fighter"):
				_connect(o.get_meta("fighter"), p, o.get_meta("limb", 0))
			elif o.has_meta("part") and not _hit_set.has(o):
				var part: Dictionary = o.get_meta("part")
				# Fists go through walls. Floors only give way to a stomp.
				if part.wall or _move.has("dive"):
					_hit_set[o] = true
					Sound.play("hit_wood" if part.stuff in ["wood", "paper"] else "hit_stone", -4.0, 0.08, 1.0, p.x)
					Fx.impact(p, 0.25, Color.WHITE)
					match_node.arena.hurt_part(part, _move.damage * 1.6 * power * size, p, Vector3(face * 10.0, 2, 0))
			elif o is RigidBody3D and o.collision_layer & Layers.PROP and not _hit_set.has(o):
				_hit_set[o] = true
				_smack_prop(o)
		if state != ATTACK:
			return


func _smack_prop(b: RigidBody3D) -> void:
	b.sleeping = false
	b.linear_velocity += Vector3(face * 9.0, 4.0, 0) * power
	b.angular_velocity.z -= face * 6.0
	b.set_meta("thrower", self)
	b.set_meta("hot_until", Time.get_ticks_msec() + 1500)
	Fx.impact(b.global_position, 0.3, Color(0.8, 0.6, 0.4))
	Sound.play("hit_metal" if b.has_meta("barrel") else "crate", -4.0, 0.08, 1.0, b.global_position.x)
	if match_node:
		match_node.arena.hurt_box(b, _move.damage * power, self)


func _connect(f: Fighter, at: Vector3, limb: int) -> void:
	if _hit_set.has(f) or f.team == team or f == _hold:
		return
	if _move.get("weapon", false) and weapon == "":
		return  # taken away in mid-swing, as loot is at the van
	# Bodies can only be hit from in front, but forgive the very close.
	if (f.center().x - center().x) * face < -0.35 * size and not _move.has("dive"):
		return
	if _move.get("grab", false):
		if f.alive() and f.can_be_grabbed(self):
			_hit_set[f] = true
			_seize(f)
		return
	if f.state == DEAD and _hit_set.size() > 0:
		return
	_hit_set[f] = true
	var strength := power * (1.0 + (size - 1.0) * 0.9)
	var damage: float = _move.damage
	var knock: Vector2 = _move.knock
	var sfx: String = "punch" if damage < 11.0 else "kick"
	if _move.get("weapon", false):
		var d: Dictionary = Weapons.DEFS[weapon]
		damage = d.damage
		knock *= float(d.get("force", 1.0))
		sfx = d.sfx
		ammo -= 1
	var verdict := f.take_hit({
		"from": self, "damage": damage * strength, "knock": Vector2(knock.x * face, knock.y) * sqrt(strength),
		"stun": _move.stun, "launch": _move.get("launch", false), "heavy": _move.get("heavy", false),
		"low": _move.get("low", false), "pos": at, "limb": limb, "kind": "melee", "sfx": sfx})
	if verdict == "hit" and _move.has("bounce"):
		mover.velocity.y = _move.bounce
		_air_jumps = 1
		_set_state(FREE)
	elif verdict == "block":
		mover.velocity.x = -face * 3.0


# ---- being hit -------------------------------------------------------------

func can_be_grabbed(_by: Fighter) -> bool:
	return invincible <= 0.0 and size < 1.4 and not prone and state in [FREE, ATTACK, STUN, HANG, SWING]


func _facing(from: Vector3) -> bool:
	return (from.x - center().x) * face > -0.2


## Applies a hit. Returns "hit", "block", "parry" or "miss".
func take_hit(h: Dictionary) -> String:
	var from: Fighter = h.get("from")
	var damage: float = h.damage
	var knock: Vector2 = h.knock
	var pos: Vector3 = h.pos
	var kind: String = h.get("kind", "melee")
	if from and not is_instance_valid(from):
		from = null
	if invincible > 0.0 and state != DEAD:
		return "miss"
	if from and from != self:
		last_attacker = from
		_last_hit_time = _time
	if state == DEAD:
		_shove(knock, pos)
		return "hit"

	if blocking and kind != "hazard" and _facing(from.center() if from else pos) and not (h.get("low", false) and kind == "melee" and _block_time > 0.4):
		if _block_time < 0.16:
			_parry(from, pos, kind)
			return "parry"
		guard -= damage * (2.2 if kind == "melee" else 1.6)
		mover.velocity.x = knock.x * 0.45
		for i in [Pose.FORE_F, Pose.FORE_B, Pose.ARM_F, Pose.ARM_B]:
			_muscle[i] = 0.25
		if guard <= 0.0:
			guard = 0.0
			_stun = 1.1
			_set_state(STUN)
			Fx.impact(pos, 0.5, color)
			Sound.play("guardbreak")
			return "hit"
		Fx.burst(Vector3(pos.x, pos.y, 0.5), Color(0.8, 0.9, 1), 6, 6.0, 0.06)
		Fx.add_shake(0.08)
		Sound.play("block", -3.0)
		_lose_hp(damage * 0.12, from)
		return "block"

	if limbs.size() and h.get("limb", -1) == Pose.HEAD and kind != "blast":
		damage *= 1.35
	damage /= toughness
	var big := damage / max_hp > 0.09
	var fragile := 1.0 + (1.0 - hp / max_hp) * 0.6
	knock *= fragile / (sqrt(toughness) * (1.0 + (size - 1.0) * 0.8))
	if h.has("sfx"):
		Sound.play(h.sfx, 0.0 if big else -3.0)
	if not h.get("quiet", false):
		Fx.impact(pos, clampf(damage / 22.0, 0.08, 1.0), color)
	if big and state != DEAD and _time > _voice_at:
		_voice_at = _time + 0.7
		Sound.play("oof", -6.0, 0.12, clampf(1.15 / sqrt(size), 0.6, 1.2), pos.x)
	_poise += 1
	_poise_time = 0.9
	if kind in ["melee", "shot"] and (big or h.get("limb", -1) == Pose.HEAD):
		_bleed(pos, knock, damage, h.get("limb", -1) == Pose.HEAD, kind == "shot")
	_lose_hp(damage, from)
	if state == DEAD:
		_shove(knock * 1.25, pos)
		return "hit"

	var armoured := size >= 1.4 or toughness >= 1.5
	var topple: bool = h.get("launch", false) or _poise >= 4 or (h.get("heavy", false) and (_poise >= 2 or hp < max_hp * 0.4))
	if armoured and damage < max_hp * 0.07 and _poise < 8:
		topple = false
	if state == RAGDOLL:
		_shove(knock, pos)
		_down = minf(_down, 0.5)
	elif state == HELD:
		pass
	elif topple:
		ragdoll(knock, pos)
	elif kind == "shot" and h.get("stun", 0.0) <= 0.0:
		mover.velocity += Vector3(knock.x, 0.0 if prone else knock.y * 0.4, 0) * 0.5
		_flinch(h.get("limb", 0), knock)
	elif not armoured:
		mover.velocity = Vector3(knock.x, maxf(mover.velocity.y, knock.y), 0)
		_flinch(h.get("limb", 0), knock)
		_release()
		_stun = h.get("stun", 0.25)
		_set_state(STUN)
	else:
		_flinch(h.get("limb", 0), knock)
	return "hit"


func _parry(from: Fighter, pos: Vector3, kind: String) -> void:
	guard = minf(100.0, guard + 30.0)
	Sound.play("parry")
	Fx.flash(Vector3(pos.x, pos.y, 0.6), Color(0.6, 0.9, 1, 0.95), 0.9, 0.2)
	Fx.slow(0.08, 0.15)
	if from and kind == "melee" and from.alive() and from.size < 1.4:
		from._stun = 0.75
		from._set_state(STUN)
		from.mover.velocity = Vector3(-from.face * 5.0, 2.0, 0)
		from._flinch(Pose.HEAD, Vector2(-from.face * 6.0, 2.0))


## A good blow draws blood, and a head shot far more.
func _bleed(pos: Vector3, knock: Vector2, damage: float, head: bool, shot: bool) -> void:
	var count := 26.0 + damage * 3.0
	if head:
		count *= 2.4 if shot else 1.6
	if damage >= hp:
		count *= 1.5
	if not shot:
		count *= 1.4
	var at := limbs[Pose.HEAD].global_position if head else pos
	var dir := Vector3(knock.x, knock.y * (0.4 if shot else 0.7), 0)
	Fx.blood(at, dir.normalized() if dir.length() > 0.1 else Vector3.UP, int(clampf(count, 30.0, 260.0)))


## Knocks the struck limb and its neighbours loose for a moment.
func _flinch(limb: int, knock: Vector2) -> void:
	for i in 10:
		if i == limb or i == PARENTS[limb] or PARENTS[i] == limb or i == 0:
			_muscle[i] = minf(_muscle[i], 0.04 if i == limb else 0.12)
	limbs[limb].linear_velocity += Vector3(knock.x, knock.y, 0).limit_length(9.0) * 1.3
	limbs[limb].angular_velocity.z -= signf(knock.x) * 9.0


func _shove(knock: Vector2, pos: Vector3) -> void:
	var v := Vector3(knock.x, knock.y, 0)
	for b in limbs:
		var near := clampf(1.4 - b.global_position.distance_to(pos) / size, 0.55, 1.3)
		b.linear_velocity = b.linear_velocity * 0.35 + v * near
	limbs[0].angular_velocity.z = clampf(-knock.x * 1.1, -14, 14)


func _lose_hp(amount: float, from: Fighter) -> void:
	hp -= amount
	hurt.emit(self, amount)
	if hp <= 0.0 and state != DEAD:
		hp = 0.0
		die(from)


func die(from: Fighter = null) -> void:
	if state == DEAD:
		return
	hp = 0.0
	if from == null and _time - _last_hit_time < 5.0 and is_instance_valid(last_attacker):
		from = last_attacker
	_release()
	if weapon != "":
		_drop_weapon(false)
	_set_state(DEAD)
	_go_limp()
	Sound.play("bigko", 0.0, 0.06, 1.0, center().x)
	if from == null or randf() < 0.45:
		Sound.play("yell", -6.0, 0.1, clampf(1.1 / sqrt(size), 0.6, 1.2), center().x)
	Fx.add_shake(0.25)
	if from and from != self:
		from.kills += 1
	died.emit(self, from)


func revive(fraction: float) -> void:
	hp = max_hp * fraction
	_set_state(RAGDOLL)
	_down = 0.0
	invincible = 1.5
	Sound.play("revive")


## Puts a fighter who fell out of a co-op arena back in, from above.
func respawn(at: Vector3) -> void:
	_release()
	mover.global_position = at
	mover.velocity = Vector3.ZERO
	_shape.disabled = false
	for b in limbs:
		b.collision_mask = 0
	_muscle.fill(1.0)
	# Or they would fall through every platform they had been under. A copy of the
	# keys, because going through the dictionary itself never ends once a body in
	# it has been freed, as those of the last arena have.
	for body: Variant in _oneway_ignored.keys():
		if is_instance_valid(body):
			mover.remove_collision_exception_with(body)
	_oneway_ignored.clear()
	_let_go = 0.0
	invincible = 1.2
	_set_state(FREE)
	_snap_to_pose()


func ragdoll(knock: Vector2, pos: Vector3, time := 0.75) -> void:
	_release()
	if weapon != "" and knock.length() > 9.0:
		_drop_weapon(false)
	_set_state(RAGDOLL)
	_down = time
	_go_limp()
	_shove(knock, pos)


func _go_limp() -> void:
	_shape.disabled = true
	mover.velocity = Vector3.ZERO
	_muscle.fill(0.0)
	_spin = 0.0
	on_floor = false
	for b in limbs:
		b.collision_mask = Layers.WORLD | Layers.PROP


func _tick_ragdoll(dt: float) -> void:
	var torso := limbs[0]
	mover.global_position = torso.global_position - Vector3(0, 0.5 * size, 0)
	if state == DEAD:
		return
	# Flail a little: players can wriggle while they are down.
	if absf(ctl.move.x) > 0.3:
		torso.linear_velocity.x = move_toward(torso.linear_velocity.x, ctl.move.x * 3.5, 14.0 * dt)
	for i in [3, 5, 7, 9]:
		limbs[i].angular_velocity.z += sin(_time * 17.0 + i * 2.0) * 30.0 * dt
	var slow := torso.linear_velocity.length() < 3.5
	if (_state_time > _down and slow) or _state_time > 2.4 or (_state_time > 0.45 and slow and _jump_buffer > 0.0):
		_get_up()


func _get_up() -> void:
	var torso := limbs[0].global_position
	var q := PhysicsRayQueryParameters3D.create(torso + Vector3(0, 0.3, 0), torso - Vector3(0, 1.5 * size, 0), Layers.WORLD | Layers.PROP)
	q.exclude = _own
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var feet := torso - Vector3(0, 0.8 * size, 0)
	if hit:
		feet = hit.position + Vector3(0, 0.03, 0)
	mover.global_position = Vector3(torso.x, feet.y, 0)
	mover.velocity = Vector3(limbs[0].linear_velocity.x * 0.5, 0 if hit else limbs[0].linear_velocity.y, 0)
	_shape.disabled = false
	for b in limbs:
		b.collision_mask = 0
	_muscle.fill(0.06)
	_pose[Pose.OFF_Y] = -0.4
	invincible = maxf(invincible, 0.45)
	_poise = 0
	_set_state(FREE)


func _tick_stun(dt: float) -> void:
	_stun -= dt
	mover.velocity.x = move_toward(mover.velocity.x, 0, (16.0 if on_floor else 5.0) * dt)
	_physics_move(dt)
	if _stun <= 0.0:
		_set_state(FREE)


func _dodge(dir: float) -> void:
	_set_state(DODGE)
	face = dir
	guard = maxf(0.0, guard - 12.0)
	invincible = 0.28
	mover.velocity.x = dir * 13.0
	_spin = -360.0
	Sound.play("whoosh", -8.0, 0.1, 0.8)


func _tick_dodge(dt: float) -> void:
	mover.velocity.x = move_toward(mover.velocity.x, face * 6.0, 18.0 * dt)
	_physics_move(dt)
	if _state_time > 0.34:
		_set_state(FREE)


# ---- grappling -------------------------------------------------------------

func _seize(f: Fighter) -> void:
	_hold = f
	_hold_hits = 0
	f._release()
	f._holder = self
	f.blocking = false
	if f.weapon != "":
		f._drop_weapon(false)
	f._set_state(HELD)
	f._shape.disabled = true
	f._muscle.fill(0.3)
	_set_state(HOLD)
	Sound.play("block", -2.0, 0.1, 0.7)


func _release() -> void:
	if is_instance_valid(_hold) and _hold.state == HELD:
		_hold._holder = null
		_hold._down = 0.2
		_hold._set_state(RAGDOLL)
		_hold._go_limp()
	_hold = null
	if is_instance_valid(_holder):
		_holder._hold = null
		if _holder.state == HOLD:
			_holder._set_state(FREE)
	_holder = null


func _tick_hold(dt: float) -> void:
	if not is_instance_valid(_hold) or _hold.state != HELD:
		_hold = null
		_set_state(FREE)
		return
	_run(dt, 3.4)
	_physics_move(dt)
	if (_take("punch") or _take("jump")) and _hold_hits < 3:
		_hold_hits += 1
		_kick_back = 1.0
		Sound.play("punch")
		Fx.impact(_hold.center(), 0.25, _hold.color)
		_hold._flinch(0, Vector2(face * 4, 5))
		_hold._lose_hp(5.0 * power, self)
	elif _take("kick") or _take("grab") or _state_time > 1.3:
		var dir := ctl.move
		if dir.length() < 0.3:
			dir = Vector2(face, 0.25)
		_throw_plan = dir.normalized()
		var f := _hold
		_hold = null
		f._holder = null
		var suplex := _throw_plan.x * face < -0.3 or _throw_plan.y > 0.8
		_start("suplex" if suplex else "throw")
		var v := Vector2(_throw_plan.x * 15.0, 6.0 + _throw_plan.y * 7.0)
		if suplex:
			v = Vector2(-face * 11.0, 8.0) if _throw_plan.y < 0.8 else Vector2(face * 2.0, 16.0)
		f.state = FREE
		f.take_hit({"from": self, "damage": 13.0 * power, "knock": v * sqrt(power), "launch": true,
			"pos": f.center(), "kind": "throw", "sfx": "throw"})
		if f.alive():
			f.set_meta("thrown_until", Time.get_ticks_msec() + 700)


func _tick_held(dt: float) -> void:
	if not is_instance_valid(_holder) or _holder.state != HOLD:
		_holder = null
		_down = 0.2
		_set_state(RAGDOLL)
		_go_limp()
		return
	var h := _holder
	var at := h.mover.global_position + Vector3(h.face * 0.62 * h.size, 0.08 * h.size, 0)
	mover.global_position = mover.global_position.lerp(at, 0.3)
	mover.velocity = h.mover.velocity
	face = -h.face
	for i in 10:
		_muscle[i] = minf(_muscle[i], 0.3)
	# Mash to break free.
	if ctl.punch or ctl.kick or ctl.jump or ctl.grab:
		_state_time += 0.13
	if _state_time > 1.5 and dt > 0.0:
		h.mover.velocity.x = -h.face * 5.0
		h._hold = null
		h._stun = 0.35
		h._set_state(STUN)
		_holder = null
		_shape.disabled = false
		invincible = 0.3
		_set_state(FREE)


# ---- weapons ---------------------------------------------------------------

func equip(id: String, rounds := -1) -> void:
	if _weapon_node:
		_weapon_node.queue_free()
	weapon = id
	ammo = Weapons.DEFS[id].ammo if rounds < 0 else rounds
	_weapon_node = Weapons.model(id)
	_weapon_node.scale = Vector3.ONE * size
	add_child(_weapon_node)
	_place_weapon()
	_weapon_node.reset_physics_interpolation()
	_fire_wait = 0.15
	_fired_at = -10000
	Sound.play("pickup", -4.0, 0.06, 1.0, mover.position.x)
	if Weapons.DEFS[id].has("rack"):
		Sound.play(Weapons.DEFS[id].rack, -2.0, 0.05, 1.0, mover.position.x)


func _drop_weapon(spent: bool, fling := Vector2.INF) -> void:
	if weapon == "":
		return
	if match_node and (not spent):
		var v := fling if fling != Vector2.INF else Vector2(randf_range(-4, 4), 7)
		match_node.drop_pickup(weapon, _weapon_node.global_position, v, ammo, self if fling != Vector2.INF else null)
	elif spent:
		Fx.burst(_weapon_node.global_position, Color(0.6, 0.6, 0.7), 8, 5.0, 0.1)
	lose_weapon()


## Takes the weapon away without dropping it.
func lose_weapon() -> void:
	if weapon != "":
		weapon = ""
		ammo = 0
		_weapon_node.queue_free()
		_weapon_node = null


func throw_weapon() -> void:
	_drop_weapon(false, _aim * 24.0 + Vector2(0, 2.0))
	_start("throw")


## The gun jumps in the hand: called for every shot, on every computer.
func kick_back() -> void:
	_kick_back = 1.0
	_fired_at = Time.get_ticks_msec()


func _place_weapon() -> void:
	if not _weapon_node:
		return
	var d: Dictionary = Weapons.DEFS[weapon]
	var hand := tip(Pose.FORE_F)
	var kick: float = d.get("kick", 0.0) * _kick_back
	var angle := atan2(_aim.y, _aim.x) + kick * 0.36 * face
	if d.get("melee", false) or is_down():
		var fore := limbs[Pose.FORE_F].global_rotation.z
		angle = fore - PI * 0.5 + deg_to_rad(50) * face
	else:
		hand -= Vector3(_aim.x, _aim.y, 0) * kick * 0.2 * size
	var b := Basis(Vector3.BACK, angle)
	if face < 0.0:
		b = b * Basis(Vector3.RIGHT, PI)
	hand.z = 0.16 * size
	_weapon_node.global_transform = Transform3D(b.scaled_local(Vector3.ONE * size), hand)
	_work_action()


## Slides slam back, pumps get pumped and barrels spin.
func _work_action() -> void:
	var since := (Time.get_ticks_msec() - _fired_at) / 1000.0
	var slide := _weapon_node.get_node_or_null("Slide") as Node3D
	if slide:
		slide.position.x = -0.11 * clampf(1.0 - since / 0.09, 0.0, 1.0)
	var pump := _weapon_node.get_node_or_null("Pump") as Node3D
	if pump:
		pump.position.x = -0.17 * sin(PI * clampf((since - 0.2) / 0.26, 0.0, 1.0))
	var barrels := _weapon_node.get_node_or_null("Barrels") as Node3D
	if barrels:
		barrels.rotation.x += 0.75 * clampf(1.0 - (since - 0.1) / 0.8, 0.0, 1.0)
	var drum := _weapon_node.get_node_or_null("Drum") as Node3D
	if drum:
		drum.rotation.x = ammo * PI / 3.0


func _fire() -> void:
	if _fire_wait > 0.0:
		return
	var d: Dictionary = Weapons.DEFS[weapon]
	if ammo <= 0:
		Sound.play("empty", 0.0, 0.06, 1.0, mover.position.x)
		throw_weapon()
		return
	ammo -= 1
	_fire_wait = d.rate
	_muscle[Pose.FORE_F] = clampf(0.55 - 0.18 * float(d.kick), 0.2, 0.5)
	_muscle[Pose.HEAD] = minf(_muscle[Pose.HEAD], 0.6)
	_sway -= 85.0 * float(d.kick)
	Sound.play(d.sfx, -1.5 if d.get("auto", false) else 0.0, 0.05, 1.0, mover.position.x)
	var muzzle: Vector3 = (_weapon_node.get_node("Muzzle") as Node3D).global_position
	muzzle.z = 0
	# Do not let the barrel poke through walls.
	var from := center() + Vector3(0, 0.25 * size, 0)
	var q := PhysicsRayQueryParameters3D.create(from, muzzle, Layers.WORLD)
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	if wall:
		muzzle = wall.position + wall.normal * 0.1
	var a0 := atan2(_aim.y, _aim.x)
	kick_back()
	Fx.muzzle(muzzle, a0, d.flash * size, d.get("tint", Color(1, 0.72, 0.25)), net_id)
	if d.get("back_blast", false):
		Fx.muzzle(from - Vector3(_aim.x, _aim.y, 0) * 0.8 * size, a0 + PI, d.flash * 0.8 * size, Color(1, 0.72, 0.25))
	Fx.add_shake(0.05 + d.recoil * 0.034)
	mover.velocity -= Vector3(_aim.x, _aim.y * (0.9 if not on_floor else 0.3), 0) * d.recoil * 1.2 / size
	if state == SWING:
		on_rope.v -= _aim.x * d.recoil * 0.35 / grip
	for i in int(d.get("pellets", 1)):
		var a := a0 + deg_to_rad(randf_range(-d.spread, d.spread))
		Shot.launch(self, d, muzzle, Vector2(cos(a), sin(a)))
	_spit_shell(d)
	if ammo <= 0:
		_fire_wait = 0.3


func _spit_shell(d: Dictionary) -> void:
	if weapon == "revolver" and ammo <= 0:
		# Six at once, out of the drum.
		for i in 6:
			Fx.shell(_weapon_node.global_position, -face, "brass")
	if d.shell == "" and not d.rack in ["pump", "bolt"]:
		return
	if d.rate < 0.3:
		Fx.shell((_weapon_node.get_node("Eject") as Node3D).global_position, -face, d.shell)
		return
	# Worked by hand, a moment after the shot.
	var held := weapon
	match_node.wait(0.22, func() -> void:
		if weapon != held or not alive():
			return
		if d.shot in ["bullet", "rail"]:
			Sound.play(d.rack, -5.0, 0.05, 1.0, mover.position.x)
		if d.shell != "":
			Fx.shell((_weapon_node.get_node("Eject") as Node3D).global_position, -face, d.shell))


func go_mega(seconds: float) -> void:
	mega_time = seconds
	resize(base_size * 1.75)
	hp = minf(max_hp, hp + 25.0)
	Sound.play("mega")
	Fx.flash(center(), Color(1, 0.4, 0.95, 0.9), 2.5, 0.3)
	Fx.slow(0.25, 0.2)
	Fx.add_shake(0.8)


# ---- shown from afar -------------------------------------------------------

## Poses a puppet between two of the host's pictures of it.
func show_moment(a: Dictionary, b: Dictionary, k: float) -> void:
	state = a.state
	face = 1.0 if a.bits & 1 else -1.0
	blocking = a.bits & 2
	on_floor = a.bits & 8
	blinking = a.bits & 4
	hp = a.hp * max_hp
	ammo = a.ammo
	_aim = Vector2.from_angle(a.aim)
	_kick_back = maxf(0.0, _kick_back - get_process_delta_time() * 4.6)
	if absf(a.size - size) > 0.03:
		resize(a.size)
	var held: String = Replica.KINDS[mini(a.weapon - 1, Replica.KINDS.size() - 1)] if a.weapon > 0 else ""
	if held != weapon:
		lose_weapon()
		if held != "":
			weapon = held
			_weapon_node = Weapons.model(held)
			add_child(_weapon_node)
	for i in 10:
		var at: Vector2 = a.pos[i].lerp(b.pos[i], k)
		limbs[i].transform = Transform3D(Basis(Vector3.BACK, lerp_angle(a.rot[i], b.rot[i], k)), Vector3(at.x, at.y, _depth(i)))
	mover.position = limbs[0].position - Vector3(0, (0.26 + Pose.STAND) * size, 0)
	_place_weapon()
	_paint()


# ---- animation -------------------------------------------------------------

func _feet(p: PackedFloat32Array, front: Vector2, back: Vector2) -> void:
	var hip := Pose.STAND + p[Pose.OFF_Y]
	var f := Pose.reach(front - Vector2(p[Pose.OFF_X], hip), Pose.THIGH, Pose.SHIN, 1.0)
	var b := Pose.reach(back - Vector2(p[Pose.OFF_X], hip), Pose.THIGH, Pose.SHIN, 1.0)
	p[Pose.THIGH_F] = f.x
	p[Pose.SHIN_F] = f.y
	p[Pose.THIGH_B] = b.x
	p[Pose.SHIN_B] = b.y


## Speeding up, stopping and landing throw the body off balance.
func _wobble(dt: float) -> void:
	var push := (mover.velocity - _last_v) * face / size
	_last_v = mover.velocity
	_sway += clampf(-push.x, -6.0, 6.0) * 26.0
	_sway += (-_lean * 95.0 - _sway * 3.6) * dt
	_lean = clampf(_lean + _sway * dt, -48.0, 48.0)
	if on_floor and push.y > 5.0:
		_squash_v -= minf(3.6, push.y * 0.19)
	_squash_v += (-_squash * 260.0 - _squash_v * 9.0) * dt
	_squash = clampf(_squash + _squash_v * dt, -0.42, 0.12)


func _animate(dt: float) -> void:
	_wobble(dt)
	var p := Pose.guard()
	var ground := 0.09
	var v := mover.velocity.x * face / size
	var pace := clampf(absf(v) / RUN, 0.0, 1.3)
	if on_floor or state == HOLD:
		var stride := lerpf(0.2, 0.52, minf(1.0, pace))
		_phase += v * PI / (2.0 * stride) * dt
		if absf(v) > 4.0 and on_floor and int(_phase / PI) != _foot:
			_foot = int(_phase / PI)
			Sound.play("step", -15.0, 0.12, 1.0, mover.position.x)
		if absf(v) > 0.6:
			var lift := lerpf(0.12, 0.42, minf(1.0, pace))
			p[Pose.OFF_Y] = -0.07 + 0.11 * absf(sin(_phase)) * pace
			p[Pose.TORSO] = 4.0 + v * 2.4 + sin(_phase) * 7.0 * pace
			p[Pose.HEAD] = -6.0 - sin(_phase * 2.0) * 9.0 * pace
			var step := func(ph: float) -> Vector2:
				return Vector2(cos(ph) * stride + 0.04, ground + maxf(0.0, -sin(ph)) * lift)
			_feet(p, step.call(_phase), step.call(_phase + PI))
			if pace > 0.5 and weapon == "" and not blocking:
				# Pump the arms opposite the legs.
				var s := cos(_phase)
				p[Pose.ARM_F] = -28.0 - s * 62.0
				p[Pose.FORE_F] = p[Pose.ARM_F] + 28.0
				p[Pose.ARM_B] = -28.0 + s * 62.0
				p[Pose.FORE_B] = p[Pose.ARM_B] + 28.0
		else:
			# Never quite steady on the feet.
			var bob := sin(_time * 3.1 + index * 1.7)
			p[Pose.OFF_Y] = -0.005 + bob * 0.015
			p[Pose.TORSO] += bob * 5.0 + sin(_time * 1.9 + index) * 3.0
			p[Pose.HEAD] -= bob * 7.0
			p[Pose.ARM_F] += sin(_time * 2.6 + index) * 9.0
			p[Pose.ARM_B] -= sin(_time * 2.2 + index) * 9.0
			_feet(p, Vector2(0.21, ground), Vector2(-0.23, ground))
	else:
		var rise := clampf(mover.velocity.y / 9.0, -1.0, 1.0)
		p[Pose.THIGH_F] = 45.0 + rise * 35.0
		p[Pose.SHIN_F] = -15.0 - rise * 30.0
		p[Pose.THIGH_B] = -12.0 - rise * 12.0
		p[Pose.SHIN_B] = -45.0
		p[Pose.TORSO] = 6.0 + rise * 8.0
		if weapon == "":
			# Arms trail on the way up and flap on the way down.
			var flap := sin(_time * 15.0 + index) * 28.0 * maxf(0.0, -rise)
			p[Pose.ARM_F] = 95.0 - rise * 70.0 + flap
			p[Pose.FORE_F] = p[Pose.ARM_F] + 18.0
			p[Pose.ARM_B] = -95.0 + rise * 70.0 - flap
			p[Pose.FORE_B] = p[Pose.ARM_B] - 12.0
	if weapon != "" and state in [FREE, STUN, HANG, SWING]:
		_aim_arms(p)
	if blocking:
		p[Pose.ARM_F] = 72.0
		p[Pose.FORE_F] = 172.0
		p[Pose.ARM_B] = 58.0
		p[Pose.FORE_B] = 165.0
		p[Pose.TORSO] = 14.0
		p[Pose.HEAD] = 18.0
	var rate := 0.22
	if prone:
		p = _crawl(dt)
		rate = 0.3
	match state:
		ATTACK:
			var aim_deg := clampf(rad_to_deg(atan2(_aim.y, absf(_aim.x))), -80, 88)
			Pose.apply_move(_move, _state_time / (0.9 if size < 1.3 else 1.25), p, aim_deg)
			rate = 0.6
		STUN:
			p[Pose.TORSO] = -16.0 + sin(_time * 14.0) * 6.0
			p[Pose.HEAD] = -28.0
			p[Pose.ARM_F] = 30.0
			p[Pose.FORE_F] = 55.0
			p[Pose.ARM_B] = -40.0
			p[Pose.FORE_B] = -10.0
		HOLD:
			p[Pose.ARM_F] = 88.0
			p[Pose.FORE_F] = 95.0
			p[Pose.ARM_B] = 74.0
			p[Pose.FORE_B] = 100.0
			if _kick_back > 0.3:
				# Knee to the body.
				p[Pose.THIGH_B] = 110.0
				p[Pose.SHIN_B] = 0.0
				p[Pose.TORSO] = -10.0
		HELD:
			var w := sin(_time * 24.0)
			p[Pose.ARM_F] = 60.0 + w * 50.0
			p[Pose.FORE_F] = 90.0 + w * 60.0
			p[Pose.ARM_B] = -40.0 - w * 50.0
			p[Pose.THIGH_F] = 30.0 - w * 40.0
			p[Pose.THIGH_B] = w * 40.0
			p[Pose.OFF_Y] = 0.12
		HANG, SWING:
			_dangle(p)
			rate = 0.35
		CLAMBER:
			var k := clampf(_state_time / 0.3, 0.0, 1.0)
			p[Pose.ARM_F] = lerpf(170.0, 25.0, k)
			p[Pose.FORE_F] = lerpf(178.0, 10.0, k * k)
			p[Pose.ARM_B] = lerpf(165.0, 5.0, k)
			p[Pose.FORE_B] = lerpf(178.0, 0.0, k * k)
			p[Pose.TORSO] = 10.0 + 45.0 * sin(k * PI)
			p[Pose.THIGH_F] = 125.0 * sin(k * PI * 0.8)
			p[Pose.SHIN_F] = -30.0
			p[Pose.THIGH_B] = -25.0
			p[Pose.SHIN_B] = -50.0
			rate = 0.5
		DODGE:
			p[Pose.OFF_Y] = -0.3
			p[Pose.THIGH_F] = 110.0
			p[Pose.SHIN_F] = -40.0
			p[Pose.THIGH_B] = 100.0
			p[Pose.SHIN_B] = -45.0
			p[Pose.TORSO] = 50.0
			p[Pose.HEAD] = 50.0
			p[Pose.ARM_F] = 70.0
			p[Pose.FORE_F] = 120.0
			p[Pose.ARM_B] = 60.0
			p[Pose.FORE_B] = 110.0
			rate = 0.4
	for i in Pose.COUNT:
		_pose[i] = lerpf(_pose[i], p[i], rate)
	# _spin counts down to zero, so a flip starts and ends upright.
	_spin = move_toward(_spin, 0.0, 1050.0 * dt)
	_pose[Pose.SPIN] = 0.0


## Flat on the ground, pulling along by the elbows.
func _crawl(dt: float) -> PackedFloat32Array:
	var armed := weapon != ""
	var p := Pose.lying(16.0 if armed else 7.0)
	var v := mover.velocity.x * face / size
	if absf(v) > 0.4 and absf(v) < CRAWL + 1.0:
		_phase += v * 3.4 * dt
		var s := sin(_phase)
		p[Pose.ARM_F] += s * 34.0
		p[Pose.FORE_F] += s * 16.0
		p[Pose.ARM_B] -= s * 34.0
		p[Pose.FORE_B] -= s * 16.0
		# One knee after the other.
		p[Pose.THIGH_F] += maxf(0.0, -s) * 42.0
		p[Pose.SHIN_F] -= maxf(0.0, -s) * 6.0
		p[Pose.THIGH_B] += maxf(0.0, s) * 42.0
		p[Pose.SHIN_B] -= maxf(0.0, s) * 6.0
		p[Pose.TORSO] += s * 3.0
	else:
		p[Pose.HEAD] += sin(_time * 2.4 + index) * 5.0
	if armed:
		_aim_arms(p)
		p[Pose.HEAD] += 58.0
	# Keep head and heels out of the walls.
	if _time > _wall_at:
		_wall_at = _time + 0.1
		_shift = _wall_gap(1.05 * size) - _wall_gap(-0.95 * size)
	p[Pose.OFF_X] = _shift / size
	return p


## How far a wall reaches into the space on that side.
func _wall_gap(reach: float) -> float:
	var from := mover.global_position + Vector3(0, 0.2 * size, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(reach * face, 0, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -(absf(reach) - from.distance_to(hit.position)) if hit else 0.0


## Hanging by the arms, legs swinging about.
func _dangle(p: PackedFloat32Array) -> void:
	var w := sin(_time * 5.0 + index)
	var armed := weapon != ""
	p[Pose.ARM_B] = 172.0
	p[Pose.FORE_B] = 180.0
	if not armed:
		p[Pose.ARM_F] = 166.0
		p[Pose.FORE_F] = 184.0
	p[Pose.TORSO] = 2.0
	p[Pose.HEAD] = -14.0
	p[Pose.THIGH_F] = 14.0 + w * 12.0
	p[Pose.SHIN_F] = -12.0 + w * 9.0
	p[Pose.THIGH_B] = -8.0 - w * 12.0
	p[Pose.SHIN_B] = -34.0 - w * 9.0
	if state == SWING and not on_rope.is_empty():
		# Legs kick out ahead of the swing.
		var v: float = clampf(on_rope.v * grip * face / 9.0, -1.0, 1.0)
		p[Pose.SPIN] = 0.0
		p[Pose.TORSO] = rad_to_deg(clampf(on_rope.a * 0.75 + on_rope.v * 0.08, -1.1, 1.1)) * -face
		p[Pose.THIGH_F] = 14.0 + v * 68.0 - p[Pose.TORSO] * 0.5
		p[Pose.SHIN_F] = -8.0 + v * 52.0 - p[Pose.TORSO] * 0.5
		p[Pose.THIGH_B] = -6.0 + v * 55.0 - p[Pose.TORSO] * 0.5
		p[Pose.SHIN_B] = -28.0 + v * 48.0 - p[Pose.TORSO] * 0.5


func _aim_arms(p: PackedFloat32Array) -> void:
	var a := Vector2(_aim.x * face, _aim.y)
	if Weapons.DEFS[weapon].get("melee", false):
		p[Pose.ARM_F] = 20.0
		p[Pose.FORE_F] = 105.0
		return
	var grip := a * (0.42 - _kick_back * 0.26) + Vector2(0, -0.08)
	var front := Pose.reach(grip, Pose.ARM, Pose.FORE, -1.0)
	p[Pose.ARM_F] = front.x
	p[Pose.FORE_F] = front.y
	var support := Pose.reach(grip + a * 0.12 + Vector2(0, -0.04), Pose.ARM, Pose.FORE, -1.0)
	p[Pose.ARM_B] = support.x
	p[Pose.FORE_B] = support.y
	p[Pose.HEAD] = -rad_to_deg(asin(clampf(a.y, -1, 1))) * 0.35


## Flickers while nothing can touch it.
func _blink() -> void:
	blinking = invincible > 0.0 and fmod(_time, 0.14) < 0.05 and state != DODGE
	_paint()


func _paint() -> void:
	var over: Material = Fx.flat(Color.WHITE) if blinking else null
	if not _parts.is_empty() and _parts[0].material_override != over:
		for m in _parts:
			m.material_override = over
