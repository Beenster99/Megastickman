class_name Arena
extends Node3D
## Builds an arena from the data in Levels and runs its moving parts, breakable
## parts, switches, ropes and hazards. Scenery makes it all look like something.

const THEMES := {
	"sunset": {"top": Color(0.32, 0.16, 0.42), "bottom": Color(1.0, 0.56, 0.36), "ground": Color(0.36, 0.25, 0.42), "trim": Color(1, 0.72, 0.42), "far": Color(0.72, 0.36, 0.44), "near": Color(0.48, 0.25, 0.42), "shape": "city", "sun": Color(1, 0.86, 0.55)},
	"canyon": {"top": Color(0.32, 0.36, 0.6), "bottom": Color(0.94, 0.78, 0.66), "ground": Color(0.5, 0.27, 0.2), "trim": Color(0.8, 0.5, 0.32), "far": Color(0.8, 0.45, 0.36), "near": Color(0.55, 0.28, 0.26), "shape": "peaks", "sun": Color(1, 0.86, 0.55)},
	"lava": {"top": Color(0.12, 0.05, 0.12), "bottom": Color(0.4, 0.1, 0.17), "ground": Color(0.24, 0.16, 0.2), "trim": Color(0.62, 0.36, 0.32), "far": Color(0.45, 0.13, 0.13), "near": Color(0.26, 0.09, 0.13), "shape": "peaks", "sun": Color(1, 0.45, 0.2)},
	"ice": {"top": Color(0.5, 0.42, 0.68), "bottom": Color(1, 0.86, 0.82), "ground": Color(0.4, 0.66, 0.86), "trim": Color(0.94, 0.99, 1), "far": Color(0.68, 0.84, 0.95), "near": Color(0.52, 0.72, 0.9), "shape": "peaks", "sun": Color(1, 1, 0.95)},
	"forest": {"top": Color(0.2, 0.5, 0.52), "bottom": Color(0.88, 0.93, 0.64), "ground": Color(0.4, 0.27, 0.18), "trim": Color(0.52, 0.76, 0.3), "far": Color(0.5, 0.74, 0.56), "near": Color(0.28, 0.54, 0.42), "shape": "trees", "sun": Color(1, 0.98, 0.75)},
	"candy": {"top": Color(0.6, 0.38, 0.8), "bottom": Color(1, 0.75, 0.88), "ground": Color(0.93, 0.36, 0.55), "trim": Color(1, 0.88, 0.4), "far": Color(0.82, 0.62, 0.95), "near": Color(0.68, 0.48, 0.88), "shape": "towers", "sun": Color(1, 1, 0.9)},
	"night": {"top": Color(0.05, 0.06, 0.18), "bottom": Color(0.28, 0.24, 0.5), "ground": Color(0.42, 0.2, 0.2), "trim": Color(0.92, 0.72, 0.42), "far": Color(0.2, 0.18, 0.4), "near": Color(0.12, 0.11, 0.27), "shape": "towers", "sun": Color(0.95, 0.95, 1)},
	"day": {"top": Color(0.68, 0.8, 0.9), "bottom": Color(0.98, 0.94, 0.87), "ground": Color(0.46, 0.48, 0.56), "trim": Color(1, 0.78, 0.2), "far": Color(0.62, 0.8, 0.94), "near": Color(0.46, 0.64, 0.84), "shape": "city", "sun": Color(1, 1, 0.85)},
	"factory": {"top": Color(0.12, 0.2, 0.24), "bottom": Color(0.45, 0.62, 0.52), "ground": Color(0.26, 0.31, 0.36), "trim": Color(1, 0.62, 0.15), "far": Color(0.3, 0.45, 0.43), "near": Color(0.19, 0.3, 0.32), "shape": "city", "sun": Color(0.85, 1, 0.7)},
	"space": {"top": Color(0.02, 0.02, 0.07), "bottom": Color(0.2, 0.1, 0.36), "ground": Color(0.5, 0.5, 0.6), "trim": Color(0.86, 0.86, 0.95), "far": Color(0.26, 0.2, 0.42), "near": Color(0.36, 0.33, 0.5), "shape": "peaks", "sun": Color(0.45, 0.7, 1)},
}

const SKY_SHADER := "shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 top : source_color;
uniform vec3 bottom : source_color;
uniform vec3 sun : source_color;
void fragment() {
	vec2 uv = UV;
	vec3 c = mix(top, bottom, smoothstep(0.12, 0.72, uv.y));
	float r = length((uv - vec2(0.5, 0.45)) * vec2(2.0, 1.0));
	c += sun * 0.10 * exp(-r * 4.0);
	ALBEDO = c;
}"

const LAVA_SHADER := "shader_type spatial;
render_mode unshaded;
varying vec3 at;
varying float lid;
void vertex() { at = VERTEX; lid = NORMAL.y; VERTEX.y += sin(TIME * 1.7 + VERTEX.x * 0.9) * 0.12 + sin(TIME * 2.3 + VERTEX.x * 2.1) * 0.06; }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	// Plates of dark crust that drift, with the melt bright between them.
	vec2 p = vec2(at.x * 0.55 + TIME * 0.22, (at.y + at.z) * 1.05);
	p += 0.7 * vec2(noise(p * 0.8 + TIME * 0.11), noise(p * 0.8 + 9.0 - TIME * 0.09));
	vec2 i = floor(p); vec2 f = fract(p);
	float a = 9.0; float b = 9.0; vec2 id = i;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + vec2(hash(i + g), hash(i + g + 31.7)) - f);
		if (d < a) { b = a; a = d; id = i + g; } else if (d < b) { b = d; }
	}
	float seam = b - a;
	float down = lid > 0.5 ? (at.z + 5.0) * 0.55 : 5.5 + 4.0 - at.y;
	float crust = smoothstep(0.1, 0.34, seam) * smoothstep(0.25, 1.4, down) * (0.55 + 0.45 * hash(id));
	vec3 melt = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.76, 0.26), smoothstep(0.22, 0.0, seam) * 0.8);
	melt = mix(vec3(1.0, 0.85, 0.42), melt, smoothstep(0.0, 0.5, down));
	vec3 c = mix(melt, vec3(0.36, 0.06, 0.05), crust * 0.86);
	ALBEDO = c * (1.0 - 0.35 * smoothstep(2.0, 9.0, down));
}"

