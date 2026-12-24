class_name Arena
extends Node3D
## Builds an arena from data and runs its moving parts and hazards.
##
## Each platform is [x, top, width, height, type, options]. Types: "solid",
## "thin" (jump through from below), "ice", "bounce", "belt" (speed),
## "move" (dx, dy, period), "swing" (length, angle, period).

## Every arena is four or five storeys high. Storeys are about 3.7 m apart,
## which a double jump clears.
const ARENAS := {
	"rooftop": {"name": "High Rise", "theme": "sunset", "bounds": [-19, 19, -7, 19], "wide": true,
		"platforms": [[0, 0, 31, 8, "solid"], [-9.5, 3.8, 9, 0.35, "thin"], [9.5, 3.8, 9, 0.35, "thin"], [0, 7.5, 11, 0.35, "thin"],
			[-14.5, 7.5, 5, 0.35, "thin"], [14.5, 7.5, 5, 0.35, "thin"], [-8, 11.2, 8, 0.35, "thin"], [8, 11.2, 8, 0.35, "thin"], [0, 14.9, 9, 0.35, "thin"]],
		"crates": [[-3, 0], [4, 0], [4, 1], [-9, 3.8], [1, 7.5]]},
	"lava": {"name": "Lava Lounge", "theme": "lava", "bounds": [-19, 19, -6, 18], "lava": -3.0,
		"platforms": [[-13, 0, 9, 4, "solid"], [13, 0, 9, 4, "solid"], [0, 0, 6, 4, "solid"],
			[-5.8, 3.2, 3.4, 0.5, "move", {"dx": 1.6, "dy": 0, "period": 5.0}], [5.8, 3.2, 3.4, 0.5, "move", {"dx": -1.6, "dy": 0, "period": 5.0}],
			[-12.5, 6.4, 8, 0.35, "thin"], [12.5, 6.4, 8, 0.35, "thin"], [0, 7.2, 8, 0.35, "thin"], [-7, 10.6, 6, 0.35, "thin"], [7, 10.6, 6, 0.35, "thin"], [0, 14.2, 7, 0.35, "thin"]]},
	"ice": {"name": "Slippery Summit", "theme": "ice", "bounds": [-19, 19, -7, 18], "wide": true,
		"platforms": [[0, 0, 19, 6, "ice"], [-14.4, 2.2, 6.5, 8, "ice"], [14.4, 2.2, 6.5, 8, "ice"], [-6.5, 5.8, 7, 0.35, "ice"], [6.5, 5.8, 7, 0.35, "ice"],
			[0, 9.4, 9, 0.35, "ice"], [-13.5, 8.4, 5, 0.35, "thin"], [13.5, 8.4, 5, 0.35, "thin"], [-6.5, 13.0, 6.5, 0.35, "thin"], [6.5, 13.0, 6.5, 0.35, "thin"]],
		"crates": [[0, 0], [0, 9.4]]},
	"sawmill": {"name": "The Sawmill", "theme": "forest", "bounds": [-19, 19, -6, 18],
		"platforms": [[0, 0, 34, 6, "solid"], [-10.5, 3.8, 9, 0.35, "thin"], [10.5, 3.8, 9, 0.35, "thin"], [0, 7.4, 10, 0.35, "thin"],
			[-11, 11.0, 8, 0.35, "thin"], [11, 11.0, 8, 0.35, "thin"], [0, 14.6, 10, 0.35, "thin"]],
		"saws": [{"x": 0, "y": 0, "dx": 6.0, "dy": 0, "period": 6.5, "r": 0.9}, {"x": 0, "y": 11.4, "dx": 5.5, "dy": 0, "period": 6.0, "r": 0.8}],
		"crates": [[-12, 0], [12, 0], [12, 1], [-11, 11]]},
	"castle": {"name": "Bouncy Castle", "theme": "candy", "bounds": [-19, 19, -7, 18],
		"platforms": [[-12.5, 0, 9.4, 5, "solid"], [12.5, 0, 9.4, 5, "solid"], [0, -1.2, 15.7, 1.4, "bounce"],
			[-13, 4.0, 7, 0.35, "thin"], [13, 4.0, 7, 0.35, "thin"], [0, 5.4, 7, 0.35, "thin"], [-8.5, 8.4, 6, 0.35, "thin"], [8.5, 8.4, 6, 0.35, "thin"],
			[0, 11.8, 9, 0.35, "thin"], [-11, 13.4, 5, 0.35, "thin"], [11, 13.4, 5, 0.35, "thin"]]},
	"bridge": {"name": "Rickety Bridge", "theme": "sunset", "bounds": [-19, 19, -7, 18],
		"platforms": [[-13.6, 0, 9, 8, "solid"], [13.6, 0, 9, 8, "solid"], [0, 4.0, 9, 0.35, "thin"], [-11, 4.6, 6, 0.35, "thin"], [11, 4.6, 6, 0.35, "thin"],
			[-6.5, 8.0, 7, 0.35, "thin"], [6.5, 8.0, 7, 0.35, "thin"], [0, 11.6, 8, 0.35, "thin"], [-10, 12.6, 6, 0.35, "thin"], [10, 12.6, 6, 0.35, "thin"]],
		"bridge": [-9.1, 9.1, -0.1]},
	"dojo": {"name": "Midnight Dojo", "theme": "night", "bounds": [-17, 17, -3, 18], "wide": true,
		"platforms": [[0, 0, 37, 6, "solid"], [-17.6, 18, 1.8, 18, "solid"], [17.6, 18, 1.8, 18, "solid"], [-9.5, 3.8, 8, 0.35, "thin"], [9.5, 3.8, 8, 0.35, "thin"],
			[0, 7.4, 13, 0.35, "thin"], [-11.5, 11.0, 8, 0.35, "thin"], [11.5, 11.0, 8, 0.35, "thin"], [0, 14.6, 9, 0.35, "thin"]],
		"crates": [[-12, 0], [12, 0], [0, 7.4], [1, 7.4]]},
	"cranes": {"name": "Crane Chaos", "theme": "day", "bounds": [-19, 19, -7, 18],
		"platforms": [[-13.5, 0, 9, 8, "solid"], [13.5, 0, 9, 8, "solid"], [0, 0, 6.4, 0.45, "swing", {"length": 20.0, "angle": 8.0, "period": 5.2}],
			[-9.5, 3.8, 7, 0.35, "thin"], [9.5, 3.8, 7, 0.35, "thin"], [0, 7.2, 5.6, 0.45, "swing", {"length": 14.0, "angle": 12.0, "period": 4.4}],
			[-12, 7.6, 6, 0.35, "thin"], [12, 7.6, 6, 0.35, "thin"], [-7.5, 11.2, 6, 0.35, "thin"], [7.5, 11.2, 6, 0.35, "thin"], [0, 14.6, 8, 0.35, "thin"]]},
	"factory": {"name": "Beatdown Factory", "theme": "factory", "bounds": [-19, 19, -6, 18], "wide": true,
		"platforms": [[-8.6, 0, 17.2, 5, "belt", {"speed": 2.8}], [8.6, 0, 17.2, 5, "belt", {"speed": -2.8}],
			[-11, 3.8, 8, 0.35, "thin"], [11, 3.8, 8, 0.35, "thin"], [0, 5.6, 9, 0.35, "belt", {"speed": 3.0}], [-11, 8.6, 8, 0.35, "belt", {"speed": 2.4}], [11, 8.6, 8, 0.35, "belt", {"speed": -2.4}],
			[0, 11.0, 4.6, 0.4, "move", {"dx": 0, "dy": 2.0, "period": 5.0}], [-8.5, 12.6, 6.5, 0.35, "thin"], [8.5, 12.6, 6.5, 0.35, "thin"]],
		"crates": [[-12, 0], [12, 0], [-12, 1], [11, 3.8]]},
	"moon": {"name": "Moon Brawl", "theme": "space", "bounds": [-19, 19, -7, 19], "gravity": 0.55,
		"platforms": [[0, 0, 15, 4, "solid"], [-14, 2.4, 8, 2, "solid"], [14, 2.4, 8, 2, "solid"], [-6.5, 6.4, 6, 0.35, "thin"], [6.5, 6.4, 6, 0.35, "thin"],
			[-14.5, 9.6, 5, 0.35, "thin"], [14.5, 9.6, 5, 0.35, "thin"], [0, 10.6, 8, 0.35, "thin"], [-7.5, 14.4, 6, 0.35, "thin"], [7.5, 14.4, 6, 0.35, "thin"]],
		"crates": [[-3, 0], [3, 0], [14, 2.4], [0, 10.6]]},
}

