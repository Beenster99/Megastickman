class_name Scenery
extends Node3D
## Draws an arena: what its platforms are made of, the props around them and the
## world behind. Nothing in here can be touched.

const GROUND := preload("res://scripts/surface.gdshader")
const CLEAR := preload("res://scripts/pane.gdshader")

## Per theme: the kind of ground for big blocks and for thin platforms (see
## surface.gdshader), their colours, the light, and what the air is full of.
const LOOKS := {
	"sunset": {"block": 0, "thin": 2, "stuff": "stone", "ledge": "metal", "base": Color(0.36, 0.25, 0.38), "dark": Color(0.13, 0.09, 0.19), "top": Color(0.47, 0.35, 0.47), "lamp": Color(1, 0.78, 0.4),
		"ledge_base": Color(0.31, 0.26, 0.36), "ledge_top": Color(0.62, 0.47, 0.5), "sun": Color(1, 0.72, 0.5), "sun_power": 0.75, "air": Color(0.78, 0.66, 0.9), "air_power": 0.6, "bits": "dust"},
	"canyon": {"block": 11, "thin": 3, "stuff": "stone", "ledge": "wood", "base": Color(0.68, 0.36, 0.24), "dark": Color(0.36, 0.16, 0.14), "top": Color(0.87, 0.6, 0.36), "lamp": Color(1, 0.8, 0.4),
		"ledge_base": Color(0.52, 0.32, 0.19), "ledge_top": Color(0.7, 0.46, 0.27), "sun": Color(1, 0.84, 0.6), "sun_power": 0.85, "air": Color(0.9, 0.76, 0.86), "air_power": 0.55, "bits": "dust"},
	"lava": {"block": 4, "thin": 4, "stuff": "stone", "ledge": "stone", "base": Color(0.27, 0.2, 0.24), "dark": Color(0.1, 0.06, 0.09), "top": Color(0.36, 0.29, 0.34), "lamp": Color(1, 0.36, 0.06),
		"ledge_base": Color(0.3, 0.22, 0.26), "ledge_top": Color(0.44, 0.34, 0.39), "sun": Color(1, 0.62, 0.42), "sun_power": 0.5, "air": Color(1, 0.66, 0.6), "air_power": 0.6, "bits": "embers"},
	"ice": {"block": 5, "thin": 5, "stuff": "ice", "ledge": "ice", "base": Color(0.42, 0.7, 0.9), "dark": Color(0.14, 0.32, 0.58), "top": Color(0.93, 0.98, 1), "lamp": Color(1, 0.85, 0.5),
		"ledge_base": Color(0.5, 0.78, 0.95), "ledge_top": Color(0.96, 1, 1), "sun": Color(1, 0.97, 0.9), "sun_power": 0.6, "air": Color(0.82, 0.92, 1), "air_power": 0.62, "bits": "snow"},
	"forest": {"block": 3, "thin": 3, "stuff": "wood", "ledge": "wood", "base": Color(0.48, 0.32, 0.2), "dark": Color(0.2, 0.12, 0.08), "top": Color(0.72, 0.53, 0.32), "lamp": Color(1, 0.8, 0.4),
		"ledge_base": Color(0.55, 0.37, 0.22), "ledge_top": Color(0.76, 0.56, 0.34), "sun": Color(1, 0.95, 0.75), "sun_power": 0.8, "air": Color(0.82, 0.94, 0.86), "air_power": 0.55, "bits": "leaves"},
	"candy": {"block": 6, "thin": 6, "stuff": "candy", "ledge": "candy", "base": Color(0.95, 0.36, 0.55), "dark": Color(0.98, 0.83, 0.88), "top": Color(0.95, 0.88, 0.95), "lamp": Color(1, 0.9, 0.5),
		"ledge_base": Color(0.35, 0.62, 0.95), "ledge_top": Color(0.95, 0.88, 0.95), "sun": Color(1, 0.98, 0.9), "sun_power": 0.65, "air": Color(0.96, 0.9, 1), "air_power": 0.62, "bits": "confetti"},
	"night": {"block": 3, "thin": 3, "stuff": "wood", "ledge": "wood", "base": Color(0.36, 0.17, 0.15), "dark": Color(0.13, 0.06, 0.09), "top": Color(0.58, 0.44, 0.3), "lamp": Color(1, 0.75, 0.4),
		"ledge_base": Color(0.58, 0.16, 0.15), "ledge_top": Color(0.76, 0.55, 0.33), "sun": Color(0.72, 0.8, 1), "sun_power": 0.55, "air": Color(0.78, 0.76, 1), "air_power": 0.62, "bits": "petals"},
	"day": {"block": 1, "thin": 2, "stuff": "stone", "ledge": "metal", "base": Color(0.68, 0.42, 0.34), "dark": Color(0.36, 0.24, 0.23), "top": Color(0.72, 0.71, 0.7), "lamp": Color(1, 0.85, 0.4),
		"ledge_base": Color(0.9, 0.6, 0.12), "ledge_top": Color(0.6, 0.62, 0.68), "sun": Color(1, 0.97, 0.88), "sun_power": 0.85, "air": Color(0.86, 0.93, 1), "air_power": 0.58, "bits": "dust"},
	"factory": {"block": 2, "thin": 2, "stuff": "metal", "ledge": "metal", "base": Color(0.34, 0.4, 0.44), "dark": Color(0.12, 0.15, 0.18), "top": Color(0.95, 0.66, 0.15), "lamp": Color(1, 0.75, 0.35),
		"ledge_base": Color(0.36, 0.42, 0.46), "ledge_top": Color(0.62, 0.68, 0.7), "sun": Color(1, 0.94, 0.78), "sun_power": 0.6, "air": Color(0.84, 0.95, 0.92), "air_power": 0.58, "bits": "sparks"},
	"space": {"block": 7, "thin": 2, "stuff": "stone", "ledge": "metal", "base": Color(0.55, 0.55, 0.63), "dark": Color(0.26, 0.26, 0.36), "top": Color(0.74, 0.74, 0.82), "lamp": Color(0.4, 0.85, 1),
		"ledge_base": Color(0.74, 0.76, 0.84), "ledge_top": Color(0.9, 0.92, 0.98), "sun": Color(0.95, 0.97, 1), "sun_power": 0.9, "air": Color(0.7, 0.74, 1), "air_power": 0.42, "bits": "dust"},
}

const TINTS := {"glass": Color(0.72, 0.93, 1), "ice": Color(0.7, 0.9, 1), "paper": Color(0.98, 0.93, 0.8), "candy": Color(0.72, 0.42, 0.2), "wood": Color(0.66, 0.45, 0.26), "metal": Color(0.5, 0.56, 0.6)}

## How much of the world behind is hidden in the haze, and how far the still
## things that stand near the fighters fade toward it.
const VEIL := 0.68
const FADE := 0.42

var arena: Arena
var look: Dictionary
var theme: Dictionary
var _back: Node3D
var _drift: Array[Dictionary] = []
var _spin: Array[Dictionary] = []
var _blink: Array[Dictionary] = []
## Pairs of lamps, red and green, that show which way a switch is thrown.
var _signals: Array[Dictionary] = []
var _backed: Array[Node3D] = []
var _air: Node3D
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	theme = arena.theme
	look = LOOKS[arena.def.theme]
	_rng.seed = hash(arena.id)
	_back = Node3D.new()
	add_child(_back)
	_sky()
	call("_far_" + arena.def.theme)
	_mist()
	_fill_air()


# ---- what things are made of -----------------------------------------------

func stuff(type: String) -> String:
	return "metal" if type == "belt" else ("candy" if type == "bounce" else look.stuff)


func tint(what: String) -> Color:
	return TINTS.get(what, (look.base as Color).lightened(0.1))