const ARENAS := Levels.ARENAS
## The handmade arena of each theme, whose background sounds the others borrow.
const HOMES := {"sunset": "rooftop", "lava": "lava", "ice": "ice", "forest": "sawmill", "candy": "castle", "canyon": "bridge",
	"night": "dojo", "day": "cranes", "factory": "factory", "space": "moon"}

var id := "rooftop"
var def: Dictionary
var theme: Dictionary
var gravity := 1.0
## Standable tops right now: {body, half, w, type, thin, opt}.
var surfaces: Array[Dictionary] = []
var thin: Array[Dictionary] = []
var time := 0.0
## Top of the lava, which rises in some arenas.
var lava_y := -INF
var _lava_mesh: Node3D
## True when another computer moves everything and this copy only shows it.
var remote := false
## Crates, barrels and planks, in the order they were built.
var loose: Array[RigidBody3D] = []
## Switch groups: {on, k (0 to 1), hold, left}.
var groups := {}
var switches: Array[Dictionary] = []
var ropes: Array[Dictionary] = []
## Platforms and walls that can break: {body, hp, max, stuff, back, gone, ...}.
var parts: Array[Dictionary] = []
var scenery: Scenery
var _all: Array[Dictionary] = []
var _rotor: Node3D
var _movers: Array[Dictionary] = []
var _saws: Array[Dictionary] = []
var _balls: Array[Dictionary] = []
var _presses: Array[Dictionary] = []
var _belts: Array[Dictionary] = []
var _pointers: Array[Node3D] = []
var _planks: Array[RigidBody3D] = []
var _burned := {}
var _parked := {}
var _rise := 0.0
var _sliding := false
var _rng := RandomNumberGenerator.new()


static func create(arena_id: String, show_only := false) -> Arena:
	var a := Arena.new()
	a.remote = show_only
	a.id = arena_id
	a.def = define(arena_id)
	a.theme = THEMES[a.def.theme]
	a.gravity = a.def.get("gravity", 1.0)
	return a


## Looks up an arena. Some ids are recipes, such as "tower:0:1234" (stage and
## seed), "heist:dojo:1" (base arena and side), "level:37" or "wild:1234" (seed), so a friend's computer can
## build exactly the same one from the id alone.
static func define(arena_id: String) -> Dictionary:
	var part := arena_id.split(":")
	match part[0]:
		"tower": return Levels.tower(int(part[1]), int(part[2]))
		"level": return Generator.numbered(int(part[1]))
		"wild": return Generator.wild(int(part[1]))
		"heist":
			var d: Dictionary = ARENAS[part[1]].duplicate()
			var side := 1.0 if part[2] == "1" else -1.0
			var spot: Vector2 = {"rooftop": Vector2(13.0, 0), "dojo": Vector2(14.2, 0), "sawmill": Vector2(14.4, 0),
				"ice": Vector2(14.4, 2.2), "factory": Vector2(14.4, 0)}[part[1]]
			d.van = Vector3(spot.x * side, spot.y, 0)
			d.vault = Vector3(-spot.x * side, spot.y, 0)
			d.erase("crates")
			d.erase("barrels")
			# Keep the switches clear of the van and the vault.
			d.switches = d.switches.filter(func(w: Array) -> bool: return absf(absf(w[0]) - spot.x) > 2.5 or absf(w[1] - spot.y) > 2.0)
			if part[1] == "ice":
				# These two must stay level with the ground they are parked on.
				d.platforms = d.platforms.map(func(p: Array) -> Array: return p.slice(0, 5) if p[3] > 7.0 else p)
				d.switches = []
			return d
	return ARENAS[arena_id]


func _ready() -> void:
	_rng.seed = hash(id)
	if remote:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 26.0 * gravity)
	scenery = Scenery.new()
	scenery.arena = self
	add_child(scenery)
	for w: Array in def.get("switches", []):
		_switch(w)
	for p: Array in def.platforms:
		_platform(p)
	for p: Array in def.get("panes", []):
		_pane(p)
	for c: Array in def.get("crates", []):
		_box(Vector3(c[0], c[1] + 0.5, 0), false)
	for c: Array in def.get("barrels", []):
		_box(Vector3(c[0], c[1] + 0.55, 0), true)
	for s: Dictionary in def.get("saws", []):
		var n := Weapons.saw_disc(self, s.r, Vector3(s.x, s.y, 0))
		_saws.append({"node": n, "def": s, "spin": 1.0})
	for b: Dictionary in def.get("balls", []):
		_balls.append({"node": scenery.pendulum(b), "def": b})
	for p: Dictionary in def.get("presses", []):
		_presses.append({"node": scenery.press(p), "def": p, "was": 0.0})
	for r: Array in def.get("ropes", []):
		_rope(r)
	if def.has("bridge"):
		_bridge(def.bridge[0], def.bridge[1], def.bridge[2])
	if def.has("lava"):
		_lava(def.lava)
	if def.has("tall"):
		_helicopter(Vector3(0, def.tall + 3.2, -3.5))
	if def.has("van"):
		_van(def.van)
		_vault(def.vault)
	_refresh()
	_animate(0.0)
	scenery.finish()


## Keeps the backdrop behind the camera in arenas that scroll.
func follow(at: Vector3) -> void:
	scenery.follow(at)


# ---- building --------------------------------------------------------------