const THEMES := {
	"sunset": {"top": Color(0.32, 0.16, 0.42), "bottom": Color(1.0, 0.56, 0.36), "ground": Color(0.36, 0.25, 0.42), "trim": Color(1, 0.72, 0.42), "far": Color(0.72, 0.36, 0.44), "near": Color(0.48, 0.25, 0.42), "shape": "city", "sun": Color(1, 0.86, 0.55)},
	"lava": {"top": Color(0.12, 0.05, 0.12), "bottom": Color(0.75, 0.2, 0.12), "ground": Color(0.24, 0.16, 0.2), "trim": Color(0.62, 0.36, 0.32), "far": Color(0.45, 0.13, 0.13), "near": Color(0.26, 0.09, 0.13), "shape": "peaks", "sun": Color(1, 0.45, 0.2)},
	"ice": {"top": Color(0.3, 0.55, 0.85), "bottom": Color(0.85, 0.95, 1), "ground": Color(0.4, 0.66, 0.86), "trim": Color(0.94, 0.99, 1), "far": Color(0.68, 0.84, 0.95), "near": Color(0.52, 0.72, 0.9), "shape": "peaks", "sun": Color(1, 1, 0.95)},
	"forest": {"top": Color(0.2, 0.5, 0.52), "bottom": Color(0.88, 0.93, 0.64), "ground": Color(0.4, 0.27, 0.18), "trim": Color(0.52, 0.76, 0.3), "far": Color(0.5, 0.74, 0.56), "near": Color(0.28, 0.54, 0.42), "shape": "trees", "sun": Color(1, 0.98, 0.75)},
	"candy": {"top": Color(0.48, 0.4, 0.92), "bottom": Color(1, 0.75, 0.88), "ground": Color(0.93, 0.36, 0.55), "trim": Color(1, 0.88, 0.4), "far": Color(0.82, 0.62, 0.95), "near": Color(0.68, 0.48, 0.88), "shape": "towers", "sun": Color(1, 1, 0.9)},
	"night": {"top": Color(0.05, 0.06, 0.18), "bottom": Color(0.28, 0.24, 0.5), "ground": Color(0.42, 0.2, 0.2), "trim": Color(0.92, 0.72, 0.42), "far": Color(0.2, 0.18, 0.4), "near": Color(0.12, 0.11, 0.27), "shape": "towers", "sun": Color(0.95, 0.95, 1)},
	"day": {"top": Color(0.24, 0.56, 0.92), "bottom": Color(0.8, 0.94, 1), "ground": Color(0.46, 0.48, 0.56), "trim": Color(1, 0.78, 0.2), "far": Color(0.62, 0.8, 0.94), "near": Color(0.46, 0.64, 0.84), "shape": "city", "sun": Color(1, 1, 0.85)},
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
void vertex() { VERTEX.y += sin(TIME * 1.7 + VERTEX.x * 0.9) * 0.12 + sin(TIME * 2.3 + VERTEX.x * 2.1) * 0.06; }
void fragment() {
	vec2 p = UV * vec2(40.0, 6.0);
	float n = sin(p.x + TIME) + sin(p.x * 1.7 - TIME * 0.8 + p.y * 2.0) + sin(p.y * 3.0 + TIME * 0.6 + sin(p.x));
	ALBEDO = mix(vec3(0.95, 0.22, 0.03), vec3(1.0, 0.78, 0.2), smoothstep(0.4, 1.6, n));
}"

var id := "rooftop"
var def: Dictionary
var theme: Dictionary
var gravity := 1.0
## Standable tops: {body, half, w, type, thin, opt}.
var surfaces: Array[Dictionary] = []
var thin: Array[Dictionary] = []
var time := 0.0
## Top of the lava, which rises in some arenas.
var lava_y := -INF
var _lava_mesh: Node3D
var _back: Node3D
## True when another computer moves everything and this copy only shows it.
var remote := false
## Crates and planks, in the order they were built.
var loose: Array[RigidBody3D] = []
var _rotor: Node3D
var _movers: Array[Dictionary] = []
var _saws: Array[Dictionary] = []
var _planks: Array[RigidBody3D] = []
var _burned := {}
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
## seed) or "heist:dojo:1" (base arena and side), so a friend's computer can
## build exactly the same one from the id alone.
static func define(arena_id: String) -> Dictionary:
	var part := arena_id.split(":")
	match part[0]:
		"tower": return _tower(int(part[1]), int(part[2]))
		"heist":
			var d: Dictionary = ARENAS[part[1]].duplicate()
			var side := 1.0 if part[2] == "1" else -1.0
			var spot: Vector2 = {"rooftop": Vector2(13.0, 0), "dojo": Vector2(14.2, 0), "sawmill": Vector2(14.4, 0),
				"ice": Vector2(14.4, 2.2), "factory": Vector2(14.4, 0)}[part[1]]
			d.van = Vector3(spot.x * side, spot.y, 0)
			d.vault = Vector3(-spot.x * side, spot.y, 0)
			d.erase("crates")
			return d
	return ARENAS[arena_id]


static func _tower(stage: int, seed_no: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var height: float = ClimbMode.HEIGHT[stage]
	var list := [[0, 0, 24, 5, "solid"]]
	var rests: Array[float] = []
	var x := 0.0
	var y := 0.0
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var step := 0
	while y < height - 4.4:
		step += 1
		y += rng.randf_range(3.0, 3.6)
		if step % 5 == 0:
			# A resting floor: wide, so everyone fits.
			list.append([0, y, 15, 0.35, "thin"])
			rests.append(y)
			x = 0.0
			continue
		side = -side if rng.randf() < 0.7 else side
		x = clampf(x + side * rng.randf_range(3.4, 5.6), -10.0, 10.0)
		if absf(x) > 9.0:
			side = -signf(x)
		var w := rng.randf_range(4.4, 6.2) - stage * 0.4
		if stage > 0 and rng.randf() < 0.25:
			list.append([x, y, w, 0.4, "move", {"dx": 1.6, "dy": 0.0, "period": rng.randf_range(4.0, 6.0)}])
		else:
			list.append([x, y, w, 0.35, "thin"])
		if rng.randf() < 0.55:
			# A second way up.
			var other := clampf(x - signf(x + 0.01) * rng.randf_range(8.0, 12.0), -11.0, 11.0)
			list.append([other, y + rng.randf_range(-0.4, 0.4), w * 0.85, 0.35, "thin"])
	height = y + 2.9
	list.append([0, height, 14, 0.35, "thin"])
	return {"name": "The Tower", "theme": ["lava", "day", "space"][stage], "bounds": [-15, 15, -9, height + 9.0],
		"platforms": list, "lava": -7.5, "tall": height, "rests": rests}


func _ready() -> void:
	_rng.seed = hash(id)
	if remote:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 26.0 * gravity)
	_scenery()
	for p: Array in def.platforms:
		_platform(p)
	for c: Array in def.get("crates", []):
		_crate(Vector3(c[0], c[1] + 0.5, 0))
	for s: Dictionary in def.get("saws", []):
		var n := Weapons.saw_disc(self, s.r, Vector3(s.x, s.y, 0))
		_saws.append({"node": n, "def": s})
	if def.has("bridge"):
		_bridge(def.bridge[0], def.bridge[1], def.bridge[2])
	if def.has("lava"):
		_lava(def.lava)
	if def.has("tall"):
		_helicopter(Vector3(0, def.tall + 3.2, -3.5))
	if def.has("van"):
		_van(def.van)
		_vault(def.vault)
	_animate(0.0)


## Keeps the backdrop behind the camera in arenas that scroll.
func follow(y: float) -> void:
	if def.has("tall"):
		_back.position.y = maxf(0.0, y - 5.0) * 0.93


func _scenery() -> void:
	_back = Node3D.new()
	_back.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_back)
	var sky := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(230, 115)
	var sh := Shader.new()
	sh.code = SKY_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("top", theme.top)
	sm.set_shader_parameter("bottom", theme.bottom)
	sm.set_shader_parameter("sun", theme.sun)
	quad.material = sm
	sky.mesh = quad
	sky.position = Vector3(0, 2, -75)
	_back.add_child(sky)
	# Three or four big, faint shapes and nothing else, so the fighters stand out.
	var tint: Color = (theme.far as Color).lerp(theme.bottom, 0.45)
	var mat := Fx.flat(tint)
	var x := -62.0
	while x < 62.0:
		var w := _rng.randf_range(15.0, 26.0)
		var h := _rng.randf_range(16.0, 30.0)
		var mesh: PrimitiveMesh
		if theme.shape in ["peaks", "trees"]:
			mesh = PrismMesh.new()
			mesh.size = Vector3(w * 1.9, h, 1)
			mesh.left_to_right = _rng.randf_range(0.35, 0.65)
		else:
			mesh = BoxMesh.new()
			mesh.size = Vector3(w * 0.8, h, 1)
		_still(mesh, mat, Vector3(x, h * 0.5 - 22.0, -46.0))
		x += w * _rng.randf_range(1.1, 1.6)