func _material(kind: int, base: Color, dark: Color, top: Color, w: float, h: float, cap: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	for key: String in ["kind", "base", "dark", "top", "cap"]:
		m.set_shader_parameter(key, {"kind": kind, "base": base, "dark": dark, "top": top, "cap": cap}[key])
	m.set_shader_parameter("lamp", look.lamp)
	m.set_shader_parameter("size", Vector2(w, h))
	m.set_shader_parameter("seed", _rng.randf() * 50.0)
	m.set_shader_parameter("roll", 0.0)
	return m


func _clear(tint_: Color, body: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLEAR
	m.set_shader_parameter("tint", tint_)
	m.set_shader_parameter("body", body)
	return m


func _slab(root: Node3D, size: Vector3, at: Vector3, mat: Material, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return m


func _bar(root: Node3D, a: Vector3, b: Vector3, width: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, a.distance_to(b), width)
	box.material = Toon.make(color, 0.0, glow)
	m.mesh = box
	m.position = (a + b) * 0.5
	var d := b - a
	m.rotation.z = atan2(d.y, d.x) - PI * 0.5
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return m


## Builds the look of a platform, and returns the material that shows its cracks.
func dress(body: Node3D, w: float, h: float, type: String, opt: Dictionary) -> ShaderMaterial:
	var depth := 2.6
	var kind: int = look.block
	var base: Color = look.base
	var dark: Color = look.dark
	var top: Color = look.top
	var cap := 0.3
	if h < 0.6:
		kind = look.thin
		base = look.ledge_base
		top = look.ledge_top
		cap = 0.1
	match opt.get("stuff", ""):
		"wood": kind = 3; base = Color(0.6, 0.42, 0.25); dark = Color(0.24, 0.15, 0.1); top = Color(0.74, 0.55, 0.33)
		"metal": kind = 2; base = Color(0.42, 0.48, 0.52); dark = Color(0.14, 0.17, 0.2); top = Color(0.7, 0.72, 0.74)
		"stone": kind = 11 if look.block != 4 else 4
		"candy": kind = 13; base = Color(0.74, 0.45, 0.22); dark = Color(0.45, 0.24, 0.12); top = Color(1, 0.95, 0.9); cap = 0.13
	if type == "belt":
		kind = 9
		base = Color(0.3, 0.33, 0.37)
	elif type == "bounce":
		kind = 6
		base = Color(0.35, 0.3, 0.9)
		dark = Color(0.45, 0.85, 0.98)
		top = Color(0.55, 1, 0.9)
	var mat := _material(kind, base, dark, top, w, h, cap)
	if opt.get("stuff", "") in ["glass"]:
		mat = _clear(TINTS.glass, 0.3)
		_slab(body, Vector3(w, h * 0.8, depth), Vector3(0, 0, -0.4), mat, false)
		var frame := Color(0.8, 0.84, 0.9) if arena.def.theme == "space" else Color(0.28, 0.22, 0.32)
		var n := maxi(2, int(w / 1.8))
		for i in n + 1:
			_slab(body, Vector3(0.09, h * 0.9, depth + 0.06), Vector3(lerpf(-w, w, float(i) / n) * 0.5, 0, -0.4), Toon.make(frame))
		_slab(body, Vector3(w, 0.1, 0.1), Vector3(0, -h * 0.4, 0.92), Toon.make(frame))
		return mat
	# The ground goes on down out of sight, though only the top part can be touched.
	var deeper := 10.0 if h > 3.0 and body.position.y < 0.0 and arena.def.theme != "space" else 0.0
	if deeper > 0.0:
		mat.set_shader_parameter("size", Vector2(w, h + deeper))
	_slab(body, Vector3(w, h + deeper, depth), Vector3(0, -deeper * 0.5, -0.4), mat)
	if opt.has("by") or opt.has("flip"):
		var called: String = opt.get("by", opt.get("flip", ""))
		for x: float in ([-w * 0.5 + 0.3, w * 0.5 - 0.3] if h < 0.6 else [0.0]):
			signal_lamp(body, Vector3(x, 0.0 if h < 0.6 else h * 0.5 - 0.95, 0.95), called)
	if opt.get("tucked", false):
		_backed.append(body)
	if h >= 0.6:
		if type != "belt" and kind != 6:
			_slab(body, Vector3(w + 0.16, 0.2, depth + 0.16), Vector3(0, h * 0.5 - 0.1, -0.4), Toon.make(top.darkened(0.08)))
		_skirt(body, w, h, type)
		if type in ["solid", "ice", "belt"] and w > 5.0:
			_furnish(body, w, h)
	else:
		_under(body, w, h, type, opt)
	return mat


func _furnish(body: Node3D, w: float, h: float) -> void:
	var top := body.position.y + h * 0.5
	var taken := []
	var busy: Array = arena.def.get("switches", []) + arena.def.get("panes", []) + arena.def.get("crates", [])
	for key: String in ["van", "vault"]:
		if arena.def.has(key):
			for dx: float in [-2.0, -0.7, 0.7, 2.0]:
				busy.append([arena.def[key].x + dx, arena.def[key].y])
	for p: Dictionary in arena.def.get("presses", []):
		busy.append([p.x, p.y])
	for at: Array in busy:
		if absf(at[1] - top) < 0.3:
			taken.append(at[0] - body.position.x)
	if arena.def.theme == "sunset":
		# The roof has its machinery already.
		taken.append_array([-w * 0.32, w * 0.2, -w * 0.08, w * 0.42])
	Props.furnish(_faded(body), arena.def.theme, w, h * 0.5, taken, _rng, 0 if body.position.x <= 0.0 else 2)


## Keeps the front of a platform behind the face of whatever it slides out of.
func _set_back(body: Node3D) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			c.position.z -= 0.12


## A lamp that is red until the switches of a group are thrown, then green.
func signal_lamp(root: Node3D, at: Vector3, called: String) -> void:
	var case := _slab(root, Vector3(0.3, 0.3, 0.1), at, Toon.make(Color(0.12, 0.12, 0.16)), false)
	var pair := {"group": called}
	for on: bool in [false, true]:
		var m := Weapons.ball(case, 0.1, Color(0.3, 1, 0.45) if on else Color(1, 0.26, 0.2), Vector3(0, 0, 0.05), Vector3(1, 1, 0.5), 0.9)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = not on
		pair[on] = m
	_signals.append(pair)


## Things that belong to a big block of ground.
func _skirt(body: Node3D, w: float, h: float, type: String) -> void:
	var y := h * 0.5
	match arena.def.theme:
		"sunset":
			_parapet(body, w, y)
		"ice":
			for i in int(w / 1.1):
				_icicle(body, Vector3(-w * 0.5 + 0.5 + i * 1.1, y - 0.2, 0.92), _rng.randf_range(0.25, 0.8))
		"day":
			for x: float in [-w * 0.5 + 0.35, w * 0.5 - 0.35]:
				_slab(body, Vector3(0.5, h, 0.3), Vector3(x, -0.2, 0.9), _material(12, look.top, Color(0.13, 0.12, 0.15), Color(1, 0.75, 0.15), 0.5, h, 0.0))
		"forest":
			for i in int(w / 4.0):
				var x := -w * 0.5 + 2.0 + i * 4.0
				_slab(body, Vector3(0.5, h - 0.4, 0.4), Vector3(x, -0.3, 0.95), _material(3, Color(0.4, 0.26, 0.16), Color(0.18, 0.1, 0.07), Color(0.4, 0.26, 0.16), 0.5, h, 0.0))
				for k in 3:
					Weapons.ball(body, _rng.randf_range(0.16, 0.3), Color(0.35, 0.58, 0.25).darkened(_rng.randf() * 0.25), Vector3(x + _rng.randf_range(-1.6, 1.6), y - 0.02, -1.6), Vector3(1.5, 1, 1))
		"candy":
			if type != "bounce":
				for x: float in [-w * 0.5, w * 0.5]:
					Weapons.ball(body, 0.45, look.top, Vector3(x, y - 0.35, -0.2), Vector3(0.8, 0.9, 2.2))
		"night":
			_slab(body, Vector3(w, 0.16, 0.1), Vector3(0, y - 0.62, 0.95), Toon.make(Color(0.82, 0.62, 0.3)))
		"space", "canyon", "lava":
			if arena.def.theme == "space":
				# The ragged underside of a rock that hangs in the void.
				for p: Array in [[-0.27, 0.46, 1.5], [0.24, 0.52, 1.1], [0.02, 0.6, 2.3]]:
					var m := MeshInstance3D.new()
					var rock := PrismMesh.new()
					rock.size = Vector3(w * p[1], p[2], 2.3)
					m.mesh = rock
					m.material_override = _material(look.block, look.base.darkened(0.3), look.dark.darkened(0.3), look.top, w * p[1], p[2], 0.0)
					m.rotation.z = PI
					m.position = Vector3(w * p[0], -y - p[2] * 0.5 + 0.02, -0.45)
					body.add_child(m)
			for i in int(w / 2.6):
				var r := _rng.randf_range(0.25, 0.6)
				var x := _rng.randf_range(-w * 0.5 + 0.6, w * 0.5 - 0.6)
				_slab(body, Vector3(r * 1.7, r * 1.3, r), Vector3(x, y + r * 0.2, -1.65), _material(look.block, look.base, look.dark, look.top, 1.0, 1.0, 0.0)).rotation.z = _rng.randf_range(-0.4, 0.4)


func _parapet(block: Node3D, w: float, y: float) -> void:
	var body := _faded(block)
	# Kit that lives on a roof, all of it behind the fighters.
	var steel := Color(0.4, 0.35, 0.46)
	for x: float in [-w * 0.32, w * 0.2]:
		_slab(body, Vector3(1.9, 1.1, 0.7), Vector3(x, y + 0.55, -1.75), Toon.make(steel.darkened(0.2)))
		_slab(body, Vector3(1.5, 0.12, 0.1), Vector3(x, y + 0.85, -1.38), Toon.make(steel.darkened(0.5)))
		_slab(body, Vector3(1.5, 0.12, 0.1), Vector3(x, y + 0.55, -1.38), Toon.make(steel.darkened(0.5)))
		_slab(body, Vector3(1.5, 0.12, 0.1), Vector3(x, y + 0.25, -1.38), Toon.make(steel.darkened(0.5)))
	_bar(body, Vector3(w * 0.42, y, -1.8), Vector3(w * 0.42, y + 3.2, -1.8), 0.09, steel)
	_blinker(body, Vector3(w * 0.42, y + 3.3, -1.8), Color(1, 0.25, 0.2))
	_bar(body, Vector3(-w * 0.08, y, -1.8), Vector3(-w * 0.08, y + 1.5, -1.8), 0.24, steel.darkened(0.1))
	_bar(body, Vector3(-w * 0.08, y + 1.5, -1.8), Vector3(-w * 0.08 + 0.7, y + 1.5, -1.8), 0.24, steel.darkened(0.1))


## Whatever is put in here fades toward the colour of the air.
func _faded(root: Node3D) -> Node3D:
	var n := Node3D.new()
	n.set_meta("faded", true)
	root.add_child(n)
	return n


func _icicle(root: Node3D, at: Vector3, length: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.09
	c.bottom_radius = 0.0
	c.height = length
	c.radial_segments = 6
	c.material = Toon.make(Color(0.85, 0.96, 1))
	var m := MeshInstance3D.new()
	m.mesh = c
	m.position = at - Vector3(0, length * 0.5, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _blinker(root: Node3D, at: Vector3, color: Color) -> void:
	_blink.append({"node": Weapons.ball(root, 0.1, color, at, Vector3.ONE, 2.0), "off": _rng.randf()})


## A round lamp with a soft halo round it.
func _lamp(root: Node3D, at: Vector3, r: float, color: Color) -> void:
	Weapons.ball(root, r, color, at, Vector3.ONE, 1.6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := Sketch.new()
	s.disc(Vector2.ZERO, r * 6.0, Color(color, 0.32), Color(color, 0.0))
	var m := s.mesh()
	m.position = at + Vector3(0, 0, -0.2)
	root.add_child(m)


## What holds a thin platform up, and what hangs from it.
func _under(body: Node3D, w: float, h: float, type: String, opt: Dictionary) -> void:
	var half := w * 0.5
	var low := -h * 0.5
	var moving := type in ["move", "swing", "orbit"] or opt.has("by")
	if type == "swing" or opt.has("chains"):
		var length: float = opt.get("length", 26.0)
		for x: float in [-w * 0.42, w * 0.42]:
			# Behind everything, so they never run through a platform higher up.
			_bar(body, Vector3(x, 0, -1.78), Vector3(x, length, -1.78), 0.09, Color(0.32, 0.32, 0.38))
	if type == "belt":
		for x: float in [-half, half]:
			var c := Weapons.tube(body, h * 0.62, 2.7, Color(0.75, 0.55, 0.15), Vector3(x, 0, -0.4))
			c.rotation_degrees = Vector3(90, 0, 0)
	match arena.def.theme:
		"sunset":
			_truss(body, w, low, Color(0.2, 0.15, 0.27))
			if not moving:
				_rail(body, w, h * 0.5, Color(0.27, 0.21, 0.34))
				_lamp(body, Vector3(-half + 0.25, low - 0.18, 0.7), 0.09, Color(1, 0.75, 0.4))
				_lamp(body, Vector3(half - 0.25, low - 0.18, 0.7), 0.09, Color(1, 0.75, 0.4))
		"day":
			_truss(body, w, low, Color(0.62, 0.4, 0.08))
			for x: float in [-half + 0.2, half - 0.2]:
				_slab(body, Vector3(0.42, h + 0.04, 2.66), Vector3(x, 0, -0.4), _material(12, look.top, Color(0.13, 0.12, 0.15), Color(1, 0.75, 0.15), 0.4, h, 0.0))
			if not moving:
				_rail(body, w, h * 0.5, Color(0.75, 0.5, 0.12))
		"factory":
			_truss(body, w, low, Color(0.17, 0.21, 0.24))
			for x: float in [-half + 0.2, half - 0.2]:
				_slab(body, Vector3(0.42, h + 0.04, 2.66), Vector3(x, 0, -0.4), _material(12, look.top, Color(0.13, 0.12, 0.15), Color(1, 0.7, 0.12), 0.4, h, 0.0))
			_lamp(body, Vector3(0, low - 0.3, 0.6), 0.12, Color(1, 0.85, 0.5))
		"space":
			_slab(body, Vector3(w * 0.8, 0.07, 0.1), Vector3(0, low + 0.09, 0.92), Fx.flat(Color(0.35, 0.85, 1), 0.7), false)
			for x: float in [-half * 0.6, half * 0.6]:
				_slab(body, Vector3(0.7, 0.35, 1.4), Vector3(x, low - 0.15, -0.5), Toon.make(Color(0.4, 0.42, 0.52)))
				if moving or type == "thin":
					var s := Sketch.new()
					s.tri(Vector2(-0.22, 0), Vector2(0.22, 0), Vector2(0, -0.9), Color(0.5, 0.85, 1, 0.75), Color(0.5, 0.85, 1, 0.75), Color(0.3, 0.6, 1, 0))
					var m := s.mesh()
					m.position = Vector3(x, low - 0.32, -0.4)
					body.add_child(m)
		"lava":
			for i in int(w / 0.9):
				var x := -half + 0.5 + i * 0.9
				var r := _rng.randf_range(0.3, 0.55)
				var c := Weapons.tube(body, 0.0, r * 1.5 * (1.4 - absf(x) / half), Color(0.2, 0.14, 0.17), Vector3(x, low - r * 0.4, -0.4), r)
				c.rotation_degrees = Vector3(0, 0, 0)
			if not opt.has("hp"):
				for x: float in [-half + 0.3, half - 0.3]:
					_bar(body, Vector3(x, 0, -1.8), Vector3(x, 30, -1.8), 0.1, Color(0.17, 0.12, 0.15))
		"ice":
			for i in int(w / 0.55):
				_icicle(body, Vector3(-half + 0.3 + i * 0.55, low, _rng.randf_range(-0.6, 0.85)), _rng.randf_range(0.18, 0.62))
			for i in int(w / 1.3):
				Weapons.ball(body, _rng.randf_range(0.2, 0.34), Color(0.95, 0.99, 1), Vector3(-half + 0.6 + i * 1.3, h * 0.5 - 0.03, -1.55), Vector3(1.7, 0.7, 1))
		"forest", "canyon":
			for x: float in [-half + 0.5, half - 0.5]:
				var log := Weapons.tube(body, 0.17, 2.8, Color(0.4, 0.26, 0.16), Vector3(x, low - 0.14, -0.4))
				log.rotation_degrees = Vector3(90, 0, 0)
				if not moving:
					_bar(body, Vector3(x, low - 0.1, -1.5), Vector3(x - signf(x) * 0.9, low - 1.0, -1.5), 0.13, Color(0.36, 0.23, 0.15))
			if arena.def.theme == "canyon":
				_garland(body, w, low, [Color(0.55, 0.4, 0.26)], 0.0)
		"candy":
			_garland(body, w, low, [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.4, 0.85, 0.6), Color(0.4, 0.6, 1)], 0.26)
			if type == "orbit":
				_slab(body, Vector3(w * 0.94, 0.5, 0.1), Vector3(0, h * 0.5 + 0.2, -1.65), Toon.make(Color(1, 0.5, 0.6)))
			elif not moving:
				for x: float in [-half * 0.75, half * 0.8]:
					_balloon(body, Vector3(x, h * 0.5, -1.7))
		"night":
			_slab(body, Vector3(w + 0.3, 0.12, 2.9), Vector3(0, h * 0.5 + 0.0, -0.45), Toon.make(Color(0.86, 0.64, 0.3)))
			for x: float in [-half, half]:
				_slab(body, Vector3(0.2, h + 0.1, 2.75), Vector3(x, -0.02, -0.4), Toon.make(Color(0.86, 0.64, 0.3)))
			if not moving:
				for x: float in [-half + 0.7, half - 0.7]:
					_bar(body, Vector3(x, low, -0.9), Vector3(x, low - 0.4, -0.9), 0.03, Color(0.15, 0.08, 0.1))
					Weapons.ball(body, 0.27, Color(0.95, 0.32, 0.2), Vector3(x, low - 0.7, -0.9), Vector3(1, 1.15, 1), 0.75)
					_lamp(body, Vector3(x, low - 0.7, -1.2), 0.16, Color(1, 0.62, 0.3))


func _truss(body: Node3D, w: float, low: float, color: Color) -> void:
	var d := 0.5
	_bar(body, Vector3(-w * 0.42, low - d, -0.9), Vector3(w * 0.42, low - d, -0.9), 0.1, color)
	var n := maxi(2, int(w / 1.1))
	for i in n:
		var x0 := lerpf(-w * 0.48, w * 0.48, float(i) / n)
		var x1 := lerpf(-w * 0.48, w * 0.48, float(i + 1) / n)
		var mid := clampf((x0 + x1) * 0.5, -w * 0.42, w * 0.42)
		_bar(body, Vector3(x0, low, -0.9), Vector3(mid, low - d, -0.9), 0.07, color)
		_bar(body, Vector3(mid, low - d, -0.9), Vector3(x1, low, -0.9), 0.07, color)


func _rail(body: Node3D, w: float, y: float, color: Color) -> void:
	_bar(body, Vector3(-w * 0.48, y + 0.95, -1.65), Vector3(w * 0.48, y + 0.95, -1.65), 0.07, color)
	_bar(body, Vector3(-w * 0.48, y + 0.5, -1.65), Vector3(w * 0.48, y + 0.5, -1.65), 0.05, color)
	var n := maxi(2, int(w / 1.6))
	for i in n + 1:
		var x := lerpf(-w * 0.48, w * 0.48, float(i) / n)
		_bar(body, Vector3(x, y, -1.65), Vector3(x, y + 0.95, -1.65), 0.07, color)


## A sagging string, with little flags if "flag" is above zero.
func _garland(body: Node3D, w: float, low: float, colors: Array, flag: float) -> void:
	var s := Sketch.new()
	var n := maxi(5, int(w / 0.5))
	var last := Vector2(-w * 0.48, 0)
	for i in n:
		var t := (i + 1.0) / n
		var p := Vector2(lerpf(-w * 0.48, w * 0.48, t), -0.55 * 4.0 * t * (1.0 - t))
		s.line(last, p, 0.045, Color(0.35, 0.25, 0.25))
		if flag > 0.0:
			s.tri(last, p, (last + p) * 0.5 - Vector2(0, flag * 1.5), colors[i % colors.size()], colors[i % colors.size()], colors[i % colors.size()])
		last = p
	var m := s.mesh()
	m.position = Vector3(0, low, 0.75)
	body.add_child(m)


func _balloon(platform: Node3D, at: Vector3) -> void:
	var body := _faded(platform)
	for i in 3:
		var tip := at + Vector3((i - 1) * 0.45, 1.5 + _rng.randf() * 0.5, -0.1 * i)
		_bar(body, at, tip, 0.025, Color(0.9, 0.9, 0.95))
		Weapons.ball(body, 0.27, [Color(1, 0.45, 0.55), Color(1, 0.85, 0.35), Color(0.5, 0.8, 1), Color(0.6, 0.9, 0.55)].pick_random(), tip, Vector3(1, 1.2, 1))


# ---- parts that move or break ----------------------------------------------

func pane(body: Node3D, h: float, what: String) -> ShaderMaterial:
	var mat: ShaderMaterial
	match what:
		"glass", "ice":
			mat = _clear(TINTS[what], 0.34 if what == "glass" else 0.62)
			_slab(body, Vector3(0.16 if what == "glass" else 0.4, h, 2.4), Vector3(0, 0, -0.3), mat, false)
			if what == "glass":
				for y: float in [-h * 0.5 + 0.05, h * 0.5 - 0.05]:
					_slab(body, Vector3(0.26, 0.1, 2.5), Vector3(0, y, -0.3), Toon.make(Color(0.3, 0.25, 0.36)))
		"paper":
			mat = _material(6, Color(0.98, 0.92, 0.78), Color(0.98, 0.92, 0.78), Color(0.98, 0.92, 0.78), 0.2, h, 0.0)
			_slab(body, Vector3(0.1, h, 2.3), Vector3(0, 0, -0.3), mat)
			var frame := Toon.make(Color(0.27, 0.12, 0.1))
			for z: float in [-1.45, 0.85]:
				_slab(body, Vector3(0.2, h, 0.12), Vector3(0, 0, z), frame)
			for i in 5:
				_slab(body, Vector3(0.18, 0.08, 2.3), Vector3(0, lerpf(-h, h, i / 4.0) * 0.49, -0.3), frame)
		"candy":
			mat = _material(1, Color(0.72, 0.42, 0.2), Color(0.98, 0.93, 0.88), Color(0.98, 0.95, 0.9), 0.5, h, 0.22)
			_slab(body, Vector3(0.5, h, 2.4), Vector3(0, 0, -0.3), mat)
		_:
			mat = _material(look.block, look.base.lightened(0.08), look.dark, look.top, 0.7, h, 0.1)
			_slab(body, Vector3(0.7, h, 2.2), Vector3(0, 0, -0.3), mat).rotation.z = 0.03
	return mat


func crate(b: Node3D) -> void:
	if arena.def.theme == "space" or arena.def.theme == "factory":
		var steel := Color(0.72, 0.75, 0.82) if arena.def.theme == "space" else Color(0.78, 0.5, 0.18)
		Weapons.box(b, Vector3(0.95, 0.95, 0.95), steel.darkened(0.25), Vector3.ZERO)
		for x: float in [-0.4, 0.4]:
			_slab(b, Vector3(0.16, 0.99, 0.99), Vector3(x, 0, 0), Toon.make(steel))
		_slab(b, Vector3(0.5, 0.1, 0.03), Vector3(0, 0.1, 0.49), Toon.make(steel.darkened(0.55)))
		_slab(b, Vector3(0.5, 0.1, 0.03), Vector3(0, -0.12, 0.49), Toon.make(steel.darkened(0.55)))
		return
	_slab(b, Vector3(0.9, 0.9, 0.9), Vector3.ZERO, _material(3, Color(0.66, 0.46, 0.27), Color(0.3, 0.18, 0.1), Color(0.75, 0.54, 0.32), 0.9, 1.6, 0.0))
	var edge := Toon.make(Color(0.52, 0.33, 0.17))
	for a: float in [0.0, 90.0]:
		for y: float in [-0.4, 0.4]:
			_slab(b, Vector3(0.97, 0.15, 0.06), Vector3(0, y, 0.45).rotated(Vector3.BACK, deg_to_rad(a)), edge).rotation_degrees.z = a
	_slab(b, Vector3(1.05, 0.13, 0.04), Vector3(0, 0, 0.45), edge).rotation_degrees.z = 45
	for x: float in [-0.4, 0.4]:
		for y: float in [-0.4, 0.4]:
			_slab(b, Vector3(0.06, 0.06, 0.04), Vector3(x, y, 0.49), Toon.make(Color(0.25, 0.22, 0.22)))


func barrel(b: Node3D) -> void:
	var red := Color(0.86, 0.17, 0.12)
	var c := CylinderMesh.new()
	c.top_radius = 0.39
	c.bottom_radius = 0.39
	c.height = 1.05
	c.radial_segments = 20
	c.material = Toon.make(red)
	var m := MeshInstance3D.new()
	m.mesh = c
	b.add_child(m)
	for y: float in [-0.5, -0.18, 0.18, 0.5]:
		var ring := CylinderMesh.new()
		ring.top_radius = 0.43
		ring.bottom_radius = 0.43
		ring.height = 0.07
		ring.radial_segments = 20
		ring.material = Toon.make(red.darkened(0.35))
		var r := MeshInstance3D.new()
		r.mesh = ring
		r.position.y = y
		b.add_child(r)
	# A flame in a yellow diamond.
	var s := Sketch.new()
	s.poly([Vector2(0, -0.26), Vector2(-0.26, 0), Vector2(0, 0.26), Vector2(0.26, 0)], Color(1, 0.82, 0.2))
	s.up()
	s.poly([Vector2(0, -0.13), Vector2(-0.1, -0.04), Vector2(-0.07, 0.08), Vector2(-0.02, 0.03), Vector2(0.02, 0.17), Vector2(0.1, -0.02)], Color(0.15, 0.08, 0.08))
	var mark := s.mesh()
	mark.position = Vector3(0, 0, 0.42)
	b.add_child(mark)


func plank(b: Node3D, w: float) -> void:
	_slab(b, Vector3(w * 0.88, 0.2, 2.4), Vector3(0, 0, -0.3), _material(3, Color(0.62, 0.42, 0.25), Color(0.26, 0.16, 0.1), Color(0.75, 0.53, 0.32), w, 0.2, 0.06))
	for z: float in [-1.4, 0.8]:
		_bar(b, Vector3(-w * 0.5, 0.04, z), Vector3(w * 0.5, 0.04, z), 0.08, Color(0.8, 0.66, 0.42))
	_bar(b, Vector3(0, 0, -1.45), Vector3(0, 0.95, -1.45), 0.06, Color(0.48, 0.31, 0.18))
	_bar(b, Vector3(-w * 0.52, 0.95, -1.45), Vector3(w * 0.52, 0.95, -1.45), 0.06, Color(0.8, 0.66, 0.42))


## A heavy thing on a chain. Its hook is the node, and "End" is where it hurts.
func pendulum(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(d.x, d.y, 0)
	add_child(n)
	var steel := Color(0.3, 0.3, 0.36)
	var end := Node3D.new()
	end.name = "End"
	end.position = Vector3(0, -d.length, 0)
	n.add_child(end)
	match d.kind:
		"log":
			for z: float in [-0.9, 0.7]:
				_bar(n, Vector3(0, 0, z), Vector3(0, -d.length + 0.4, z), 0.08, Color(0.75, 0.6, 0.38))
			var t := Weapons.tube(end, d.r * 0.8, 3.0, Color(0.5, 0.33, 0.2), Vector3(0, 0, -0.2))
			t.rotation_degrees = Vector3(90, 0, 0)
			for k in 3:
				var ring := Weapons.tube(end, d.r * (0.74 - k * 0.22), 0.04, [Color(0.85, 0.66, 0.42), Color(0.68, 0.48, 0.28), Color(0.85, 0.66, 0.42)][k], Vector3(0, 0, 1.31 + k * 0.02))
				ring.rotation_degrees = Vector3(90, 0, 0)
		"bell":
			_bar(n, Vector3.ZERO, Vector3(0, -d.length + 0.6, 0), 0.1, Color(0.5, 0.36, 0.2))
			var bronze := Color(0.62, 0.45, 0.2)
			# From the lip up: a flared mouth, straight sides and a round crown.
			_turned(end, [[0.0, -0.95], [0.86, -0.95], [1.0, -0.9], [0.86, -0.62], [0.76, -0.3], [0.7, 0.25], [0.62, 0.6], [0.42, 0.86], [0.0, 0.95]], d.r, bronze)
			_turned(end, [[0.0, -0.5], [0.85, -0.52], [0.84, -0.42], [0.0, -0.4]], d.r, bronze.darkened(0.35))
			_turned(end, [[0.0, 0.3], [0.73, 0.28], [0.71, 0.38], [0.0, 0.4]], d.r, bronze.darkened(0.35))
			Weapons.ball(end, d.r * 0.2, bronze.darkened(0.5), Vector3(0, -d.r * 1.0, 0))
			Weapons.ball(end, d.r * 0.16, bronze.darkened(0.2), Vector3(0, d.r * 1.02, 0))
		_:
			for i in int(d.length / 0.5):
				_slab(n, Vector3(0.22 if i % 2 else 0.1, 0.52, 0.1 if i % 2 else 0.22), Vector3(0, -i * 0.5, 0), Toon.make(steel), false)
			Weapons.ball(end, d.r, Color(0.23, 0.23, 0.28), Vector3.ZERO)
			Weapons.ball(end, d.r * 0.3, Color(0.5, 0.52, 0.58), Vector3(-0.35, 0.4, 0.75) * d.r)
	return n


## A shape turned on a lathe, from [radius, height] pairs listed upward.
func _turned(root: Node3D, line: Array, scale_by: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 24
	for i in line.size() - 1:
		for k in sides:
			var ring := []
			for q: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * q[1] / sides
				ring.append(Vector3(cos(a) * line[q[0]][0], line[q[0]][1], sin(a) * line[q[0]][0]) * scale_by)
			for n: int in [0, 1, 2, 0, 2, 3]:
				st.set_smooth_group(0)
				st.add_vertex(ring[n])
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Toon.make(color)
	root.add_child(m)


func press(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(d.x, d.y + d.height, 0)
	add_child(n)
	var w: float = d.w
	var steel := Color(0.4, 0.45, 0.5)
	_slab(n, Vector3(w, 0.75, 2.4), Vector3(0, 0.4, -0.3), _material(2, steel, Color(0.13, 0.16, 0.19), steel, w, 0.75, 0.0))
	_slab(n, Vector3(w + 0.04, 0.24, 2.44), Vector3(0, 0.14, -0.3), _material(12, steel, Color(0.13, 0.12, 0.15), Color(1, 0.7, 0.12), w, 0.24, 0.0))
	_slab(n, Vector3(0.5, 6.0, 0.5), Vector3(0, 3.7, -1.2), Toon.make(Color(0.68, 0.72, 0.76)), false)
	# The frame it slides in stays where it is.
	for x: float in [-w * 0.5 - 0.15, w * 0.5 + 0.15]:
		_slab(self, Vector3(0.2, d.height + 1.4, 0.3), Vector3(d.x + x, d.y + (d.height + 1.4) * 0.5, -1.75), Toon.make(Color(0.24, 0.29, 0.32)), false)
	_slab(self, Vector3(w + 0.9, 0.7, 0.6), Vector3(d.x, d.y + d.height + 1.5, -1.75), Toon.make(Color(0.28, 0.34, 0.37)), false)
	if d.has("off"):
		signal_lamp(self, Vector3(d.x, d.y + d.height + 1.5, -1.4), d.off)
	return n


func lever(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at + Vector3(0, 0, -0.35)
	add_child(n)
	Weapons.box(n, Vector3(0.62, 0.3, 0.5), Color(0.3, 0.3, 0.37), Vector3(0, 0.15, 0))
	Weapons.box(n, Vector3(0.5, 0.1, 0.52), Color(1, 0.75, 0.15), Vector3(0, 0.3, 0))
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position.y = 0.3
	n.add_child(arm)
	Weapons.box(arm, Vector3(0.11, 0.95, 0.11), Color(0.72, 0.74, 0.8), Vector3(0, 0.47, 0))
	var off := Weapons.ball(arm, 0.2, Color(1, 0.26, 0.2), Vector3(0, 1.0, 0), Vector3.ONE, 0.9)
	off.name = "Off"
	var on := Weapons.ball(arm, 0.2, Color(0.3, 1, 0.45), Vector3(0, 1.0, 0), Vector3.ONE, 0.9)
	on.name = "On"
	return n


func show_lever(n: Node3D, k: float, on: bool, left: float) -> void:
	var arm := n.get_node("Arm") as Node3D
	arm.rotation.z = lerpf(0.65, -0.65, k * k * (3.0 - 2.0 * k))
	# It winks faster as it runs out of time.
	var lit := on and (left <= 0.0 or left > 0.35 or fmod(_time, 0.3) < 0.18)
	(arm.get_node("On") as Node3D).visible = lit
	(arm.get_node("Off") as Node3D).visible = not lit


func rope(kind: String, length: float) -> Array[Node3D]:
	var links: Array[Node3D] = []
	var step := 0.36 if kind == "chain" else 0.62
	var n := int(ceilf(length / step))
	for i in n:
		var l := Node3D.new()
		add_child(l)
		match kind:
			"chain":
				_slab(l, Vector3(0.17 if i % 2 else 0.07, step * 1.15, 0.07 if i % 2 else 0.17), Vector3.ZERO, Toon.make(Color(0.5, 0.48, 0.54)), false)
			"hook":
				_slab(l, Vector3(0.075, step * 1.04, 0.075), Vector3.ZERO, Toon.make(Color(0.52, 0.53, 0.6)), false)
			"vine":
				_slab(l, Vector3(0.12, step * 1.06, 0.12), Vector3.ZERO, Toon.make(Color(0.33, 0.47, 0.2)), false)
				if i % 2:
					var leaf := Weapons.ball(l, 0.16, Color(0.4, 0.6, 0.25), Vector3(0.17 if i % 4 == 1 else -0.17, 0, 0.05), Vector3(1.5, 0.6, 0.5))
					leaf.rotation.z = 0.5 if i % 4 == 1 else -0.5
			_:
				_slab(l, Vector3(0.115, step * 1.06, 0.115), Vector3.ZERO, Toon.make(Color(0.82, 0.66, 0.42) if i % 2 else Color(0.72, 0.56, 0.34)), false)
		links.append(l)
	var last := links[-1]
	if kind == "hook":
		Weapons.box(last, Vector3(0.34, 0.4, 0.2), Color(1, 0.75, 0.15), Vector3(0, 0.05, 0))
		for i in 7:
			var a := deg_to_rad(80.0 - i * 40.0)
			var b := deg_to_rad(80.0 - (i + 1) * 40.0)
			_bar(last, Vector3(cos(a) * 0.24, sin(a) * 0.24 - 0.42, 0), Vector3(cos(b) * 0.24, sin(b) * 0.24 - 0.42, 0), 0.1, Color(0.68, 0.7, 0.76))
	elif kind != "vine":
		Weapons.ball(last, 0.15, Color(0.72, 0.56, 0.34) if kind == "rope" else Color(0.5, 0.48, 0.54), Vector3(0, -step * 0.4, 0))
	return links


func draw_rope(a: Arena, r: Dictionary) -> void:
	var links: Array = r.links
	var step: float = r.length / links.size()
	var last := a.rope_point(r, 0.0)
	for i in links.size():
		var p := a.rope_point(r, (i + 1) * step)
		var d := p - last
		(links[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x) + PI * 0.5), (p + last) * 0.5 + Vector3(0, 0, -0.1))
		last = p


## Posts and cables down to whatever is below, once everything is in place.
func finish() -> void:
	var post: Color = look.dark.lerp(theme.bottom, 0.34)
	if arena.def.theme in ["sunset", "day", "factory", "forest", "canyon", "night"]:
		for s in arena._all:
			if not s.thin or s.type not in ["thin", "belt"] or s.opt.has("by"):
				continue
			for side: float in [-1.0, 1.0]:
				var x: float = arena.center_x(s) + side * (s.w * 0.5 - 0.45)
				var top := arena.top_of(s) - 0.3
				var under := -INF
				for o in arena._all:
					if o != s and absf(arena.center_x(o) - x) < o.w * 0.5 and arena.top_of(o) < top - 0.5 and not o.type in ["move", "swing", "orbit"] and not o.opt.has("by"):
						under = maxf(under, arena.top_of(o))
				if under == -INF:
					continue
				var a := Vector3(x, under, -1.95)
				var b := Vector3(x, top, -1.95)
				if arena.def.theme in ["forest", "canyon", "night"]:
					_bar(self, a, b, 0.24, post)
				else:
					_bar(self, a - Vector3(0.18, 0, 0), b - Vector3(0.18, 0, 0), 0.08, post)
					_bar(self, a + Vector3(0.18, 0, 0), b + Vector3(0.18, 0, 0), 0.08, post)
					var n := maxi(1, int((top - under) / 0.6))
					for i in n:
						var y0 := lerpf(under, top, float(i) / n)
						var y1 := lerpf(under, top, float(i + 1) / n)
						var f := 0.18 if i % 2 else -0.18
						_bar(self, Vector3(x - f, y0, -1.95), Vector3(x + f, y1, -1.95), 0.05, post)
	# Wheels need spokes.
	for m in arena._movers:
		if m.type == "orbit" and not has_node("Wheel"):
			var s := Sketch.new()
			var r: float = m.opt.r
			for i in 24:
				var p := Vector2.from_angle(TAU * i / 24.0)
				var q := Vector2.from_angle(TAU * (i + 1) / 24.0)
				s.line(p * r, q * r, 0.2, _haze(Color(1, 0.55, 0.62), 0.6))
				s.line(p * (r - 0.7), q * (r - 0.7), 0.1, _haze(Color(1, 0.8, 0.5), 0.6))
				s.line(p * r, q * (r - 0.7), 0.07, _haze(Color(1, 0.7, 0.6), 0.6))
			for i in 8:
				s.line(Vector2.ZERO, Vector2.from_angle(TAU * i / 8.0) * r, 0.11, _haze(Color(0.98, 0.7, 0.66), 0.6))
			s.up()
			s.disc(Vector2.ZERO, 0.7, _haze(Color(1, 0.85, 0.4), 0.6))
			for i in 16:
				s.disc(Vector2.from_angle(TAU * i / 16.0) * r, 0.13, _haze(Color(1, 0.98, 0.7), 0.6))
			var w := s.mesh()
			w.name = "Wheel"
			w.position = Vector3(m.at.x, m.at.y, -2.4)
			add_child(w)
			_spin.append({"node": w, "rate": TAU / m.opt.period, "true": true})
			for x: float in [-2.6, 2.6]:
				_bar(self, Vector3(m.at.x + x, -1.2, -2.6), Vector3(m.at.x, m.at.y, -2.6), 0.26, _haze(Color(0.86, 0.5, 0.75), 0.5))


	_merge_all()
	for body in _backed:
		_set_back(body)


# ---- fewer things to draw --------------------------------------------------

static var _merged: StandardMaterial3D


## Melts the small still parts of each platform and crate into one mesh, because
## every separate part costs the graphics card a call of its own.
func _merge_all() -> void:
	var keep := {}
	for b in _blink:
		keep[b.node] = true
	for p in _signals:
		keep[p[true]] = true
		keep[p[false]] = true
	for s in arena._all:
		_merge(s.body, s.body.find_children("*", "MeshInstance3D", true, false), keep)
	for part in arena.parts:
		if part.wall:
			_merge(part.body, part.body.find_children("*", "MeshInstance3D", true, false), keep)
	for b in arena.loose:
		_merge(b, b.find_children("*", "MeshInstance3D", true, false), keep)
	_merge(self, get_children(), keep)


func _merge(root: Node3D, among: Array, keep: Dictionary) -> void:
	if not _merged:
		_merged = Toon.make(Color.WHITE).duplicate()
		_merged.vertex_color_use_as_albedo = true
		_merged.vertex_color_is_srgb = true
	var heaps := {}
	for m: Node in among:
		if not m is MeshInstance3D or keep.has(m) or not m.mesh or m.mesh.get_surface_count() != 1:
			continue
		var mat: Material = m.material_override if m.material_override else m.mesh.surface_get_material(0)
		if not mat is StandardMaterial3D or mat.emission_enabled or mat.vertex_color_use_as_albedo or mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not heaps.has(m.cast_shadow):
			heaps[m.cast_shadow] = []
		heaps[m.cast_shadow].append([m, mat.albedo_color])
	for shadow: int in heaps:
		if heaps[shadow].size() < 2:
			continue
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var index := PackedInt32Array()
		for pair: Array in heaps[shadow]:
			var m: MeshInstance3D = pair[0]
			var at := m.transform
			var up := m.get_parent()
			var faded := false
			while up != root:
				faded = faded or up.has_meta("faded")
				at = (up as Node3D).transform * at
				up = up.get_parent()
			var from := m.mesh.surface_get_arrays(0)
			var first := verts.size()
			verts.append_array(at * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			norms.append_array(Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (from[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var color: Color = pair[1]
			if faded:
				color = _haze(color, FADE)
			var tint := PackedColorArray()
			tint.resize(verts.size() - first)
			tint.fill(color)
			cols.append_array(tint)
			if from[Mesh.ARRAY_INDEX]:
				for i: int in from[Mesh.ARRAY_INDEX]:
					index.append(first + i)
			else:
				for i in verts.size() - first:
					index.append(first + i)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _merged)
		var whole := MeshInstance3D.new()
		whole.mesh = mesh
		whole.cast_shadow = shadow
		for pair: Array in heaps[shadow]:
			if pair[0].get_child_count() == 0:
				pair[0].free()
			else:
				pair[0].mesh = null
		root.add_child(whole)


# ---- the world behind ------------------------------------------------------

func _sky() -> void:
	var sky := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(230, 115)
	var sh := Shader.new()
	sh.code = Arena.SKY_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("top", theme.top)
	sm.set_shader_parameter("bottom", theme.bottom)
	sm.set_shader_parameter("sun", theme.sun)
	quad.material = sm
	sky.mesh = quad
	sky.position = Vector3(0, 2, -75)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_back.add_child(sky)


## Air between the fight and the world behind it. It has the colours of the sky,
## so the scenery sinks into it and leaves the eye on the fighters.
func _mist() -> void:
	var s := Sketch.new()
	var low: Color = theme.bottom
	s.rect(-90, 25, 180, 30, Color(theme.top, VEIL))
	s.rect(-90, -7, 180, 32, Color(theme.top, VEIL), Color(low, VEIL))
	s.rect(-90, -10, 180, 3, Color(low, VEIL), low)
	s.rect(-90, -40, 180, 30, low)
	_put(s, -12)


## The further away, the closer to the colour of the sky.
func _haze(c: Color, far: float) -> Color:
	var h: Color = (theme.bottom as Color).lerp(theme.top, 0.25)
	return Color(c.lerp(h, far), c.a)


func _put(s: Sketch, z: float, at := Vector2.ZERO) -> MeshInstance3D:
	var m := s.mesh()
	m.position = Vector3(at.x, at.y, z)
	_back.add_child(m)
	return m


func _drifting(s: Sketch, z: float, at: Vector2, speed: float, wide := 65.0) -> void:
	_drift.append({"node": _put(s, z, at), "speed": speed, "wide": wide})


func _clouds(count: int, z: float, y0: float, y1: float, size: float, color: Color) -> void:
	for i in count:
		var s := Sketch.new()
		s.cloud(Vector2.ZERO, _rng.randf_range(0.6, 1.3) * size, color, _rng)
		_drifting(s, z - i * 0.3, Vector2(_rng.randf_range(-60, 60), _rng.randf_range(y0, y1)), _rng.randf_range(0.2, 0.7))


func _ridge(s: Sketch, x0: float, x1: float, y: float, rough: float, step: float, top: Color, low: Color, floor_y := -30.0, snow := Color(0, 0, 0, 0)) -> void:
	var x := x0
	var h := y
	while x < x1:
		var peak := Vector2(x + step * _rng.randf_range(0.35, 0.65), y + _rng.randf_range(0.25, 1.0) * rough)
		var next := Vector2(x + step, y + _rng.randf_range(-0.25, 0.15) * rough)
		var a := Vector2(x, h)
		s.poly([Vector2(x, floor_y), a, peak, next, Vector2(next.x, floor_y)], top, low)
		# The side away from the sun.
		s.tri(peak, next, Vector2(peak.x + (next.x - peak.x) * 0.25, (peak.y + next.y) * 0.5 - rough * 0.35), top.darkened(0.14), top.darkened(0.14), top.lerp(low, 0.5))
		if snow.a > 0.0:
			var k := 0.36
			var l := peak.lerp(a, k)
			var r := peak.lerp(next, k)
			s.poly([peak, r, r.lerp(l, 0.25) - Vector2(0, rough * 0.07), r.lerp(l, 0.45) + Vector2(0, rough * 0.04), r.lerp(l, 0.7) - Vector2(0, rough * 0.09), l], snow)
		x += step
		h = next.y


func _tower_block(s: Sketch, x: float, w: float, h: float, wall: Color, lit: Color, chance: float, ground := -26.0) -> void:
	s.rect(x, ground, w, h - ground, wall, wall.darkened(0.25))
	s.rect(x + w * 0.82, ground, w * 0.18, h - ground, wall.darkened(0.16))
	var cols := int(w / 1.25)
	var gap := w / cols
	var style := _rng.randi() % 3
	for iy in int((h + 8.0) / 1.7):
		for ix in cols:
			if _rng.randf() < chance:
				var glow := lit.lerp(wall, _rng.randf() * 0.5)
				s.rect(x + (ix + 0.24) * gap, h - 1.8 - iy * 1.7, gap * (0.52 if style else 0.75), 0.95 if style else 0.6, glow)
			else:
				s.rect(x + (ix + 0.24) * gap, h - 1.8 - iy * 1.7, gap * (0.52 if style else 0.75), 0.95 if style else 0.6, wall.darkened(0.2))
	match _rng.randi() % 5:
		0:
			s.rect(x + w * 0.25, h, w * 0.5, 1.4, wall.darkened(0.08))
			s.line(Vector2(x + w * 0.5, h + 1.4), Vector2(x + w * 0.5, h + 5.0), 0.16, wall.darkened(0.1), 0.05)
		1:
			# Water tank.
			s.rect(x + w * 0.3, h + 1.1, 2.0, 1.8, wall.darkened(0.12))
			s.tri(Vector2(x + w * 0.3 - 0.2, h + 2.9), Vector2(x + w * 0.3 + 1.0, h + 3.8), Vector2(x + w * 0.3 + 2.2, h + 2.9), wall.darkened(0.2), wall.darkened(0.2), wall.darkened(0.2))
			for k in 3:
				s.line(Vector2(x + w * 0.3 + 0.1 + k * 0.9, h), Vector2(x + w * 0.3 + 0.1 + k * 0.9, h + 1.2), 0.12, wall.darkened(0.2))
		2:
			s.rect(x + w * 0.1, h, w * 0.35, 0.8, wall.darkened(0.1))
			s.rect(x + w * 0.6, h, w * 0.2, 1.2, wall.darkened(0.14))
		3:
			s.tri(Vector2(x, h), Vector2(x + w * 0.5, h + w * 0.45), Vector2(x + w, h), wall, wall.lightened(0.05), wall.darkened(0.16))


func _skyline(z: float, span: float, low: float, high: float, wide: float, wall: Color, lit: Color, chance: float) -> void:
	var s := Sketch.new()
	var x := -span
	while x < span:
		var w := _rng.randf_range(0.7, 1.35) * wide
		_tower_block(s, x, w, _rng.randf_range(low, high), wall.lightened(_rng.randf_range(-0.04, 0.05)), lit, chance)
		x += w + _rng.randf_range(-0.25, 0.02) * wide
		s._z += 0.02
		if s._z > 0.4:
			s._z = 0.0
	_put(s, z)


func _far_sunset() -> void:
	var s := Sketch.new()
	s.disc(Vector2(14, 6), 30.0, Color(1, 0.75, 0.45, 0.5), Color(1, 0.6, 0.4, 0.0), 40)
	s.up()
	s.disc(Vector2(14, 6), 9.0, Color(1, 0.9, 0.62), Color(1, 0.74, 0.45), 48)
	_put(s, -72)
	_clouds(9, -68, 4, 26, 9.0, Color(1, 0.7, 0.62, 0.5))
	_skyline(-54, 58, 2, 17, 6.0, _haze(Color(0.45, 0.22, 0.42), 0.62), Color(1, 0.85, 0.6), 0.2)
	_skyline(-38, 48, -4, 13, 6.5, _haze(Color(0.33, 0.17, 0.38), 0.36), Color(1, 0.8, 0.5), 0.28)
	_skyline(-24, 38, -12, 3, 7.0, _haze(Color(0.24, 0.12, 0.31), 0.14), Color(1, 0.76, 0.42), 0.3)
	# An airship on its rounds.
	var b := Sketch.new()
	var skin := _haze(Color(0.85, 0.4, 0.5), 0.25)
	b.disc(Vector2.ZERO, 5.0, skin.lightened(0.15), skin, 30, 0.34)
	b.up()
	b.disc(Vector2(0, -0.25), 4.4, skin.darkened(0.1), skin.darkened(0.12), 30, 0.12)
	b.tri(Vector2(-4.0, 0), Vector2(-6.0, 1.7), Vector2(-5.4, 0), skin.darkened(0.2), skin.darkened(0.2), skin.darkened(0.2))
	b.tri(Vector2(-4.0, 0), Vector2(-6.0, -1.7), Vector2(-5.4, 0), skin.darkened(0.2), skin.darkened(0.2), skin.darkened(0.2))
	b.rect(-1.0, -2.3, 2.0, 0.7, skin.darkened(0.45))
	for i in 3:
		b.rect(-0.8 + i * 0.6, -2.1, 0.35, 0.3, Color(1, 0.88, 0.6))
	_drifting(b, -46, Vector2(-20, 17), 0.9)


func _far_day() -> void:
	var s := Sketch.new()
	s.disc(Vector2(-26, 24), 22.0, Color(1, 1, 0.85, 0.7), Color(1, 1, 0.9, 0.0), 40)
	s.up()
	s.disc(Vector2(-26, 24), 4.0, Color(1, 1, 0.92))
	_put(s, -72)
	_clouds(10, -66, 4, 28, 10.0, Color(1, 1, 1, 0.75))
	_skyline(-56, 60, 0, 15, 6.5, _haze(Color(0.66, 0.72, 0.84), 0.45), Color(1, 0.99, 0.94), 0.5)
	# Half-built floors behind, with the cranes that are building them.
	var frame := _haze(Color(0.62, 0.56, 0.54), 0.42)
	var f := Sketch.new()
	for b: Array in [[-34, 15.0, 11.0], [-12, 9.0, 13.0], [15, 13.0, 12.0], [34, 7.0, 10.0]]:
		var x: float = b[0]
		var h: float = b[1]
		var w: float = b[2]
		var y := -22.0
		while y < h:
			f.rect(x - w * 0.5, y, w, 0.5, frame.lightened(0.08))
			for k in 5:
				f.rect(x - w * 0.5 + k * (w - 0.4) / 4.0, y + 0.5, 0.4, 2.7, frame.darkened(0.05))
			if _rng.randf() < 0.45:
				f.rect(x - w * 0.5 + (_rng.randi() % 4) * w / 4.0, y + 0.5, w / 4.0, 2.7, _haze(Color(0.72, 0.45, 0.36), 0.4))
			y += 3.2
		for k in 5:
			f.rect(x - w * 0.5 + k * (w - 0.4) / 4.0 + 0.1, y, 0.12, _rng.randf_range(0.6, 1.6), frame.darkened(0.15))
	_put(f, -40)
	var yellow := _haze(Color(0.95, 0.66, 0.16), 0.3)
	for c: Array in [[-23.0, 19.0, 1.0], [25.0, 16.0, -1.0]]:
		var k := Sketch.new()
		var at := Vector2(c[0], c[1])
		k.lattice(Vector2(at.x, -22), at, 1.3, 0.16, yellow.darkened(0.1))
		k.lattice(at + Vector2(-c[2] * 7.0, 0.6), at + Vector2(c[2] * 20.0, 0.6), 1.1, 0.15, yellow)
		k.line(at + Vector2(0, 5), at + Vector2(c[2] * 16.0, 1.1), 0.1, yellow.darkened(0.3))
		k.line(at + Vector2(0, 5), at + Vector2(-c[2] * 6.0, 1.1), 0.1, yellow.darkened(0.3))
		k.lattice(at, at + Vector2(0, 5), 0.8, 0.14, yellow)
		k.rect(at.x - c[2] * 7.0 - 1.0, at.y - 1.3, 2.2, 1.6, _haze(Color(0.45, 0.45, 0.5), 0.3))
		k.rect(at.x + 0.7 * c[2] - 0.7, at.y - 1.4, 1.5, 1.5, _haze(Color(0.9, 0.95, 1), 0.2))
		_put(k, -32)
		var load := Sketch.new()
		load.line(Vector2(0, 0), Vector2(0, -7), 0.1, yellow.darkened(0.45))
		load.rect(-1.8, -7.8, 3.6, 0.5, _haze(Color(0.85, 0.4, 0.25), 0.3))
		load.line(Vector2(-1.7, -7.3), Vector2(0, -6), 0.07, yellow.darkened(0.45))
		load.line(Vector2(1.7, -7.3), Vector2(0, -6), 0.07, yellow.darkened(0.45))
		_drift.append({"node": _put(load, -31.6, at + Vector2(c[2] * 11.0, 0.4)), "sway": 4.5, "x": at.x + c[2] * 11.0, "rate": 0.28})
	_birds(6, Color(0.35, 0.42, 0.55))


func _birds(count: int, color: Color) -> void:
	for i in count:
		var s := Sketch.new()
		s.line(Vector2(-0.7, 0.28), Vector2.ZERO, 0.1, color, 0.14)
		s.line(Vector2.ZERO, Vector2(0.7, 0.28), 0.14, color, 0.06)
		_drifting(s, -34 - i, Vector2(_rng.randf_range(-40, 40), _rng.randf_range(12, 22)), _rng.randf_range(1.6, 2.6), 48.0)
		_drift[-1].flap = _rng.randf() * TAU


func _far_canyon() -> void:
	var s := Sketch.new()
	s.disc(Vector2(-17, 13), 26.0, Color(1, 0.9, 0.6, 0.55), Color(1, 0.75, 0.5, 0.0), 40)
	s.up()
	s.disc(Vector2(-17, 13), 5.0, Color(1, 0.97, 0.82))
	_put(s, -72)
	_clouds(7, -68, 12, 28, 9.0, Color(1, 0.86, 0.8, 0.55))
	for layer: Array in [[-58, 0.62, 62.0, 13.0], [-42, 0.4, 50.0, 9.0], [-26, 0.16, 36.0, 1.0]]:
		var m := Sketch.new()
		var rock := _haze(Color(0.5, 0.28, 0.42), layer[1] * 0.85)
		var span: float = layer[2]
		var x := -span
		while x < span:
			var w := _rng.randf_range(8, 17)
			var h: float = layer[3] + _rng.randf_range(-8, 4)
			# A mesa: a flat top, steep walls and a skirt of rubble.
			var foot := h * 0.5 - 6.0
			var wall := func(y: float, right: bool) -> float:
				var out := clampf((h - y) / (h - foot), 0.0, 1.0)
				return x + w * (lerpf(0.88, 0.97, out) if right else lerpf(0.12, 0.04, out))
			m.poly([Vector2(x + w * 0.12, h), Vector2(x + w * 0.88, h), Vector2(x + w * 0.97, foot), Vector2(x + w + 2.0, -30), Vector2(x - 2.0, -30), Vector2(x + w * 0.04, foot)], rock.lightened(0.1), rock.darkened(0.2))
			var y := h - 0.9
			for k in 5:
				# Layers of stone, from wall to wall.
				var thick := _rng.randf_range(0.35, 1.0)
				if y - thick < foot:
					break
				var tone := rock.darkened(0.08) if k % 2 else rock.lightened(0.16)
				m.poly([Vector2(wall.call(y, false), y), Vector2(wall.call(y, true), y), Vector2(wall.call(y - thick, true), y - thick), Vector2(wall.call(y - thick, false), y - thick)], tone)
				y -= thick + _rng.randf_range(0.8, 1.8)
			# The side in the shade, with a ragged edge.
			var edge := x + w * _rng.randf_range(0.62, 0.72)
			m.poly([Vector2(wall.call(foot, true), foot), Vector2(edge - w * 0.04, foot), Vector2(edge + w * 0.05, lerpf(foot, h, 0.35)), Vector2(edge - w * 0.02, lerpf(foot, h, 0.7)), Vector2(edge + w * 0.03, h), Vector2(x + w * 0.88, h)], Color(rock.darkened(0.3), 0.55))
			x += w * _rng.randf_range(0.9, 1.5)
			m._z += 0.02
		m.rect(-66, -34, 132, 34.0 + layer[3] * 0.5 - 11.0, _haze(Color(0.5, 0.28, 0.42), layer[1] * 0.85).darkened(0.12))
		_put(m, layer[0])
	_birds(7, Color(0.4, 0.2, 0.25))


func _far_lava() -> void:
	var glow := Color(1, 0.45, 0.12)
	var s := Sketch.new()
	s.disc(Vector2(0, -8), 44.0, Color(1, 0.35, 0.12, 0.55), Color(0.8, 0.2, 0.1, 0.0), 40)
	_put(s, -73)
	_clouds(8, -69, 12, 28, 11.0, Color(0.3, 0.1, 0.12, 0.6))
	# The volcano, still at it.
	var v := Sketch.new()
	var rock := _haze(Color(0.2, 0.07, 0.1), 0.42)
	v.poly([Vector2(-34, -30), Vector2(-6.5, 13), Vector2(-3.4, 13.8), Vector2(0, 12.6), Vector2(3.6, 13.6), Vector2(6, 13), Vector2(38, -30)], rock.lightened(0.08), rock.darkened(0.15))
	v.up()
	for p: Array in [[-2.0, -7.0], [1.0, 3.0], [3.4, 13.0]]:
		var a := Vector2(p[0], 12.7)
		var last := a
		for i in 8:
			var q := a + Vector2((p[1] - p[0]) * (i + 1) / 8.0 + _rng.randf_range(-0.7, 0.7), -(i + 1) * 3.4)
			v.line(last, q, 0.7 + i * 0.12, glow.lerp(Color(1, 0.8, 0.3), 0.4 - i * 0.05), 0.8 + i * 0.12)
			last = q
	v.disc(Vector2(0, 14), 7.0, Color(1, 0.6, 0.2, 0.6), Color(1, 0.4, 0.1, 0.0))
	_put(v, -62)
	for layer: Array in [[-44, 0.3, 50.0, -3.0, 13.0], [-26, 0.1, 38.0, -11.0, 11.0]]:
		var r := Sketch.new()
		_ridge(r, -layer[2], layer[2], layer[3], layer[4], 7.0, _haze(Color(0.2, 0.08, 0.12), layer[1]), _haze(Color(0.45, 0.12, 0.08), layer[1]))
		r.up()
		for i in 7:
			# Falls of lava between the crags.
			var x := _rng.randf_range(-layer[2], layer[2]) * 0.9
			var y: float = layer[3] + _rng.randf_range(-3, 1)
			var w := _rng.randf_range(0.5, 0.9)
			var bed := _haze(Color(0.12, 0.05, 0.08), layer[1])
			r.poly([Vector2(x - 2.6, -30), Vector2(x - 1.5, y), Vector2(x - w, y + 1.6), Vector2(x + w, y + 1.3), Vector2(x + 1.7, y - 0.6), Vector2(x + 2.8, -30)], bed.lightened(0.06), bed)
			var left := []
			for k in 9:
				var fy := y + 1.1 - k * 3.4
				left.append([x + sin(k * 1.3 + x) * 0.22, fy, w * (0.55 + k * 0.07)])
			for k in 8:
				var a: Array = left[k]
				var b: Array = left[k + 1]
				r.poly([Vector2(a[0] - a[2], a[1]), Vector2(a[0] + a[2], a[1]), Vector2(b[0] + b[2], b[1]), Vector2(b[0] - b[2], b[1])], glow.darkened(0.12))
				r.poly([Vector2(a[0] - a[2] * 0.4, a[1]), Vector2(a[0] + a[2] * 0.4, a[1]), Vector2(b[0] + b[2] * 0.35, b[1]), Vector2(b[0] - b[2] * 0.35, b[1])], Color(1, 0.72, 0.3))
			r.disc(Vector2(x, y - 3), 4.0, Color(1, 0.4, 0.1, 0.2), Color(1, 0.4, 0.1, 0.0))
		_put(r, layer[0])
	# Teeth hanging from the roof of the cave.
	var t := Sketch.new()
	var tooth := _haze(Color(0.12, 0.05, 0.09), 0.05)
	var x := -38.0
	while x < 38.0:
		var w := _rng.randf_range(1.6, 4.0)
		t.tri(Vector2(x, 44), Vector2(x + w, 44), Vector2(x + w * 0.5, 23.5 - _rng.randf() * 5.0 - absf(x) * 0.12), tooth, tooth, tooth.lightened(0.12))
		x += w * 0.7
	_put(t, -22)


func _pine(s: Sketch, at: Vector2, h: float, c: Color, snow := Color(0, 0, 0, 0)) -> void:
	s.rect(at.x - h * 0.03, at.y, h * 0.06, h * 0.2, c.darkened(0.4))
	for i in 4:
		var y := at.y + h * (0.14 + i * 0.2)
		var w := h * (0.27 - i * 0.05)
		var tone := c.lightened(i * 0.035)
		s.tri(Vector2(at.x - w, y), Vector2(at.x, y + h * 0.31), Vector2(at.x + w, y), tone.darkened(0.12), tone, tone.darkened(0.22))
		if snow.a > 0.0:
			s.tri(Vector2(at.x - w * 0.45, y + h * 0.17), Vector2(at.x, y + h * 0.31), Vector2(at.x + w * 0.4, y + h * 0.18), snow, snow, snow)


func _far_ice() -> void:
	var s := Sketch.new()
	s.disc(Vector2(18, 20), 24.0, Color(1, 1, 0.95, 0.7), Color(1, 1, 1, 0.0), 40)
	s.up()
	s.disc(Vector2(18, 20), 3.6, Color(1, 1, 0.98))
	_put(s, -72)
	_clouds(8, -68, 6, 28, 9.0, Color(1, 1, 1, 0.6))
	var snow := Color(0.97, 0.99, 1)
	for layer: Array in [[-60, 0.6, 64.0, -2.0, 22.0, 17.0], [-46, 0.35, 54.0, -7.0, 17.0, 13.0]]:
		var r := Sketch.new()
		_ridge(r, -layer[2], layer[2], layer[3], layer[4], layer[5], _haze(Color(0.5, 0.44, 0.64), layer[1]), _haze(Color(0.8, 0.7, 0.8), layer[1]), -32.0, _haze(snow, layer[1] * 0.3))
		_put(r, layer[0])
	var hill := Sketch.new()
	hill.poly([Vector2(-50, -30), Vector2(-50, -4), Vector2(-26, -1.5), Vector2(-4, -7), Vector2(16, -3), Vector2(34, 0.5), Vector2(50, -3), Vector2(50, -30)], _haze(Color(0.98, 0.94, 0.97), 0.12), _haze(Color(0.8, 0.74, 0.86), 0.12))
	hill.up()
	for i in 26:
		var x := _rng.randf_range(-44, 44)
		_pine(hill, Vector2(x, _rng.randf_range(-10, -4)), _rng.randf_range(3.5, 6.5), _haze(Color(0.2, 0.42, 0.45), 0.3), _haze(snow, 0.1))
	hill.up()
	for x: float in [-27.0, 24.0]:
		# A cabin with somebody home.
		var log := _haze(Color(0.5, 0.32, 0.25), 0.2)
		hill.rect(x, -5, 5.0, 2.6, log, log.darkened(0.2))
		hill.tri(Vector2(x - 0.7, -2.5), Vector2(x + 2.5, 0.2), Vector2(x + 5.7, -2.5), snow, snow, snow.darkened(0.08))
		hill.rect(x + 0.8, -4.0, 1.1, 1.0, Color(1, 0.82, 0.45))
		hill.rect(x + 3.0, -4.0, 1.1, 1.0, Color(1, 0.82, 0.45))
		hill.rect(x + 3.7, -1.6, 0.6, 1.8, log.darkened(0.3))
	_put(hill, -34)
	# A cable car.
	var c := Sketch.new()
	var steel := _haze(Color(0.25, 0.32, 0.42), 0.25)
	c.line(Vector2(-60, 9), Vector2(60, 17), 0.1, steel)
	for x: float in [-30.0, 27.0]:
		c.lattice(Vector2(x, -20), Vector2(x, 13.0 + x * 0.067), 1.0, 0.14, steel)
	_put(c, -38)
	for i in 3:
		var car := Sketch.new()
		var red := _haze(Color(0.85, 0.25, 0.22), 0.2)
		car.line(Vector2(0, 0), Vector2(0, -1.4), 0.12, steel)
		car.rect(-1.2, -3.2, 2.4, 1.8, red, red.darkened(0.2))
		car.rect(-1.0, -2.4, 0.9, 0.75, Color(0.85, 0.95, 1))
		car.rect(0.1, -2.4, 0.9, 0.75, Color(0.85, 0.95, 1))
		_drift.append({"node": _put(car, -37.5, Vector2(-40 + i * 28, 13)), "speed": 1.1, "wide": 55.0, "slope": 0.0667, "y": 13.0})


func _far_forest() -> void:
	var s := Sketch.new()
	s.disc(Vector2(-14, 20), 30.0, Color(1, 1, 0.8, 0.75), Color(1, 1, 0.8, 0.0), 40)
	_put(s, -72)
	_clouds(6, -69, 14, 28, 9.0, Color(1, 1, 1, 0.6))
	var hills := Sketch.new()
	_ridge(hills, -62, 62, -1, 15, 19, _haze(Color(0.32, 0.55, 0.5), 0.55), _haze(Color(0.5, 0.7, 0.55), 0.55))
	_put(hills, -60)
	for layer: Array in [[-50, 0.5, 58.0, 9.0, 34], [-38, 0.3, 48.0, 13.0, 26], [-25, 0.1, 40.0, 13.0, 19]]:
		var t := Sketch.new()
		for i in int(layer[4]):
			var x: float = lerpf(-layer[2], layer[2], (i + _rng.randf()) / layer[4])
			_pine(t, Vector2(x, -14.0 + layer[0] * -0.12), layer[3] * _rng.randf_range(0.75, 1.35), _haze(Color(0.13, 0.36, 0.27), layer[1]))
			t._z += 0.015
		t.rect(-60, -34, 120, 24.0 + layer[0] * -0.1, _haze(Color(0.16, 0.36, 0.25), layer[1]))
		_put(t, layer[0])
	# The mill itself, with its water wheel turning.
	var m := Sketch.new()
	var wood := _haze(Color(0.45, 0.28, 0.19), 0.16)
	m.rect(12, -14, 15, 15, wood, wood.darkened(0.25))
	for i in 10:
		m.rect(12 + i * 1.5, -14, 0.09, 15, wood.darkened(0.25))
	m.up()
	m.poly([Vector2(10.6, 0.8), Vector2(19.5, 7.5), Vector2(28.4, 0.8)], _haze(Color(0.62, 0.28, 0.22), 0.15), _haze(Color(0.45, 0.2, 0.18), 0.15))
	m.up()
	m.rect(17.7, -4.4, 3.6, 3.6, Color(1, 0.86, 0.5))
	m.rect(19.4, -4.4, 0.2, 3.6, wood.darkened(0.4))
	m.rect(17.7, -2.7, 3.6, 0.2, wood.darkened(0.4))
	_put(m, -23)
	var w := Sketch.new()
	for i in 16:
		var p := Vector2.from_angle(TAU * i / 16.0)
		w.line(p * 5.0, Vector2.from_angle(TAU * (i + 1) / 16.0) * 5.0, 0.4, wood.darkened(0.3))
		w.line(p * 4.0, p * 5.9, 0.9, wood.darkened(0.15))
	for i in 8:
		w.line(Vector2.ZERO, Vector2.from_angle(TAU * i / 8.0) * 5.0, 0.3, wood.darkened(0.35))
	w.disc(Vector2.ZERO, 0.8, wood.darkened(0.45))
	_spin.append({"node": _put(w, -22.5, Vector2(10.0, -1.5)), "rate": -0.5})
	# Slanting light.
	var l := Sketch.new()
	for i in 5:
		var x := -26.0 + i * 11.0
		l.poly([Vector2(x, 34), Vector2(x + 4, 34), Vector2(x + 13, -16), Vector2(x + 5, -16)], Color(1, 1, 0.75, 0.16), Color(1, 1, 0.75, 0.0))
	_put(l, -20)
	_birds(4, Color(0.2, 0.35, 0.33))


func _far_candy() -> void:
	var s := Sketch.new()
	var bow := [Color(1, 0.5, 0.55), Color(1, 0.72, 0.45), Color(1, 0.92, 0.55), Color(0.6, 0.9, 0.65), Color(0.55, 0.75, 1), Color(0.75, 0.6, 1)]
	for i in 6:
		for k in 40:
			var a := Vector2.from_angle(PI * k / 40.0)
			var b := Vector2.from_angle(PI * (k + 1) / 40.0)
			var r0 := 38.0 - i * 1.5
			s.tri(a * r0, b * r0, a * (r0 - 1.5), Color(bow[i], 0.5), Color(bow[i], 0.5), Color(bow[i], 0.5))
			s.tri(b * r0, b * (r0 - 1.5), a * (r0 - 1.5), Color(bow[i], 0.5), Color(bow[i], 0.5), Color(bow[i], 0.5))
	_put(s, -72, Vector2(4, -10))
	_clouds(11, -66, -2, 28, 9.0, Color(1, 0.97, 1, 0.8))
	for layer: Array in [[-50, 0.45, 50.0, 6.0], [-34, 0.2, 42.0, -5.0]]:
		var c := Sketch.new()
		var x: float = -layer[2]
		while x < layer[2]:
			var w := _rng.randf_range(4.0, 6.0)
			var h: float = layer[3] + _rng.randf_range(-5, 5)
			var wall := _haze([Color(1, 0.62, 0.76), Color(0.72, 0.66, 1), Color(0.62, 0.84, 1)][_rng.randi() % 3], layer[1])
			c.rect(x, -30, w, h + 30, wall, wall.darkened(0.14))
			c.rect(x + w * 0.78, -30, w * 0.22, h + 30, wall.darkened(0.09))
			for k in 4:
				c.rect(x - 0.3 + k * (w + 0.6) / 4.0, h, (w + 0.6) / 7.0, 0.9, wall.lightened(0.12))
			c.rect(x - 0.3, h - 0.5, w + 0.6, 0.55, wall.lightened(0.12))
			c.poly([Vector2(x + w * 0.35, h - 5), Vector2(x + w * 0.35, h - 3.2), Vector2(x + w * 0.5, h - 2.4), Vector2(x + w * 0.65, h - 3.2), Vector2(x + w * 0.65, h - 5)], wall.darkened(0.3))
			if _rng.randf() < 0.55:
				var roof := _haze([Color(1, 0.45, 0.5), Color(0.45, 0.55, 1), Color(1, 0.75, 0.3)][_rng.randi() % 3], layer[1])
				c.tri(Vector2(x - 0.6, h + 0.8), Vector2(x + w * 0.5, h + 7), Vector2(x + w + 0.6, h + 0.8), roof, roof.lightened(0.12), roof.darkened(0.14))
				c.line(Vector2(x + w * 0.5, h + 7), Vector2(x + w * 0.5, h + 9), 0.1, wall.darkened(0.4))
				c.tri(Vector2(x + w * 0.5, h + 9), Vector2(x + w * 0.5 + 1.6, h + 8.5), Vector2(x + w * 0.5, h + 8), roof.darkened(0.1), roof.darkened(0.1), roof.darkened(0.1))
			x += w * _rng.randf_range(0.85, 1.9)
			c._z += 0.02
		_put(c, layer[0])
	var l := Sketch.new()
	for i in 13:
		var at := Vector2(-36 + i * 6.0 + _rng.randf_range(-1.5, 1.5), _rng.randf_range(-9, -3))
		var r := _rng.randf_range(1.3, 2.2)
		var tone := _haze([Color(1, 0.45, 0.6), Color(0.5, 0.8, 1), Color(1, 0.8, 0.35), Color(0.6, 0.9, 0.6)][i % 4], 0.15)
		l.line(at, at - Vector2(0, 16), 0.32, _haze(Color(1, 1, 1), 0.1))
		l.disc(at, r, tone, tone, 28)
		l.up()
		var last := at
		for k in 26:
			var p := at + Vector2.from_angle(k * 0.62) * r * k / 28.0
			l.line(last, p, 0.24, Color(1, 1, 1, 0.8))
			last = p
	_put(l, -22)
	for i in 4:
		var b := Sketch.new()
		var tone := _haze([Color(1, 0.5, 0.45), Color(0.5, 0.7, 1), Color(1, 0.8, 0.4), Color(0.75, 0.55, 1)][i], 0.25)
		for k in 6:
			b.disc(Vector2.ZERO, 3.2, tone if k % 2 else tone.lightened(0.35), Color(0, 0, 0, 0), 28)
		b.up()
		for k in 3:
			b.disc(Vector2((k - 1) * 2.0, 0), 0.75, tone.lightened(0.3), Color(0, 0, 0, 0), 20, 3.4)
		b.line(Vector2(-1.6, -2.6), Vector2(-0.6, -5), 0.08, tone.darkened(0.5))
		b.line(Vector2(1.6, -2.6), Vector2(0.6, -5), 0.08, tone.darkened(0.5))
		b.rect(-0.8, -6.2, 1.6, 1.2, _haze(Color(0.65, 0.42, 0.25), 0.2))
		_drifting(b, -44 - i * 2, Vector2(_rng.randf_range(-40, 40), _rng.randf_range(10, 21)), _rng.randf_range(0.3, 0.7))


func _pagoda(s: Sketch, x: float, y: float, w: float, floors: int, c: Color) -> void:
	for i in floors:
		var ww := w * (1.0 - i * 0.15)
		var h := w * 0.42
		s.rect(x - ww * 0.36, y, ww * 0.72, h, c.lightened(0.04), c.darkened(0.1))
		for k in 3:
			s.rect(x - ww * 0.26 + k * ww * 0.2, y + h * 0.25, ww * 0.12, h * 0.42, _haze(Color(1, 0.76, 0.42), 0.12))
		y += h
		var roof := c.darkened(0.3)
		s.poly([Vector2(x, y - 0.05), Vector2(x - ww * 0.44, y), Vector2(x - ww * 0.68, y + w * 0.1), Vector2(x - ww * 0.3, y + w * 0.17), Vector2(x, y + w * 0.23), Vector2(x + ww * 0.3, y + w * 0.17), Vector2(x + ww * 0.68, y + w * 0.1), Vector2(x + ww * 0.44, y)], roof)
		y += w * 0.13
	s.line(Vector2(x, y), Vector2(x, y + w * 0.5), 0.2, c.darkened(0.3), 0.05)


func _far_night() -> void:
	var s := Sketch.new()
	for i in 130:
		s.disc(Vector2(_rng.randf_range(-62, 62), _rng.randf_range(-2, 36)), _rng.randf_range(0.05, 0.16), Color(1, 1, 1, _rng.randf_range(0.3, 0.9)), Color(1, 1, 1, 0.1), 5)
	s.disc(Vector2(-15, 17), 22.0, Color(0.8, 0.8, 1, 0.38), Color(0.6, 0.6, 1, 0.0), 40)
	s.up()
	s.disc(Vector2(-15, 17), 6.5, Color(0.98, 0.96, 0.88), Color(0.9, 0.88, 0.86), 44)
	for p: Array in [[-17, 19, 1.3], [-13, 15, 1.7], [-12.6, 19.5, 0.8], [-18, 14.6, 0.9]]:
		s.disc(Vector2(p[0], p[1]), p[2], Color(0.85, 0.83, 0.83), Color(0.88, 0.86, 0.85), 20)
	_put(s, -73)
	_clouds(7, -68, 4, 24, 9.0, Color(0.42, 0.4, 0.68, 0.4))
	var hills := Sketch.new()
	_ridge(hills, -62, 62, -3, 15, 18, _haze(Color(0.14, 0.14, 0.34), 0.45), _haze(Color(0.3, 0.27, 0.5), 0.45))
	_put(hills, -60)
	var town := Sketch.new()
	for p: Array in [[-26.0, -10.0, 9.0, 5], [24.0, -12.0, 11.0, 5], [2.0, -14.0, 8.0, 3], [-46.0, -13.0, 9.0, 4], [44.0, -10.0, 8.0, 4]]:
		_pagoda(town, p[0], p[1], p[2], p[3], _haze(Color(0.24, 0.11, 0.22), 0.22))
		town.up()
	town.rect(-60, -34, 120, 24, _haze(Color(0.12, 0.1, 0.24), 0.2))
	_put(town, -42)
	# Blossom trees, and lanterns strung between them.
	var t := Sketch.new()
	for x: float in [-28.0, -9.0, 11.0, 29.0]:
		var bark := Color(0.14, 0.08, 0.15)
		var root := Vector2(x, -16)
		t.line(root, root + Vector2(1.0, 7), 1.0, bark, 0.6)
		t.line(root + Vector2(1.0, 7), root + Vector2(-2.6, 11.5), 0.6, bark, 0.25)
		t.line(root + Vector2(1.0, 7), root + Vector2(4.2, 11.0), 0.6, bark, 0.25)
		for i in 26:
			var pink := _haze(Color(0.72, 0.36, 0.55).lightened(_rng.randf() * 0.14), 0.18)
			t.disc(root + Vector2(0.8, 11.5) + Vector2(_rng.randfn(0, 2.7), _rng.randfn(0, 1.3)), _rng.randf_range(0.7, 1.4), pink, pink.darkened(0.12), 12)
	t.up()
	for i in 4:
		var a := Vector2(-36.0 + i * 19.0, 1.5)
		var b := a + Vector2(19, 0)
		var last := a
		for k in 14:
			var u := (k + 1) / 14.0
			var p := a.lerp(b, u) - Vector2(0, 3.2 * 4.0 * u * (1.0 - u))
			t.line(last, p, 0.06, Color(0.1, 0.07, 0.14))
			if k % 3 == 1:
				t.disc(p - Vector2(0, 0.7), 2.2, Color(1, 0.5, 0.25, 0.3), Color(1, 0.4, 0.2, 0.0))
				t.disc(p - Vector2(0, 0.7), 0.5, Color(1, 0.72, 0.4), Color(0.95, 0.4, 0.22), 16, 1.2)
			last = p
	_put(t, -24)


func _gear(r: float, teeth: int, c: Color) -> Sketch:
	var s := Sketch.new()
	s.disc(Vector2.ZERO, r, c, c, 36)
	for i in teeth:
		var d := Vector2.from_angle(TAU * i / teeth)
		s.line(d * r * 0.94, d * r * 1.17, r * 0.24, c, r * 0.16)
	s.up()
	s.disc(Vector2.ZERO, r * 0.78, c.darkened(0.16), c.darkened(0.16), 36)
	for i in 5:
		s.disc(Vector2.from_angle(TAU * i / 5.0) * r * 0.47, r * 0.19, c.darkened(0.4), c.darkened(0.4), 18)
	s.disc(Vector2.ZERO, r * 0.2, c.lightened(0.12), c, 18)
	return s


func _far_factory() -> void:
	# The far wall of the hall: tall windows, daylight and pipes.
	var s := Sketch.new()
	var wall := _haze(Color(0.2, 0.29, 0.31), 0.18)
	s.rect(-62, -34, 124, 72, wall.lightened(0.04), wall.darkened(0.3))
	s.up()
	for i in 9:
		var x := -52.0 + i * 13.0
		s.rect(x - 3.4, -2, 6.8, 22, Color(0.82, 0.94, 0.8), Color(0.52, 0.7, 0.62))
		s.disc(Vector2(x, 20), 3.4, Color(0.82, 0.94, 0.8), Color(0.82, 0.94, 0.8), 28)
		s.rect(x + 4.7, -34, 1.7, 72, wall.darkened(0.16))
	s.up()
	for i in 9:
		var x := -52.0 + i * 13.0
		for k in 4:
			s.rect(x - 3.5 + k * 2.27, -2, 0.2, 25, wall.darkened(0.25))
		for k in 9:
			s.rect(x - 3.4, -2 + k * 2.75, 6.8, 0.2, wall.darkened(0.25))
	_put(s, -60)
	for g: Array in [[-25.0, 11.0, 6.5, 18, 0.25], [-14.2, 6.6, 4.2, 12, -0.387], [22.0, 13.0, 5.4, 16, -0.3], [30.8, 7.6, 4.0, 12, 0.405], [2.0, 19.0, 3.6, 11, 0.4]]:
		_spin.append({"node": _put(_gear(g[2], g[3], _haze(Color(0.32, 0.3, 0.26), 0.25)), -48 - absf(g[4]), Vector2(g[0], g[1])), "rate": g[4]})
	var p := Sketch.new()
	for y: Array in [[17.0, 1.2, Color(0.6, 0.38, 0.22)], [15.2, 0.7, Color(0.3, 0.45, 0.44)], [-3.0, 1.4, Color(0.3, 0.42, 0.42)], [-5.2, 0.8, Color(0.6, 0.38, 0.22)]]:
		var c := _haze(y[2], 0.22)
		p.rect(-50, y[0], 100, y[1], c.lightened(0.14), c.darkened(0.2))
		for i in 13:
			p.rect(-48 + i * 8.0, y[0] - 0.18, 0.8, y[1] + 0.36, c.darkened(0.12))
	for x: float in [-33.0, -5.0, 14.0, 36.0]:
		var c := _haze(Color(0.36, 0.42, 0.42), 0.2)
		p.rect(x, -34, 1.6, 51, c, c.darkened(0.25))
		p.rect(x + 1.1, -34, 0.5, 51, c.darkened(0.2))
		p.disc(Vector2(x + 0.8, 4), 1.4, _haze(Color(0.75, 0.24, 0.18), 0.15), Color(0, 0, 0, 0), 18)
		p.disc(Vector2(x + 0.8, 4), 0.95, c, Color(0, 0, 0, 0), 18)
	_put(p, -36)
	# Vats along the floor and a gantry over them.
	var v := Sketch.new()
	for i in 6:
		var x := -34.0 + i * 13.5
		var c := _haze(Color(0.24, 0.3, 0.33), 0.08)
		v.rect(x - 3.0, -30, 6.0, 25, c.lightened(0.05), c.darkened(0.2))
		v.disc(Vector2(x, -5), 3.0, c.lightened(0.1), c.lightened(0.02), 28, 0.4)
		v.disc(Vector2(x, -4.9), 2.5, _haze(Color(0.55, 0.95, 0.4), 0.1), _haze(Color(0.3, 0.7, 0.3), 0.1), 28, 0.36)
		v.disc(Vector2(x, -3), 4.5, Color(0.6, 1, 0.5, 0.18), Color(0.6, 1, 0.5, 0.0))
		v.rect(x - 3.0, -10, 6.0, 0.6, c.darkened(0.3))
	_put(v, -26)
	var l := Sketch.new()
	for i in 6:
		var x := -34.0 + i * 13.0
		l.poly([Vector2(x, 26), Vector2(x + 4.5, 26), Vector2(x + 14, -20), Vector2(x + 7, -20)], Color(1, 1, 0.8, 0.13), Color(1, 1, 0.8, 0.0))
	_put(l, -22)
	for i in 4:
		# Sooty lamps on long wires.
		var x := -21.0 + i * 14.0
		var h := Sketch.new()
		h.line(Vector2(0, 16), Vector2.ZERO, 0.08, Color(0.1, 0.13, 0.15))
		h.tri(Vector2(-1.1, -0.6), Vector2(0, 0.4), Vector2(1.1, -0.6), Color(0.13, 0.17, 0.19), Color(0.13, 0.17, 0.19), Color(0.13, 0.17, 0.19))
		h.disc(Vector2(0, -0.7), 0.45, Color(1, 0.9, 0.6), Color(1, 0.9, 0.6), 16)
		h.poly([Vector2(-1.0, -0.7), Vector2(1.0, -0.7), Vector2(4.6, -11), Vector2(-4.6, -11)], Color(1, 0.9, 0.55, 0.16), Color(1, 0.9, 0.55, 0.0))
		_put(h, -14, Vector2(x, 17.5))


func _far_space() -> void:
	var s := Sketch.new()
	for i in 300:
		var warm := Color(1, 0.9, 0.8) if _rng.randf() < 0.4 else Color(0.8, 0.9, 1)
		s.disc(Vector2(_rng.randf_range(-64, 64), _rng.randf_range(-24, 40)), _rng.randf_range(0.05, 0.2), Color(warm, _rng.randf_range(0.35, 1.0)), Color(warm, 0.15), 5)
	for i in 14:
		s.disc(Vector2(-40 + i * 6.0, 2 + i * 1.7 + _rng.randf_range(-3, 3)), _rng.randf_range(6, 12), Color([Color(0.5, 0.25, 0.7), Color(0.25, 0.3, 0.75)][i % 2], 0.16), Color(0.3, 0.2, 0.6, 0.0))
	_put(s, -73)
	# Home.
	var e := Sketch.new()
	e.disc(Vector2.ZERO, 14.0, Color(0.4, 0.7, 1, 0.5), Color(0.3, 0.6, 1, 0.0), 40)
	e.up()
	e.disc(Vector2.ZERO, 9.0, Color(0.32, 0.62, 0.95), Color(0.2, 0.42, 0.82), 48)
	e.up()
	for p: Array in [[-3.0, 3.0, 2.7], [-1.0, 1.2, 2.2], [-4.2, 0.6, 1.5], [3.2, -2.4, 2.5], [4.6, -0.4, 1.7], [1.6, -4.6, 1.8], [3.4, 4.6, 1.5]]:
		e.disc(Vector2(p[0], p[1]), p[2], Color(0.4, 0.72, 0.45), Color(0.36, 0.66, 0.42), 11, 0.8)
	e.up()
	for i in 7:
		e.disc(Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-6, 6)), _rng.randf_range(1.4, 2.6), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0), 18, 0.32)
	e.up()
	for i in 24:
		# Night falls on one side of it.
		var shade := Color(0.02, 0.03, 0.12, 0.72)
		var rim := func(t: float) -> Vector2: return Vector2(cos(t), sin(t)) * 9.0
		var dusk := func(t: float) -> Vector2: return Vector2(cos(t) * 0.3, sin(t)) * 9.0
		var t0 := -PI * 0.5 + PI * i / 24.0
		var t1 := t0 + PI / 24.0
		var q := [rim.call(t0), rim.call(t1), dusk.call(t0), dusk.call(t1)].map(func(v: Vector2) -> Vector2: return v.rotated(-0.5))
		e.tri(q[0], q[1], q[2], shade, shade, Color(shade, 0.35))
		e.tri(q[1], q[3], q[2], shade, Color(shade, 0.35), Color(shade, 0.35))
	_put(e, -70, Vector2(-22, 17))
	for layer: Array in [[-56, 0.42, 60.0, -4.0, 11.0, 17.0], [-38, 0.18, 48.0, -9.0, 8.0, 12.0]]:
		var r := Sketch.new()
		_ridge(r, -layer[2], layer[2], layer[3], layer[4], layer[5], _haze(Color(0.44, 0.43, 0.56), layer[1]), _haze(Color(0.26, 0.25, 0.4), layer[1]))
		_put(r, layer[0])
	var b := Sketch.new()
	var hull := _haze(Color(0.66, 0.7, 0.8), 0.18)
	for d: Array in [[-24.0, 5.0], [-14.0, 3.4], [22.0, 5.6]]:
		var at := Vector2(d[0], -9)
		for i in 20:
			var a0: Vector2 = Vector2.from_angle(PI * i / 20.0) * d[1]
			var a1: Vector2 = Vector2.from_angle(PI * (i + 1) / 20.0) * d[1]
			b.tri(at, at + a0, at + a1, hull.darkened(0.3), hull.lightened(0.08 - i * 0.012), hull.lightened(0.07 - i * 0.012))
		b.up()
		b.rect(at.x - d[1] * 1.06, at.y - 0.8, d[1] * 2.12, 1.1, hull.darkened(0.25))
		for i in 3:
			b.rect(at.x - d[1] * 0.5 + i * d[1] * 0.38, at.y + d[1] * 0.25, d[1] * 0.24, d[1] * 0.2, Color(0.5, 0.9, 1))
	b.rect(-20, -9.6, 10, 1.4, hull.darkened(0.15))
	b.line(Vector2(9, -9), Vector2(9, -1), 0.3, hull.darkened(0.2))
	b.disc(Vector2(9, 0.4), 2.6, hull, hull.darkened(0.2), 24, 0.55)
	b.line(Vector2(9, 0.4), Vector2(10.4, 3.0), 0.14, hull.darkened(0.3))
	b.rect(-60, -34, 120, 24.4, _haze(Color(0.4, 0.4, 0.52), 0.12), _haze(Color(0.24, 0.24, 0.36), 0.12))
	b.up()
	for i in 14:
		b.disc(Vector2(_rng.randf_range(-36, 36), _rng.randf_range(-14, -10.5)), _rng.randf_range(0.8, 2.4), _haze(Color(0.3, 0.3, 0.42), 0.1), _haze(Color(0.36, 0.36, 0.48), 0.1), 20, 0.22)
	_put(b, -28)
	var ship := Sketch.new()
	ship.poly([Vector2(3.4, 0), Vector2(1.4, 0.8), Vector2(-2.6, 0.7), Vector2(-3.0, 0), Vector2(-2.6, -0.7), Vector2(1.4, -0.7)], hull.lightened(0.1), hull.darkened(0.2))
	ship.tri(Vector2(-2.8, 0.5), Vector2(-3.8, 1.9), Vector2(-1.2, 0.7), hull.darkened(0.2), hull.darkened(0.2), hull.darkened(0.2))
	ship.disc(Vector2(1.5, 0.2), 0.4, Color(0.5, 0.95, 1))
	ship.tri(Vector2(-3.0, 0.35), Vector2(-3.0, -0.35), Vector2(-6.5, 0), Color(0.5, 0.8, 1, 0.9), Color(0.5, 0.8, 1, 0.9), Color(0.4, 0.5, 1, 0.0))
	_drifting(ship, -50, Vector2(10, 10), 2.4)


# ---- in the air ------------------------------------------------------------

func _fill_air() -> void:
	_air = Node3D.new()
	add_child(_air)
	var d: Array = {
		"dust": [26, Color(1, 0.95, 0.85, 0.4), 0.05, Vector3(0.5, 0.1, 0), 0.2, 0.0],
		"embers": [70, Color(1, 0.55, 0.15), 0.07, Vector3(0.3, 1.8, 0), 0.9, 0.0],
		"snow": [110, Color(1, 1, 1, 0.9), 0.085, Vector3(-0.9, -1.9, 0), 0.4, 0.0],
		"leaves": [26, Color(0.75, 0.75, 0.3), 0.16, Vector3(-1.1, -1.2, 0), 0.5, 200.0],
		"confetti": [40, Color(1, 0.7, 0.8), 0.12, Vector3(0.2, -1.1, 0), 0.4, 260.0],
		"petals": [44, Color(1, 0.68, 0.82), 0.12, Vector3(-1.0, -1.0, 0), 0.5, 200.0],
		"sparks": [24, Color(1, 0.95, 0.8, 0.45), 0.05, Vector3(0.2, 0.3, 0), 0.2, 0.0]}[look.bits]
	# Only behind the fighters: nothing drifts across them.
	for layer in 1:
		var p := CPUParticles3D.new()
		p.amount = maxi(8, d[0] / 2)
		p.lifetime = 13.0
		p.preprocess = 13.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(28, 15, 2.5)
		p.direction = Vector3(d[3].x, d[3].y, 0).normalized()
		p.spread = 22.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = d[3].length() * 0.6
		p.initial_velocity_max = d[3].length() * 1.4
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.5
		var c := Curve.new()
		c.add_point(Vector2(0, 0))
		c.add_point(Vector2(0.12, 1))
		c.add_point(Vector2(0.85, 1))
		c.add_point(Vector2(1, 0))
		p.scale_amount_curve = c
		if d[5] > 0.0:
			p.particle_flag_rotate_y = false
			p.angle_max = 180.0
			p.angular_velocity_min = -d[5]
			p.angular_velocity_max = d[5]
		var q := QuadMesh.new()
		q.size = Vector2(d[2], d[2] * (0.6 if d[5] > 0.0 else 1.0)) * (1.0 if layer == 0 else 1.6)
		q.material = Fx.flat(d[1]) if look.bits != "embers" else Fx.flat(d[1], 0.8)
		if look.bits == "confetti":
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.4, 0.8, 1)])
			g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.vertex_color_use_as_albedo = true
			q.material = m
			p.color_initial_ramp = g
		p.mesh = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(0, 8, -5 if layer == 0 else 4)
		_air.add_child(p)


## Lights the match to suit the place.
func light(sun: DirectionalLight3D, env: Environment) -> void:
	sun.light_color = look.sun
	sun.light_energy = look.sun_power * 0.82
	env.ambient_light_color = look.air
	env.ambient_light_energy = look.air_power


func follow(at: Vector3) -> void:
	if arena.def.has("tall"):
		_back.position.y = maxf(0.0, at.y - 5.0) * 0.93
		_air.position.y = maxf(0.0, at.y - 8.0)


func animate(dt: float) -> void:
	_time += dt
	var slow := dt * 0.4
	for d in _drift:
		var n: Node3D = d.node
		if d.has("sway"):
			n.position.x = d.x + sin(_time * 0.4 * d.rate) * d.sway
			continue
		n.position.x = wrapf(n.position.x + d.speed * slow, -d.wide, d.wide)
		if d.has("slope"):
			n.position.y = d.y + n.position.x * d.slope
		if d.has("flap"):
			n.scale.y = 0.55 + sin(_time * 7.0 + d.flap)
	for s in _spin:
		s.node.rotation.z += s.rate * (dt if s.has("true") else slow)
	for p in _signals:
		var on: bool = arena.groups.has(p.group) and arena.groups[p.group].on
		p[true].visible = on
		p[false].visible = not on
	for b in _blink:
		b.node.visible = fmod(_time * 0.7 + b.off, 1.0) < 0.55