func _platform(p: Array) -> void:
	var type: String = p[4]
	var opt: Dictionary = p[5] if p.size() > 5 else {}
	var w: float = p[2]
	var h: float = p[3]
	var moving: bool = type in ["move", "swing", "orbit"] or opt.has("by")
	var body: PhysicsBody3D
	if moving:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = not remote
		body = ab
	else:
		body = StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.05 if type == "ice" else 0.8
	pm.bounce = 0.9 if type == "bounce" else 0.0
	body.set("physics_material_override", pm)
	body.position = Vector3(p[0], p[1] - h * 0.5, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, h, 4)
	cs.shape = box
	body.add_child(cs)
	body.set_meta("stuff", opt.get("stuff", scenery.stuff(type)))
	add_child(body)
	var s := {"body": body, "half": h * 0.5, "w": w, "type": type, "thin": h <= 0.42 and type != "swing", "opt": opt}
	s.mat = scenery.dress(body, w, h, type, opt)
	_all.append(s)
	if type == "belt":
		(body as StaticBody3D).constant_linear_velocity = Vector3(opt.speed, 0, 0)
		_belts.append(s)
	if opt.has("hp"):
		_breakable(s, opt.hp, opt.stuff, opt.back)
		s.part.size = Vector2(w, h)
	if moving:
		if opt.has("by"):
			_group(opt.by)
		_movers.append({"body": body, "at": body.position, "type": type, "opt": opt})


func _breakable(s: Dictionary, hp: float, stuff: String, back: float) -> void:
	var part := {"body": s.body, "hp": hp, "max": hp, "stuff": stuff, "back": back, "gone": 0.0, "surface": s, "mat": s.get("mat"), "wall": false}
	s.part = part
	s.body.set_meta("part", part)
	parts.append(part)