func _still(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_back.add_child(m)
	return m


func _platform(p: Array) -> void:
	var type: String = p[4]
	var opt: Dictionary = p[5] if p.size() > 5 else {}
	var w: float = p[2]
	var h: float = p[3]
	var moving := type in ["move", "swing"]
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
	if type == "belt":
		(body as StaticBody3D).constant_linear_velocity = Vector3(opt.speed, 0, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, h, 4)
	cs.shape = box
	body.add_child(cs)
	_dress(body, w, h, type, opt)
	add_child(body)
	var s := {"body": body, "half": h * 0.5, "w": w, "type": type, "thin": h <= 0.42 and not moving, "opt": opt}
	surfaces.append(s)
	if s.thin:
		thin.append(s)
	if moving:
		_movers.append({"body": body, "at": body.position, "type": type, "opt": opt})


func _dress(body: Node3D, w: float, h: float, type: String, opt: Dictionary) -> void:
	var ground: Color = theme.ground.darkened(0.45)
	var trim: Color = ground.lightened(0.16)
	if type == "bounce":
		ground = Color(0.35, 0.3, 0.9)
		trim = Color(0.4, 1, 0.9)
	var depth := 2.6
	var lip := minf(0.28, h * 0.5)
	var core := Weapons.box(body, Vector3(w, h - lip, depth), ground, Vector3(0, -lip * 0.5, -0.4))
	(core.mesh as BoxMesh).material = Toon.make(ground, 0.045)
	var top := Weapons.box(body, Vector3(w + 0.14, lip, depth + 0.14), trim, Vector3(0, h * 0.5 - lip * 0.5, -0.4))
	(top.mesh as BoxMesh).material = Toon.make(trim, 0.045)
	if type == "belt":
		for i in int(w / 1.4):
			var l := Label3D.new()
			l.text = ">" if opt.speed > 0 else "<"
			l.font = Fx.font
			l.font_size = 96
			l.outline_size = 0
			l.pixel_size = 0.006
			l.modulate = Color(0.15, 0.13, 0.2)
			l.position = Vector3(-w * 0.5 + 0.7 + i * 1.4, h * 0.5 - 0.15, 1.0)
			body.add_child(l)
	if type == "swing":
		for x: float in [-w * 0.42, w * 0.42]:
			var chain := Weapons.box(body, Vector3(0.09, opt.length, 0.09), Color(0.3, 0.3, 0.36), Vector3(x, opt.length * 0.5, -0.8))
			chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _crate(at: Vector3) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.PROP
	b.collision_mask = Layers.WORLD | Layers.PROP | Layers.MOVER
	b.mass = 5.0
	b.axis_lock_linear_z = true
	b.axis_lock_angular_x = true
	b.axis_lock_angular_y = true
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.95, 0.95, 0.95)
	cs.shape = s
	b.add_child(cs)
	Weapons.box(b, Vector3(0.95, 0.95, 0.95), Color(0.78, 0.55, 0.3), Vector3.ZERO)
	for a in [0.0, 90.0]:
		for y in [-0.38, 0.38]:
			var v := Vector3(0, y, 0.48).rotated(Vector3.BACK, deg_to_rad(a))
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.95, 0.17, 0.05)
			bm.material = Toon.make(Color(0.6, 0.38, 0.18), 0.0)
			m.mesh = bm
			m.position = v
			m.rotation_degrees.z = a
			b.add_child(m)
	b.position = at
	b.add_to_group("props")
	_let_loose(b)


## A sagging row of pinned planks. They count as one surface for the bots.
func _bridge(x0: float, x1: float, y: float) -> void:
	var n := 13
	var w := (x1 - x0) / n
	var prev: PhysicsBody3D = surfaces[0].body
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
			Weapons.box(b, Vector3(w * 0.9, 0.2, 2.4), Color(0.72, 0.48, 0.28), Vector3(0, 0, -0.3))
			b.position = Vector3(x0 + (i + 0.5) * w, y - 0.12, 0)
			_let_loose(b)
			_planks.append(b)
			next = b
		else:
			next = surfaces[1].body
		if remote:
			prev = next
			continue
		var j := PinJoint3D.new()
		j.position = joint_at
		add_child(j)
		j.node_a = j.get_path_to(prev)
		j.node_b = j.get_path_to(next)
		prev = next
	surfaces.append({"body": _planks[n / 2], "half": 0.12, "w": x1 - x0, "type": "bridge", "thin": false, "opt": {}})


func _sign(at: Vector3, text: String, tint: Color, px := 0.006) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Fx.font
	l.font_size = 128
	l.outline_size = 30
	l.pixel_size = px
	l.modulate = tint
	l.position = at
	add_child(l)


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
	_sign(at + Vector3(0, 3.1, 0), "GET TO THE CHOPPER!", Color(1, 0.85, 0.3), 0.008)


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
	_sign(at + Vector3(0, 3.0, 0.2), "VAN", Color(0.5, 1, 0.6))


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
	_sign(at + Vector3(0, 3.3, 0.2), "VAULT", Color(1, 0.85, 0.3))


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