## A wall that stands in the way until someone goes through it.
func _pane(p: Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = Vector3(p[0], p[1] + p[2] * 0.5, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, p[2], 4)
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	var s := {"body": body, "mat": scenery.pane(body, p[2], p[3])}
	_breakable(s, p[4], p[3], 18.0)
	s.part.wall = true
	s.part.size = Vector2(0.3, p[2])
	body.set_meta("stuff", p[3])


func _box(at: Vector3, barrel: bool) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.PROP
	b.collision_mask = Layers.WORLD | Layers.PROP | Layers.MOVER
	b.mass = 5.0
	b.axis_lock_linear_z = true
	b.axis_lock_angular_x = true
	b.axis_lock_angular_y = true
	var cs := CollisionShape3D.new()
	if barrel:
		var c := BoxShape3D.new()
		c.size = Vector3(0.8, 1.05, 0.8)
		cs.shape = c
		b.set_meta("barrel", true)
	else:
		var s := BoxShape3D.new()
		s.size = Vector3(0.95, 0.95, 0.95)
		cs.shape = s
	b.add_child(cs)
	b.set_meta("hp", 12.0 if barrel else 30.0)
	b.set_meta("full", b.get_meta("hp"))
	b.set_meta("home", at)
	if barrel:
		scenery.barrel(b)
	else:
		scenery.crate(b)
	b.position = at
	b.add_to_group("props")
	_let_loose(b)


func _group(called: String) -> Dictionary:
	if not groups.has(called):
		groups[called] = {"on": false, "k": 0.0, "hold": 0.0, "left": 0.0}
	return groups[called]


func _switch(w: Array) -> void:
	var g := _group(w[2])
	g.hold = float(w[3])
	switches.append({"at": Vector3(w[0], w[1], 0), "group": w[2], "node": scenery.lever(Vector3(w[0], w[1], 0)), "wait": 0.0, "swing": 0.0})


func _rope(r: Array) -> void:
	var opt: Dictionary = r[4] if r.size() > 4 else {}
	var rope := {"at": Vector3(r[0], r[1], 0), "from": Vector3(r[0], r[1], 0), "length": float(r[2]), "kind": r[3], "opt": opt,
		"a": 0.0, "v": 0.0, "riders": [], "grip": float(r[2]), "tail": 0.0}
	rope.links = scenery.rope(r[3], r[2])
	ropes.append(rope)


## A sagging row of pinned planks. They count as one surface for the bots.
func _bridge(x0: float, x1: float, y: float) -> void:
	var n := 13
	var w := (x1 - x0) / n
	var prev: PhysicsBody3D = _all[0].body
	for i in n + 1:
		var joint_at := Vector3(x0 + i * w, y - 0.12, 0)
		var next: PhysicsBody3D
		if i < n:
			var b := RigidBody3D.new()
			b.collision_layer = Layers.WORLD
			b.collision_mask = Layers.PROP
			b.mass = 9.0
			b.linear_damp = 1.2
			b.angular_damp = 2.5
			b.can_sleep = false
			b.axis_lock_linear_z = true
			b.axis_lock_angular_x = true
			b.axis_lock_angular_y = true
			var cs := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = Vector3(w * 1.02, 0.24, 4)
			cs.shape = s
			b.add_child(cs)
			scenery.plank(b, w)
			b.set_meta("stuff", "wood")
			b.position = Vector3(x0 + (i + 0.5) * w, y - 0.12, 0)
			_let_loose(b)
			_planks.append(b)
			next = b
		else:
			next = _all[1].body
		if remote:
			prev = next
			continue
		var j := PinJoint3D.new()
		j.position = joint_at
		add_child(j)
		j.node_a = j.get_path_to(prev)
		j.node_b = j.get_path_to(next)
		prev = next
	_all.append({"body": _planks[n / 2], "half": 0.12, "w": x1 - x0, "type": "bridge", "thin": false, "opt": {}})


## A bobbing arrow over a place that matters.
func _pointer(at: Vector3, tint: Color) -> void:
	var n := Node3D.new()
	n.position = at
	n.set_meta("y", at.y)
	add_child(n)
	Weapons.box(n, Vector3(0.26, 0.6, 0.2), tint, Vector3(0, 0.45, 0), Vector3.ZERO, 0.6)
	var c := Weapons.tube(n, 0.0, 0.5, tint, Vector3.ZERO, 0.42, 0.6)
	c.rotation_degrees = Vector3(0, 0, 0)
	_pointers.append(n)


func _helicopter(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var red := Color(0.93, 0.25, 0.25)
	Weapons.ball(n, 1.3, red, Vector3.ZERO, Vector3(1.5, 1, 0.9))
	Weapons.ball(n, 0.9, Color(0.6, 0.85, 1), Vector3(1.05, 0.15, 0.35), Vector3(1, 0.9, 0.9))
	Weapons.tube(n, 0.38, 3.2, red, Vector3(-2.9, 0.25, 0), 0.12)
	Weapons.box(n, Vector3(0.5, 1.2, 0.12), red, Vector3(-4.4, 0.7, 0))
	Weapons.box(n, Vector3(0.14, 0.7, 0.14), Color(0.3, 0.3, 0.36), Vector3(0, 1.5, 0))
	_rotor = Weapons.box(n, Vector3(6.4, 0.07, 0.3), Color(0.25, 0.25, 0.3), Vector3(0, 1.9, 0))
	for z: float in [-0.7, 0.7]:
		Weapons.box(n, Vector3(2.8, 0.09, 0.09), Color(0.3, 0.3, 0.36), Vector3(0.1, -1.6, z))
	_pointer(at + Vector3(0, 3.1, 0), Color(1, 0.85, 0.3))


## Parked behind the action, so nobody bumps into it.
func _van(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at + Vector3(0, 0, -1.75)
	n.scale.x = signf(at.x)
	add_child(n)
	var paint := Color(0.2, 0.62, 0.6)
	var dark := Color(0.14, 0.13, 0.2)
	Weapons.box(n, Vector3(3.2, 1.9, 1.3), paint, Vector3(-0.1, 1.35, 0))
	Weapons.box(n, Vector3(0.9, 1.15, 1.3), paint, Vector3(1.9, 0.98, 0))
	Weapons.box(n, Vector3(0.5, 0.6, 1.34), Color(0.65, 0.88, 1), Vector3(1.72, 1.55, 0))
	Weapons.box(n, Vector3(1.9, 1.5, 0.06), dark, Vector3(-0.4, 1.35, 0.66))
	for x: float in [-1.0, 1.5]:
		var c := Weapons.tube(n, 0.42, 0.25, dark, Vector3(x, 0.42, 0.62))
		c.rotation_degrees = Vector3(90, 0, 0)
	_pointer(at + Vector3(0, 3.0, 0.2), Color(0.5, 1, 0.6))


func _vault(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at + Vector3(0, 0, -1.75)
	add_child(n)
	var steel := Color(0.6, 0.64, 0.74)
	Weapons.box(n, Vector3(3.0, 2.8, 1.0), steel.darkened(0.35), Vector3(0, 1.4, 0))
	var door := Weapons.tube(n, 1.08, 0.24, steel, Vector3(0, 1.4, 0.56))
	door.rotation_degrees = Vector3(90, 0, 0)
	var hub := Weapons.tube(n, 0.3, 0.2, Color(1, 0.8, 0.3), Vector3(0, 1.4, 0.75))
	hub.rotation_degrees = Vector3(90, 0, 0)
	for i in 3:
		Weapons.box(n, Vector3(1.3, 0.1, 0.08), Color(1, 0.8, 0.3), Vector3(0, 1.4, 0.8), Vector3(0, 0, i * 60.0))
	_pointer(at + Vector3(0, 3.3, 0.2), Color(1, 0.85, 0.3))


func _lava(y: float) -> void:
	lava_y = y
	_lava_mesh = Node3D.new()
	_lava_mesh.position.y = y
	add_child(_lava_mesh)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(130, 8, 10)
	b.subdivide_width = 120
	var sh := Shader.new()
	sh.code = LAVA_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	b.material = mat
	m.mesh = b
	m.position = Vector3(0, -4.0, -1.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lava_mesh.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.4, 0.1)
	l.light_energy = 3.0
	l.omni_range = 16.0
	l.position = Vector3(0, 1.0, 3)
	_lava_mesh.add_child(l)


func _let_loose(b: RigidBody3D) -> void:
	if remote:
		b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
		b.process_mode = Node.PROCESS_MODE_DISABLED
	loose.append(b)
	add_child(b)


# ---- motion ----------------------------------------------------------------

func _on(called: String) -> float:
	var k: float = groups[called].k if groups.has(called) else 0.0
	return k * k * (3.0 - 2.0 * k)


func _animate(dt: float) -> void:
	time += dt
	if def.has("lava_by"):
		var rise := _on(def.lava_by[0]) * float(def.lava_by[1])
		if not remote:
			lava_y += rise - _rise
		_rise = rise
	if def.has("gravity_by"):
		gravity = lerpf(def.get("gravity", 1.0), def.gravity_by[1], _on(def.gravity_by[0]))
	if _lava_mesh:
		_lava_mesh.position.y = lava_y
	if _rotor:
		_rotor.rotation.y += dt * 25.0
	for p in _pointers:
		p.position.y = p.get_meta("y") + sin(time * 4.0) * 0.2
	for m in _movers:
		var o: Dictionary = m.opt
		var at: Vector3 = m.at
		match m.type:
			"move":
				var s := sin(time * TAU / o.period)
				at += Vector3(o.dx * s, o.dy * s, 0)
			"swing":
				var a := deg_to_rad(o.angle) * sin(time * TAU / o.period)
				at += Vector3(sin(a) * o.length, (1.0 - cos(a)) * o.length, 0)
			"orbit":
				var a: float = (time / o.period + o.phase) * TAU
				at += Vector3(cos(a), sin(a), 0) * o.r
		if o.has("by"):
			at += Vector3(o.to[0], o.to[1], 0) * _on(o.by)
		if o.get("tucked", false):
			m.body.visible = groups[o.by].k > 0.0
		m.body.position = at
	for s in _belts:
		var flip: float = 1.0 - 2.0 * _on(s.opt.get("flip", ""))
		(s.body as StaticBody3D).constant_linear_velocity.x = s.opt.speed * flip
		s.mat.set_shader_parameter("roll", float(s.mat.get_shader_parameter("roll")) + s.opt.speed * flip * dt)
	for s in _saws:
		var d: Dictionary = s.def
		var stopped := _on(d.get("off", ""))
		var k := sin(time * TAU / d.period)
		s.spin = 1.0 - stopped
		s.node.position = Vector3(d.x + d.dx * k, d.y + d.dy * k - stopped * d.r * 1.3, 0)
		s.node.rotation.z -= dt * 14.0 * s.spin
	for b in _balls:
		b.node.rotation.z = deg_to_rad(b.def.angle) * sin(time * TAU / b.def.period)
	for p in _presses:
		p.node.position.y = p.def.y + _press_height(p.def)
	for w in switches:
		w.wait = maxf(0.0, w.wait - dt)
		var on: bool = groups[w.group].on
		w.swing = move_toward(w.swing, 1.0 if on else 0.0, dt * 6.0)
		scenery.show_lever(w.node, w.swing, on, groups[w.group].left / maxf(0.1, groups[w.group].hold))
	for r in ropes:
		var o: Dictionary = r.opt
		r.at = r.from + Vector3(o.dx * sin(time * TAU / o.period), 0, 0) if o.has("dx") else r.from
	scenery.animate(dt)


## Up for most of the time, then a warning wobble, then down hard.
func _press_height(d: Dictionary) -> float:
	var t := fposmod(time / d.period + d.phase, 1.0)
	var h: float = d.height
	var up := 1.0
	if t < 0.08:
		up = 1.0 - pow(t / 0.08, 2.0)
	elif t < 0.2:
		up = 0.0
	elif t < 0.55:
		up = (t - 0.2) / 0.35
	elif t > 0.88:
		up = 1.0 + sin(time * 60.0) * 0.012
	return h * lerpf(up, 1.0, _on(d.get("off", "")))


func _tick_groups(dt: float) -> void:
	_sliding = false
	for called: String in groups:
		var g: Dictionary = groups[called]
		if g.on and g.hold > 0.0:
			g.left -= dt
			if g.left <= 0.0:
				g.on = false
				Sound.play("machine", -6.0)
		var k: float = move_toward(g.k, 1.0 if g.on else 0.0, dt / 1.3)
		_sliding = _sliding or k != g.k
		g.k = k


## Throws the switch nearest to a blow, if there is one.
func hit_switch(at: Vector3, reach: float) -> bool:
	for w in switches:
		var d := Vector2(at.x - w.at.x, at.y - w.at.y - 0.75)
		if w.wait > 0.0 or absf(d.x) > reach + 0.25 or absf(d.y) > reach + 0.8:
			continue
		for o in switches:
			if o.group == w.group:
				o.wait = 0.7
		var g: Dictionary = groups[w.group]
		g.on = not g.on
		g.left = g.hold
		Sound.play("switch", 0.0, 0.05, 1.0, w.at.x)
		Sound.play("machine", -4.0, 0.06, 1.0, w.at.x)
		Fx.burst(w.at + Vector3(0, 1.0, 0.5), Color(1, 0.9, 0.5), 10, 7.0, 0.07)
		return true
	return false


## Whether a platform is still inside whatever it slides out of.
func _is_away(s: Dictionary) -> bool:
	return s.opt.get("tucked", false) and groups[s.opt.by].k < 0.04


## Which surfaces can be stood on at this moment.
func _refresh() -> void:
	surfaces.clear()
	thin.clear()
	for s in _all:
		if s.opt.get("tucked", false):
			var here: bool = not _is_away(s) and not (s.has("part") and s.part.gone > 0.0)
			s.body.collision_layer = Layers.WORLD if here else 0
		if s.has("part") and s.part.gone > 0.0 or _is_away(s) or s.opt.has("by") and top_of(s) < def.bounds[2] + 2.0:
			continue
		surfaces.append(s)
		if s.thin:
			thin.append(s)


# ---- breaking things -------------------------------------------------------

func hurt_part(part: Dictionary, amount: float, at: Vector3, push := Vector3.ZERO) -> void:
	if part.gone > 0.0 or remote:
		return
	var was: float = part.hp / part.max
	part.hp -= amount
	var now: float = part.hp / part.max
	if part.hp <= 0.0:
		_break(part, push)
	elif int(was * 4.0) != int(now * 4.0):
		Sound.play("crack" if part.stuff != "metal" else "hit_metal", -4.0, 0.08, 1.0, at.x)
		Fx.debris(Vector3(at.x, at.y, 0.6), part.stuff, Vector2(0.4, 0.2), scenery.tint(part.stuff))


func _break(part: Dictionary, push: Vector3) -> void:
	part.hp = 0.0
	part.gone = part.back
	_show_part(part)
	_refresh()
	var c: Vector3 = part.body.global_position
	Fx.debris(c + Vector3(0, 0, 0.3), part.stuff, part.size, scenery.tint(part.stuff), push)
	Fx.add_shake(0.12)
	Sound.play({"glass": "glass", "ice": "glass", "wood": "splinter", "paper": "splinter", "metal": "hit_metal"}.get(part.stuff, "crumble"),
		-8.0 if part.stuff == "paper" else 0.0, 0.08, 1.0 if part.stuff != "ice" else 0.8, c.x)


func _show_part(part: Dictionary) -> void:
	var here: bool = part.gone <= 0.0
	if part.body.visible != here:
		part.body.visible = here
		part.body.collision_layer = Layers.WORLD if here else 0
	if part.mat:
		part.mat.set_shader_parameter("hurt", 1.0 - part.hp / part.max)


func _tick_parts(dt: float) -> void:
	for part in parts:
		if part.gone > 0.0:
			part.gone -= dt
			if part.gone <= 0.0:
				if part.wall and _crowded(part):
					part.gone = 1.0
					continue
				part.hp = part.max
				_show_part(part)
				_refresh()
				Fx.burst(part.body.global_position + Vector3(0, 0, 0.6), Color(1, 1, 1, 0.5), 10, 4.0, 0.16, Vector3.UP, 180.0, 0.5, 0.0, true)
		elif part.hp < part.max:
			part.hp = minf(part.max, part.hp + dt * part.max * 0.03)
			part.mat.set_shader_parameter("hurt", 1.0 - part.hp / part.max)


func _crowded(part: Dictionary) -> bool:
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if absf(f.center().x - part.body.global_position.x) < 0.9 * f.size and absf(f.center().y - part.body.global_position.y) < 2.6:
			return true
	return false


## An explosion: wrecks what it can reach.
func shake_apart(at: Vector3, radius: float, damage: float, source: Fighter) -> void:
	for part in parts:
		var c: Vector3 = part.body.global_position
		var gap := Vector2(maxf(0.0, absf(at.x - c.x) - part.size.x * 0.5), maxf(0.0, absf(at.y - c.y) - part.size.y * 0.5)).length()
		if gap < radius:
			hurt_part(part, damage * 2.2 * (1.0 - gap / radius * 0.6), at, (c - at).normalized() * 6.0)
	for b in loose:
		if is_instance_valid(b) and b.has_meta("hp") and not _parked.has(b) and b.global_position.distance_to(at) < radius * 1.1:
			hurt_box(b, damage, source)


## Barrels burn for a moment and blow up. Crates fall to bits, sometimes with something inside.
func hurt_box(b: RigidBody3D, amount: float, source: Fighter) -> void:
	if remote or _parked.has(b) or not b.has_meta("hp"):
		return
	var hp: float = b.get_meta("hp") - amount
	b.set_meta("hp", hp)
	if source:
		b.set_meta("thrower", source)
	if hp > 0.0:
		return
	if b.has_meta("barrel"):
		if not b.has_meta("fuse"):
			b.set_meta("fuse", randf_range(0.18, 0.5))
			Sound.play("fuse", -4.0, 0.08, 1.0, b.global_position.x)
		return
	var c := b.global_position
	Fx.debris(c, "wood", Vector2(0.9, 0.9), scenery.tint("wood"), b.linear_velocity)
	Sound.play("splinter", 0.0, 0.08, 1.0, c.x)
	_park(b)
	if randf() < 0.4 and Fx.stage is Fight and Fx.stage.mode != "demo":
		Fx.stage.drop_item(Weapons.random_id(), c, Vector2(randf_range(-2, 2), 7.0))


## Puts a crate away until a new one drops in. It stays in the list so that
## every computer in an online game counts the same crates.
func _park(b: RigidBody3D) -> void:
	_parked[b] = randf_range(14.0, 22.0)
	b.freeze = true
	b.position = Vector3(0, -100, 0)
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.reset_physics_interpolation()
	for key in ["fuse", "hot_until"]:
		if b.has_meta(key):
			b.remove_meta(key)


func _tick_boxes(dt: float) -> void:
	for b: RigidBody3D in _parked.keys():
		_parked[b] -= dt
		if _parked[b] <= 0.0 and not def.has("tall"):
			_parked.erase(b)
			b.set_meta("hp", b.get_meta("full"))
			b.position = Vector3(b.get_meta("home").x, def.bounds[3] + 2.0, 0)
			b.rotation = Vector3.ZERO
			b.freeze = false
			b.reset_physics_interpolation()
	for b in loose:
		if not is_instance_valid(b) or not b.has_meta("hp") or _parked.has(b):
			continue
		_loose_crate(b)
		if b.has_meta("fuse"):
			var left: float = b.get_meta("fuse") - dt
			b.set_meta("fuse", left)
			if Engine.get_physics_frames() % 6 == 0:
				Fx.burst(b.global_position + Vector3(0, 0.6, 0.4), Color(1, 0.6, 0.15), 3, 5.0, 0.12, Vector3.UP, 30.0, 0.3, 8.0)
			if left <= 0.0:
				var at := b.global_position
				var who: Fighter = b.get_meta("thrower") if b.has_meta("thrower") and is_instance_valid(b.get_meta("thrower")) else null
				_park(b)
				Fx.debris(at, "metal", Vector2(0.8, 1.0), Color(0.8, 0.2, 0.15))
				Fx.explode(at, 3.3, 34.0, who)


# ---- ropes -----------------------------------------------------------------

## A point on the rope, "d" metres down from the hook.
func rope_point(r: Dictionary, d: float) -> Vector3:
	var g := minf(d, r.grip)
	var p: Vector3 = r.at + Vector3(sin(r.a), -cos(r.a), 0) * g
	if d > g:
		p += Vector3(sin(r.tail), -cos(r.tail), 0) * (d - g)
	return p


## The rope within reach of a pair of hands: {rope, d} or {}.
func rope_near(hands: Vector3, reach: float) -> Dictionary:
	for r in ropes:
		var to: Vector3 = hands - r.at
		var d := clampf(to.length(), 1.2, r.length - 0.15)
		if to.y < 0.0 and rope_point(r, d).distance_to(hands) < reach:
			return {"rope": r, "d": d}
	return {}


func _tick_ropes(dt: float) -> void:
	for r in ropes:
		r.riders = r.riders.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.state == Fighter.SWING and f.on_rope == r)
		var g := 26.0 * maxf(0.35, gravity)
		if r.riders.is_empty():
			r.grip = move_toward(r.grip, r.length, dt * 12.0)
			r.v += (-g / maxf(3.0, r.grip) * sin(r.a) - r.v * 1.6 + sin(time * 0.9 + r.from.x) * 0.03) * dt
		else:
			var low := 0.0
			var pump := 0.0
			for f: Fighter in r.riders:
				low = maxf(low, f.grip)
				pump += f.ctl.move.x
			r.grip = low
			r.v += (-g / low * sin(r.a) + pump * 7.0 / low * cos(r.a) - r.v * 0.25) * dt
		var top: float = 15.0 / maxf(3.0, r.grip)
		r.v = clampf(r.v, -top, top)
		r.a = clampf(r.a + r.v * dt, -1.2, 1.2)
		if absf(r.a) >= 1.2:
			r.v *= -0.3
		r.tail = lerpf(r.tail, r.a * 0.35 - r.v * 0.12, minf(1.0, dt * 6.0))


# ---- shown from afar -------------------------------------------------------

## Everything about the parts that a friend's computer cannot work out itself.
func pack_parts() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	for called: String in groups:
		var g: Dictionary = groups[called]
		b.put_u16(roundi(g.k * 65535.0))
		b.put_u8(int(g.on) | int(clampf(g.left / maxf(0.1, g.hold), 0.0, 1.0) * 100.0) << 1)
	for part in parts:
		b.put_u8(0 if part.gone > 0.0 else clampi(ceili(part.hp / part.max * 255.0), 1, 255))
	for r in ropes:
		# Ropes are long, so a coarse angle would make them jump about.
		b.put_16(roundi(r.a * 10000.0))
		b.put_16(roundi(clampf(r.tail, -3.0, 3.0) * 10000.0))
		b.put_u16(roundi(clampf(r.grip / r.length, 0.0, 1.0) * 65535.0))
	return b.data_array


func show_parts(from: PackedByteArray, to: PackedByteArray, k: float) -> void:
	var size := groups.size() * 3 + parts.size() + ropes.size() * 6
	if from.size() != size or to.size() != size:
		return
	var i := 0
	for called: String in groups:
		var g: Dictionary = groups[called]
		g.k = lerpf(from.decode_u16(i), to.decode_u16(i), k) / 65535.0
		g.on = from[i + 2] & 1
		g.left = (from[i + 2] >> 1) / 100.0 * g.hold
		i += 3
	for part in parts:
		var gone := 1.0 if from[i] == 0 else 0.0
		var hp: float = from[i] / 255.0 * part.max
		if gone != part.gone or absf(hp - part.hp) > 0.01:
			part.gone = gone
			part.hp = hp
			_show_part(part)
		i += 1
	for r in ropes:
		r.a = lerpf(from.decode_s16(i), to.decode_s16(i), k) / 10000.0
		r.tail = lerpf(from.decode_s16(i + 2), to.decode_s16(i + 2), k) / 10000.0
		r.grip = lerpf(from.decode_u16(i + 4), to.decode_u16(i + 4), k) / 65535.0 * r.length
		i += 6


## Shows the moving parts as another computer says they are.
func show_moment(at: float, lava: float) -> void:
	lava_y = lava
	_animate(at - time)


func move_loose(from: PackedVector3Array, to: PackedVector3Array, k: float) -> void:
	for i in mini(loose.size(), mini(from.size(), to.size())):
		var near := absf(from[i].y - to[i].y) < 5.0
		loose[i].position = Vector3(lerpf(from[i].x, to[i].x, k), lerpf(from[i].y, to[i].y, k), 0) if near else Vector3(to[i].x, to[i].y, 0)
		loose[i].rotation.z = lerp_angle(from[i].z, to[i].z, k)


func _process(_dt: float) -> void:
	for r in ropes:
		scenery.draw_rope(self, r)


# ---- hazards ---------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if remote:
		return
	var fight := get_parent() as Fight
	if fight and fight.countdown > 0.0:
		# Everything in its starting place, and belts that carry nobody off yet.
		_animate(0.0)
		scenery.animate(dt)
		for s in _belts:
			(s.body as StaticBody3D).constant_linear_velocity.x = 0.0
		return
	_tick_groups(dt)
	var was := gravity
	_animate(dt)
	if was != gravity:
		PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 26.0 * gravity)
	if _sliding:
		_refresh()
	_tick_parts(dt)
	_tick_boxes(dt)
	_tick_ropes(dt)
	for p in _presses:
		var h: float = _press_height(p.def)
		if h < 0.05 and p.was >= 0.05:
			Sound.play("slam", -5.0, 0.05, 1.0, p.def.x)
			Fx.add_shake(0.12)
			for side: float in [-1.0, 1.0]:
				Fx.burst(Vector3(p.def.x + side * p.def.w * 0.5, p.def.y + 0.1, 0.5), Color(0.9, 0.88, 0.8, 0.6), 6, 7.0, 0.16, Vector3(side, 0.2, 0), 20.0, 0.4, 0.0, true)
		p.was = h
	for key in _burned.keys():
		_burned[key] -= dt
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		_hazards(f, dt)


func _hazards(f: Fighter, dt: float) -> void:
	var c := f.center()
	if f.on_floor:
		var s := surface_under(f)
		if not s.is_empty():
			if s.type == "bounce" and f.state != Fighter.DEAD:
				f.mover.velocity.y = 18.5
				f.on_floor = false
				Sound.play("bounce", -3.0, 0.06, 1.0, c.x)
			elif s.type == "bridge":
				for p in _planks:
					if absf(p.global_position.x - c.x) < 0.8:
						p.apply_central_force(Vector3(0, -330, 0))
			elif s.opt.get("crumble", false):
				hurt_part(s.part, dt * 13.0 * f.size, f.mover.global_position)
	if _burned.get(f, 0.0) > 0.0:
		return
	if c.y - 0.7 * f.size < lava_y:
		_burned[f] = 0.45
		Sound.play("sizzle", 0.0, 0.06, 1.0, c.x)
		Fx.burst(Vector3(c.x, lava_y, 0.5), Color(1, 0.5, 0.1), 16, 10.0, 0.16, Vector3.UP, 40.0, 0.8, 16.0, true)
		if f.alive():
			f.invincible = 0.0
			f.take_hit({"from": null, "damage": 34.0, "knock": Vector2(-signf(c.x) * 4.5, 19.0), "launch": true, "pos": c, "kind": "hazard", "quiet": true})
		return
	for s in _saws:
		if s.spin < 0.4:
			continue
		if _touching(f, s.node.global_position, s.def.r):
			_maul(f, s.node.global_position, 30.0, Vector2(9.0, 12.0), "saw")
			return
	for b in _balls:
		var at: Vector3 = (b.node.get_node("End") as Node3D).global_position
		if _touching(f, at, b.def.r):
			var speed: float = deg_to_rad(b.def.angle) * cos(time * TAU / b.def.period)
			_maul(f, at, 22.0 if b.def.kind != "iron" else 32.0, Vector2(14.0, 9.0), {"iron": "wrecking", "bell": "bell"}.get(b.def.kind, "hit_wood"), signf(speed))
			return
	for p in _presses:
		var t := fposmod(time / p.def.period + p.def.phase, 1.0)
		var h: float = _press_height(p.def)
		if t < 0.1 and _on(p.def.get("off", "")) < 0.3 and absf(c.x - p.def.x) < p.def.w * 0.5 + 0.1 and c.y > p.def.y and c.y < p.def.y + h + 1.2:
			_maul(f, Vector3(p.def.x, c.y + 0.5, 0), 40.0, Vector2(11.0, 5.0), "wrecking")
			return


func _touching(f: Fighter, at: Vector3, r: float) -> bool:
	for b in f.limbs:
		if Vector2(b.global_position.x - at.x, b.global_position.y - at.y).length() < r + 0.12:
			return true
	return false


func _maul(f: Fighter, at: Vector3, damage: float, knock: Vector2, sfx: String, way := 0.0) -> void:
	_burned[f] = 0.5
	var c := f.center()
	var away := way if way != 0.0 else signf(c.x - at.x + 0.001)
	f.take_hit({"from": null, "damage": damage, "knock": Vector2(away * knock.x, knock.y), "launch": true, "pos": c.lerp(at, 0.4), "kind": "hazard", "sfx": sfx})


## A crate that has been hit or thrown hurts whoever it lands on.
func _loose_crate(b: RigidBody3D) -> void:
	if b.global_position.y < -15.0 or b.global_position.y < lava_y - 1.0 or absf(b.global_position.x) > 45.0:
		_park(b)
		return
	if not b.has_meta("hot_until") or Time.get_ticks_msec() > int(b.get_meta("hot_until")) or b.linear_velocity.length() < 6.0:
		return
	var who: Fighter = b.get_meta("thrower") if b.has_meta("thrower") and is_instance_valid(b.get_meta("thrower")) else null
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if not f.alive() or (who and f.team == who.team):
			continue
		if f.center().distance_to(b.global_position) < 0.95 * f.size:
			b.remove_meta("hot_until")
			f.take_hit({"from": who, "damage": 14.0, "knock": Vector2(b.linear_velocity.x * 0.8, 6.0), "launch": true,
				"pos": b.global_position, "kind": "melee", "sfx": "crate"})
			b.linear_velocity *= -0.2
			hurt_box(b, 14.0, who)
			return


## Everything a bot should jump over: saws and swinging weights.
func saw_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in _saws:
		if s.spin > 0.4:
			out.append(s.node.global_position)
	for b in _balls:
		out.append((b.node.get_node("End") as Node3D).global_position)
	return out


## Whether a press is about to land on this spot.
func press_over(at: Vector3) -> bool:
	for p in _presses:
		var t := fposmod(time / p.def.period + p.def.phase, 1.0)
		if absf(at.x - p.def.x) < p.def.w * 0.5 + 0.7 and at.y < p.def.y + 3.0 and (t > 0.78 or t < 0.14) and _on(p.def.get("off", "")) < 0.3:
			return true
	return false


func top_of(s: Dictionary) -> float:
	return s.body.global_position.y + s.half


func center_x(s: Dictionary) -> float:
	return 0.0 if s.type == "bridge" else s.body.global_position.x


## The surface a fighter is standing on or falling toward, or {} over a pit.
func surface_under(f: Fighter, drop := 0.4) -> Dictionary:
	return surface_at(f.mover.global_position, drop)


func surface_at(at: Vector3, drop: float) -> Dictionary:
	var best := {}
	var best_top := -INF
	for s in surfaces:
		if absf(at.x - center_x(s)) > s.w * 0.5 + 0.2:
			continue
		var top := top_of(s)
		var slack := 1.2 if s.type == "bridge" else 0.3
		if top <= at.y + slack and top >= at.y - drop and top > best_top:
			best = s
			best_top = top
	return best


## Surfaces safe to spawn on, widest first.
## With "above", only counts surfaces from that height to a screen further up.
func spawn_points(count: int, above := -INF) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for s in surfaces:
		if s.type in ["bounce", "swing", "move", "orbit", "bridge"] or s.opt.has("by") or absf(center_x(s)) > def.bounds[1] - 3.0:
			continue
		if def.has("tall") and (absf(top_of(s) - above - 7.0) > 7.0 if above > -INF else top_of(s) > 0.1):
			continue
		var n := maxi(1, int(s.w / 3.2))
		for i in n:
			var x: float = center_x(s) + (i - (n - 1) * 0.5) * (s.w - 1.6) / maxf(1.0, n)
			spots.append(Vector3(x, top_of(s) + 0.05, 0))
	if spots.is_empty():
		spots.append(Vector3(0, above + 7.0, 0))
	var safe: Array[Vector3] = []
	for p in spots:
		var ok := true
		for s in _saws:
			ok = ok and (absf(p.x - s.def.x) > s.def.dx + 1.4 or absf(p.y - s.def.y) > 2.5)
		for s in _presses:
			ok = ok and (absf(p.x - s.def.x) > s.def.w * 0.5 + 0.6 or absf(p.y - s.def.y) > 2.5)
		for b in loose:
			# Two things in the same place get flung apart very hard.
			ok = ok and (not b.has_meta("hp") or absf(p.x - b.position.x) > 0.95 or b.position.y < p.y or b.position.y > p.y + 2.4)
		if ok:
			safe.append(p)
	safe.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	if safe.is_empty():
		safe = spots
	var out: Array[Vector3] = []
	for i in count:
		out.append(safe[int((i + 0.5) * safe.size() / count) % safe.size()])
	return out