func _animate(dt: float) -> void:
	time += dt
	if _lava_mesh:
		_lava_mesh.position.y = lava_y
	if _rotor:
		_rotor.rotation.y += dt * 25.0
	for m in _movers:
		var o: Dictionary = m.opt
		var s := sin(time * TAU / o.period)
		if m.type == "move":
			m.body.position = m.at + Vector3(o.dx * s, o.dy * s, 0)
		else:
			var a := deg_to_rad(o.angle) * s
			m.body.position = m.at + Vector3(sin(a) * o.length, (1.0 - cos(a)) * o.length, 0)
	for s in _saws:
		var d: Dictionary = s.def
		var k := sin(time * TAU / d.period)
		s.node.position = Vector3(d.x + d.dx * k, d.y + d.dy * k, 0)
		s.node.rotation.z -= dt * 14.0


func _let_loose(b: RigidBody3D) -> void:
	if remote:
		b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
		b.process_mode = Node.PROCESS_MODE_DISABLED
	loose.append(b)
	add_child(b)


## Shows the moving parts as another computer says they are.
func show_moment(at: float, lava: float) -> void:
	lava_y = lava
	_animate(at - time)


func move_loose(from: PackedVector3Array, to: PackedVector3Array, k: float) -> void:
	for i in mini(loose.size(), mini(from.size(), to.size())):
		loose[i].position = Vector3(lerpf(from[i].x, to[i].x, k), lerpf(from[i].y, to[i].y, k), 0)
		loose[i].rotation.z = lerp_angle(from[i].z, to[i].z, k)


func _physics_process(dt: float) -> void:
	if remote:
		return
	_animate(dt)
	for key in _burned.keys():
		_burned[key] -= dt
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		_hazards(f)
	for b: RigidBody3D in get_tree().get_nodes_in_group("props"):
		_loose_crate(b)


func _hazards(f: Fighter) -> void:
	var c := f.center()
	if f.on_floor:
		var s := surface_under(f)
		if not s.is_empty():
			if s.type == "bounce" and f.state != Fighter.DEAD:
				f.mover.velocity.y = 18.5
				f.on_floor = false
				Sound.play("bounce", -3.0)
			elif s.type == "bridge":
				for p in _planks:
					if absf(p.global_position.x - c.x) < 0.8:
						p.apply_central_force(Vector3(0, -330, 0))
	if _burned.get(f, 0.0) > 0.0:
		return
	if c.y - 0.7 * f.size < lava_y:
		_burned[f] = 0.45
		Sound.play("sizzle")
		Fx.burst(Vector3(c.x, lava_y, 0.5), Color(1, 0.5, 0.1), 16, 10.0, 0.16, Vector3.UP, 40.0, 0.8, 16.0, true)
		if f.alive():
			f.invincible = 0.0
			f.take_hit({"from": null, "damage": 34.0, "knock": Vector2(-signf(c.x) * 4.5, 19.0), "launch": true, "pos": c, "kind": "hazard", "quiet": true})
		return
	for s in _saws:
		var at: Vector3 = s.node.global_position
		var r: float = s.def.r
		for b in f.limbs:
			if Vector2(b.global_position.x - at.x, b.global_position.y - at.y).length() < r + 0.12:
				_burned[f] = 0.5
				var away := signf(c.x - at.x)
				f.take_hit({"from": null, "damage": 30.0, "knock": Vector2(away * 9.0, 12.0), "launch": true,
					"pos": b.global_position, "kind": "hazard", "sfx": "saw"})
				return


## A crate that has been hit or thrown hurts whoever it lands on.
func _loose_crate(b: RigidBody3D) -> void:
	if b.global_position.y < -15.0 or b.global_position.y < lava_y - 1.0:
		b.queue_free()
		return
	if not b.has_meta("hot_until") or Time.get_ticks_msec() > int(b.get_meta("hot_until")) or b.linear_velocity.length() < 6.0:
		return
	var who: Fighter = b.get_meta("thrower") if is_instance_valid(b.get_meta("thrower")) else null
	for f: Fighter in get_tree().get_nodes_in_group("fighters"):
		if not f.alive() or (who and f.team == who.team):
			continue
		if f.center().distance_to(b.global_position) < 0.95 * f.size:
			b.remove_meta("hot_until")
			f.take_hit({"from": who, "damage": 14.0, "knock": Vector2(b.linear_velocity.x * 0.8, 6.0), "launch": true,
				"pos": b.global_position, "kind": "melee", "sfx": "crate"})
			b.linear_velocity *= -0.2
			return


func saw_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in _saws:
		out.append(s.node.global_position)
	return out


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
		if s.type in ["bounce", "swing", "move", "bridge"] or absf(center_x(s)) > def.bounds[1] - 3.0:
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
			ok = ok and absf(p.x - s.def.x) > s.def.dx + 1.4 or absf(p.y - s.def.y) > 2.5
		if ok:
			safe.append(p)
	safe.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var out: Array[Vector3] = []
	for i in count:
		out.append(safe[int((i + 0.5) * safe.size() / count) % safe.size()])
	return out
