class_name Props
extends RefCounted
## Things that stand about at the back of the ground, and dark shapes close to
## the camera. Only to look at: nobody can touch them. Colours are kept dull so
## that the fighters stand out.

const BACK := -1.5

## What may stand on the ground of each theme, in the order it is handed out.
const SETS := {
	"sunset": ["dish", "vents", "skylight", "dish"],
	"canyon": ["cactus", "wheel", "skull", "cactus"],
	"lava": ["obelisk", "bones", "brazier", "obelisk"],
	"ice": ["snowman", "sledge", "signal", "drift"],
	"forest": ["logs", "stump", "planks", "ferns", "logs"],
	"candy": ["cane", "gumdrops", "cane", "gumdrops"],
	"night": ["lantern", "rack", "drum", "lantern"],
	"day": ["mixer", "cones", "pallet", "barrow"],
	"factory": ["cabinet", "tank", "pipes", "cabinet", "tank"],
	"space": ["flag", "rover", "lander", "rocks"],
}


static func _cyl(root: Node3D, r: float, h: float, color: Color, at: Vector3, top := -1.0, glow := 0.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = 16
	c.rings = 1
	c.material = Toon.make(color, 0.0, glow)
	var m := MeshInstance3D.new()
	m.mesh = c
	m.position = at + Vector3(0, h * 0.5, 0)
	root.add_child(m)
	return m


## A wheel or drum seen from the front.
static func _round(root: Node3D, r: float, depth: float, color: Color, at: Vector3) -> MeshInstance3D:
	var m := _cyl(root, r, depth, color, at)
	m.position = at
	m.rotation_degrees.x = 90.0
	return m


static func _box(root: Node3D, size: Vector3, color: Color, at: Vector3, turn := 0.0) -> MeshInstance3D:
	return Weapons.box(root, size, color, at + Vector3(0, size.y * 0.5, 0), Vector3(0, 0, turn))


static func _bar(root: Node3D, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var m := Weapons.box(root, Vector3(width, a.distance_to(b), width), color, (a + b) * 0.5)
	m.rotation.z = atan2(b.y - a.y, b.x - a.x) - PI * 0.5


## Spreads the theme's props over a block of ground, "y" being its top.
static func furnish(body: Node3D, theme: String, w: float, y: float, taken: Array, rng: RandomNumberGenerator, first: int) -> void:
	var list: Array = SETS[theme]
	var n := int(w / 3.6)
	for i in n:
		var x := (i + 0.5) / n * w - w * 0.5 + rng.randf_range(-0.5, 0.5)
		if absf(x) > w * 0.5 - 1.0 or taken.any(func(t: float) -> bool: return absf(t - x) < 1.5):
			continue
		var node := Node3D.new()
		node.position = Vector3(x, y, BACK)
		body.add_child(node)
		_make(node, list[(first + i) % list.size()], rng)


static func _make(n: Node3D, what: String, rng: RandomNumberGenerator) -> void:
	match what:
		"dish":
			var c := Color(0.5, 0.42, 0.54)
			_cyl(n, 0.08, 1.0, c.darkened(0.3), Vector3.ZERO)
			var d := Weapons.ball(n, 0.62, c, Vector3(0, 1.25, 0), Vector3(1, 1, 0.25))
			d.rotation_degrees = Vector3(-25, 30, 0)
			_bar(n, Vector3(0, 1.25, 0.2), Vector3(0.35, 1.55, 0.2), 0.05, c.darkened(0.4))
		"vents":
			for i in 3:
				var h := 0.5 + 0.25 * i
				_cyl(n, 0.13, h, Color(0.34, 0.28, 0.4), Vector3(i * 0.42 - 0.4, 0, 0))
				_cyl(n, 0.22, 0.14, Color(0.27, 0.21, 0.33), Vector3(i * 0.42 - 0.4, h, 0), 0.05)
		"skylight":
			_box(n, Vector3(1.7, 0.25, 0.5), Color(0.25, 0.19, 0.3), Vector3.ZERO)
			for i in 3:
				_box(n, Vector3(0.48, 0.4, 0.1), Color(0.78, 0.58, 0.36), Vector3(i * 0.55 - 0.55, 0.25, 0))
		"cactus":
			var g := Color(0.34, 0.42, 0.27)
			var h := rng.randf_range(1.5, 2.1)
			_cyl(n, 0.2, h, g, Vector3.ZERO)
			Weapons.ball(n, 0.2, g, Vector3(0, h, 0))
			for s: float in [-1.0, 1.0]:
				var y := h * (0.45 if s < 0.0 else 0.6)
				_bar(n, Vector3(0, y, 0), Vector3(s * 0.48, y, 0), 0.22, g)
				_cyl(n, 0.13, 0.55, g, Vector3(s * 0.48, y - 0.1, 0))
				Weapons.ball(n, 0.13, g, Vector3(s * 0.48, y + 0.45, 0))
			Weapons.ball(n, 0.1, Color(0.85, 0.45, 0.5), Vector3(0.05, h + 0.2, 0.05))
		"wheel":
			var wood := Color(0.42, 0.27, 0.18)
			for i in 16:
				var a := Vector2.from_angle(TAU * i / 16.0) * 0.7
				var b := Vector2.from_angle(TAU * (i + 1) / 16.0) * 0.7
				_bar(n, Vector3(a.x, a.y + 0.72, 0), Vector3(b.x, b.y + 0.72, 0), 0.11, wood)
			for i in 4:
				var a := Vector2.from_angle(PI * i / 4.0 + 0.2) * 0.68
				_bar(n, Vector3(a.x, a.y + 0.72, 0), Vector3(-a.x, -a.y + 0.72, 0), 0.07, wood.lightened(0.1))
			_round(n, 0.14, 0.25, wood.darkened(0.3), Vector3(0, 0.72, 0))
		"skull":
			var bone := Color(0.78, 0.69, 0.58)
			Weapons.ball(n, 0.26, bone, Vector3(0, 0.36, 0), Vector3(1, 0.9, 0.8))
			_box(n, Vector3(0.24, 0.3, 0.2), bone, Vector3(0, 0.0, 0.05))
			for s: float in [-1.0, 1.0]:
				Weapons.ball(n, 0.07, Color(0.2, 0.1, 0.1), Vector3(s * 0.1, 0.36, 0.2))
				_bar(n, Vector3(s * 0.2, 0.5, 0), Vector3(s * 0.55, 0.6, 0), 0.08, bone)
				_bar(n, Vector3(s * 0.55, 0.6, 0), Vector3(s * 0.62, 0.85, 0), 0.05, bone)
		"obelisk":
			var rock := Color(0.2, 0.15, 0.2)
			_cyl(n, 0.42, 1.9, rock, Vector3.ZERO, 0.26)
			_cyl(n, 0.26, 0.35, rock, Vector3(0, 1.9, 0), 0.0)
			for i in 3:
				_box(n, Vector3(0.1 + 0.1 * (i % 2), 0.09, 0.05), Color(0.85, 0.4, 0.12), Vector3(0, 0.55 + i * 0.42, 0.42 - i * 0.045))
		"bones":
			var bone := Color(0.56, 0.47, 0.44)
			for i in 5:
				var x := (i - 2) * 0.3
				var h := 0.75 - absf(i - 1.5) * 0.14
				_bar(n, Vector3(x, 0, 0), Vector3(x - 0.12, h * 0.7, 0), 0.08, bone)
				_bar(n, Vector3(x - 0.12, h * 0.7, 0), Vector3(x + 0.1, h, 0), 0.07, bone)
		"brazier":
			for s: float in [-1.0, 1.0]:
				_bar(n, Vector3(s * 0.35, 0, 0), Vector3(-s * 0.1, 0.9, 0), 0.07, Color(0.16, 0.12, 0.15))
			_cyl(n, 0.2, 0.3, Color(0.2, 0.15, 0.18), Vector3(0, 0.8, 0), 0.42)
			for i in 3:
				_cyl(n, 0.16, 0.5 - 0.1 * absf(i - 1), Color(0.95, 0.5, 0.14), Vector3((i - 1) * 0.18, 1.08, 0), 0.0, 0.5)
		"snowman":
			var snow := Color(0.86, 0.92, 0.98)
			Weapons.ball(n, 0.42, snow, Vector3(0, 0.38, 0))
			Weapons.ball(n, 0.31, snow, Vector3(0, 0.95, 0))
			Weapons.ball(n, 0.22, snow, Vector3(0, 1.4, 0))
			_cyl(n, 0.26, 0.05, Color(0.2, 0.22, 0.32), Vector3(0, 1.55, 0))
			_cyl(n, 0.17, 0.26, Color(0.2, 0.22, 0.32), Vector3(0, 1.58, 0))
			for s: float in [-1.0, 1.0]:
				_bar(n, Vector3(s * 0.25, 1.0, 0), Vector3(s * 0.68, 1.25, 0), 0.045, Color(0.35, 0.27, 0.25))
				Weapons.ball(n, 0.03, Color(0.12, 0.13, 0.2), Vector3(s * 0.08, 1.45, 0.2))
			Weapons.tube(n, 0.05, 0.24, Color(0.85, 0.55, 0.3), Vector3(0.12, 1.38, 0.2), 0.0)
		"sledge":
			var wood := Color(0.5, 0.36, 0.3)
			for y: float in [0.28, 0.34]:
				_box(n, Vector3(1.5, 0.05, 0.5), wood.lightened(y - 0.25), Vector3(0, y, 0))
			_box(n, Vector3(1.7, 0.06, 0.08), Color(0.42, 0.47, 0.58), Vector3(0, 0.02, 0.2))
			_bar(n, Vector3(0.85, 0.05, 0.2), Vector3(1.05, 0.4, 0.2), 0.06, Color(0.42, 0.47, 0.58))
			for x: float in [-0.5, 0.4]:
				_box(n, Vector3(0.07, 0.26, 0.4), wood.darkened(0.2), Vector3(x, 0.04, 0))
			_box(n, Vector3(0.6, 0.35, 0.4), Color(0.45, 0.52, 0.66), Vector3(-0.25, 0.4, 0))
		"signal":
			_cyl(n, 0.06, 2.0, Color(0.38, 0.42, 0.52), Vector3.ZERO)
			var s := Sketch.new()
			s.poly([Vector2(0, 2.0), Vector2(1.0, 1.85), Vector2(0.75, 1.65), Vector2(1.0, 1.45), Vector2(0, 1.4)], Color(0.72, 0.42, 0.42), Color(0.6, 0.33, 0.36))
			n.add_child(s.mesh())
		"drift":
			for i in 4:
				Weapons.ball(n, rng.randf_range(0.25, 0.45), Color(0.88, 0.94, 1), Vector3((i - 1.5) * 0.42, 0, 0), Vector3(1.5, 0.8, 0.8))
		"logs":
			for p: Array in [[-0.45, 0.24], [0.05, 0.24], [0.55, 0.24], [-0.2, 0.66], [0.3, 0.66], [0.05, 1.08]]:
				var c := Color(0.36, 0.24, 0.16).lightened(rng.randf() * 0.06)
				_round(n, 0.24, 0.7, c, Vector3(p[0], p[1], 0))
				_round(n, 0.19, 0.03, Color(0.64, 0.5, 0.33), Vector3(p[0], p[1], 0.36))
				_round(n, 0.09, 0.03, Color(0.52, 0.38, 0.24), Vector3(p[0], p[1], 0.38))
		"stump":
			_cyl(n, 0.42, 0.55, Color(0.36, 0.25, 0.17), Vector3.ZERO, 0.34)
			_cyl(n, 0.32, 0.03, Color(0.66, 0.52, 0.34), Vector3(0, 0.55, 0))
			_bar(n, Vector3(0.05, 0.58, 0.05), Vector3(0.6, 1.3, 0.05), 0.07, Color(0.52, 0.37, 0.22))
			_box(n, Vector3(0.34, 0.2, 0.07), Color(0.5, 0.53, 0.56), Vector3(0.05, 0.55, 0.05), 40.0)
		"planks":
			for i in 5:
				_box(n, Vector3(1.9 - rng.randf() * 0.25, 0.13, 0.6), Color(0.58, 0.42, 0.26).darkened(rng.randf() * 0.2), Vector3(rng.randf_range(-0.08, 0.08), i * 0.16, 0))
		"ferns":
			var s := Sketch.new()
			for i in 11:
				var a := lerpf(0.35, PI - 0.35, i / 10.0)
				var g := Color(0.24, 0.42, 0.24).lightened(rng.randf() * 0.1)
				var tip := Vector2.from_angle(a) * rng.randf_range(0.7, 1.05)
				s.line(Vector2.ZERO, tip * 0.6 + Vector2(0, 0.12), 0.14, g, 0.1)
				s.line(tip * 0.6 + Vector2(0, 0.12), tip * Vector2(1.15, 0.9), 0.1, g, 0.01)
			n.add_child(s.mesh())
		"cane":
			var h := 1.7
			for i in 8:
				_cyl(n, 0.12, h / 8.0, Color(0.9, 0.86, 0.9) if i % 2 else Color(0.82, 0.4, 0.5), Vector3(0, i * h / 8.0, 0))
			for i in 6:
				var a := Vector2.from_angle(PI - PI * i / 6.0) * 0.34
				var b := Vector2.from_angle(PI - PI * (i + 1) / 6.0) * 0.34
				_bar(n, Vector3(a.x + 0.34, a.y + h, 0), Vector3(b.x + 0.34, b.y + h, 0), 0.22, Color(0.9, 0.86, 0.9) if i % 2 else Color(0.82, 0.4, 0.5))
		"gumdrops":
			for i in 3:
				var c: Color = [Color(0.62, 0.72, 0.9), Color(0.88, 0.74, 0.5), Color(0.62, 0.8, 0.68)][i]
				Weapons.ball(n, 0.3, c, Vector3((i - 1) * 0.5, 0.12, 0.05 * i), Vector3(1, 1.25, 0.9))
		"lantern":
			var stone := Color(0.38, 0.37, 0.48)
			_cyl(n, 0.32, 0.18, stone.darkened(0.15), Vector3.ZERO)
			_cyl(n, 0.13, 0.7, stone, Vector3(0, 0.18, 0))
			_box(n, Vector3(0.5, 0.42, 0.45), stone, Vector3(0, 0.88, 0))
			_box(n, Vector3(0.26, 0.26, 0.05), Color(0.95, 0.68, 0.36), Vector3(0, 0.96, 0.22))
			_cyl(n, 0.52, 0.28, stone.darkened(0.2), Vector3(0, 1.3, 0), 0.1)
			Weapons.ball(n, 0.09, stone, Vector3(0, 1.62, 0))
		"rack":
			var wood := Color(0.3, 0.17, 0.17)
			for x: float in [-0.7, 0.7]:
				_box(n, Vector3(0.1, 1.5, 0.1), wood, Vector3(x, 0, 0))
			for y: float in [0.45, 1.2]:
				_box(n, Vector3(1.6, 0.09, 0.12), wood.lightened(0.06), Vector3(0, y, 0))
			for i in 4:
				var x := -0.48 + i * 0.32
				_box(n, Vector3(0.05, 1.75, 0.05), Color(0.5, 0.42, 0.36), Vector3(x, 0.05, 0.1), 4.0)
				_box(n, Vector3(0.09, 0.4, 0.05), Color(0.55, 0.58, 0.68), Vector3(x - 0.06, 1.7, 0.1), 4.0)
		"drum":
			var wood := Color(0.44, 0.19, 0.17)
			_round(n, 0.62, 0.5, wood, Vector3(0, 0.95, -0.05))
			_round(n, 0.52, 0.04, Color(0.72, 0.66, 0.57), Vector3(0, 0.95, 0.21))
			_round(n, 0.16, 0.03, wood.darkened(0.3), Vector3(0, 0.95, 0.24))
			for s: float in [-1.0, 1.0]:
				_bar(n, Vector3(s * 0.65, 0, 0), Vector3(-s * 0.35, 0.75, -0.1), 0.1, wood.darkened(0.45))
		"mixer":
			var c := Color(0.66, 0.5, 0.24)
			for s: float in [-1.0, 1.0]:
				_bar(n, Vector3(s * 0.55, 0.0, 0), Vector3(0, 0.8, 0), 0.08, Color(0.36, 0.38, 0.45))
			var d := _cyl(n, 0.3, 0.45, c, Vector3(0, 0.62, 0), 0.48)
			d.rotation_degrees.z = -28.0
			var e := _cyl(n, 0.48, 0.5, c.darkened(0.08), Vector3(0.2, 0.98, 0), 0.24)
			e.rotation_degrees.z = -28.0
			_round(n, 0.2, 0.12, Color(0.2, 0.2, 0.24), Vector3(-0.5, 0.2, 0.15))
		"cones":
			for i in 3:
				var x := (i - 1) * 0.6
				_box(n, Vector3(0.42, 0.05, 0.4), Color(0.7, 0.42, 0.25), Vector3(x, 0, 0))
				_cyl(n, 0.16, 0.24, Color(0.76, 0.46, 0.27), Vector3(x, 0.05, 0), 0.11)
				_cyl(n, 0.11, 0.12, Color(0.88, 0.88, 0.86), Vector3(x, 0.29, 0), 0.085)
				_cyl(n, 0.085, 0.2, Color(0.76, 0.46, 0.27), Vector3(x, 0.41, 0), 0.03)
		"pallet":
			_box(n, Vector3(1.5, 0.08, 0.6), Color(0.56, 0.44, 0.31), Vector3(0, 0.12, 0))
			for x: float in [-0.65, 0.0, 0.65]:
				_box(n, Vector3(0.14, 0.12, 0.6), Color(0.46, 0.35, 0.25), Vector3(x, 0, 0))
			for y in 3:
				for x in 4 - y % 2:
					_box(n, Vector3(0.32, 0.18, 0.5), Color(0.62, 0.42, 0.36).darkened(rng.randf() * 0.15), Vector3((x - 1.5 + (y % 2) * 0.5) * 0.35, 0.21 + y * 0.19, 0))
		"barrow":
			var c := Color(0.42, 0.52, 0.48)
			_cyl(n, 0.3, 0.4, c, Vector3(0, 0.4, 0), 0.55)
			_round(n, 0.22, 0.12, Color(0.2, 0.2, 0.24), Vector3(0.6, 0.22, 0))
			_bar(n, Vector3(0.6, 0.22, 0.1), Vector3(-0.95, 0.72, 0.1), 0.06, Color(0.5, 0.4, 0.28))
			_bar(n, Vector3(-0.3, 0.45, 0.1), Vector3(-0.42, 0, 0.1), 0.06, Color(0.36, 0.38, 0.45))
			Weapons.ball(n, 0.42, Color(0.55, 0.53, 0.52), Vector3(0, 0.76, 0), Vector3(1.1, 0.45, 0.8))
		"cabinet":
			var c := Color(0.32, 0.4, 0.42)
			_box(n, Vector3(1.0, 1.55, 0.5), c, Vector3.ZERO)
			_box(n, Vector3(0.8, 0.5, 0.04), c.darkened(0.45), Vector3(0, 0.9, 0.25))
			for i in 3:
				_round(n, 0.1, 0.04, Color(0.75, 0.78, 0.7), Vector3(-0.25 + i * 0.25, 1.24, 0.28))
				_box(n, Vector3(0.1, 0.08, 0.04), [Color(0.4, 0.72, 0.45), Color(0.8, 0.62, 0.3), Color(0.4, 0.72, 0.45)][i], Vector3(-0.25 + i * 0.25, 0.96, 0.27))
			for i in 3:
				_box(n, Vector3(0.7, 0.05, 0.04), c.darkened(0.35), Vector3(0, 0.25 + i * 0.16, 0.25))
		"tank":
			var c := Color(0.42, 0.36, 0.29)
			_cyl(n, 0.48, 1.5, c, Vector3(0, 0.15, 0))
			Weapons.ball(n, 0.48, c, Vector3(0, 1.65, 0), Vector3(1, 0.45, 1))
			for y: float in [0.3, 0.9, 1.5]:
				_cyl(n, 0.5, 0.06, c.darkened(0.3), Vector3(0, y, 0))
			_round(n, 0.15, 0.06, Color(0.78, 0.8, 0.72), Vector3(0, 1.2, 0.48))
			_bar(n, Vector3(0.4, 0.4, 0), Vector3(1.0, 0.4, 0), 0.14, c.darkened(0.2))
		"pipes":
			var c := Color(0.3, 0.42, 0.42)
			for i in 3:
				var h := 0.8 + 0.4 * i
				_cyl(n, 0.13, h, c.lightened(i * 0.04), Vector3(i * 0.4 - 0.4, 0, 0))
				_cyl(n, 0.18, 0.1, c.darkened(0.25), Vector3(i * 0.4 - 0.4, h * 0.6, 0))
				Weapons.ball(n, 0.14, c.lightened(i * 0.04), Vector3(i * 0.4 - 0.4, h, 0))
			_bar(n, Vector3(-0.4, 0.8, 0), Vector3(0.4, 1.6, -0.05), 0.12, c.darkened(0.1))
		"flag":
			_cyl(n, 0.045, 2.1, Color(0.7, 0.71, 0.8), Vector3.ZERO)
			var s := Sketch.new()
			s.rect(0.0, 1.35, 1.15, 0.7, Color(0.62, 0.48, 0.78), Color(0.48, 0.36, 0.66))
			s.up()
			s.disc(Vector2(0.57, 1.7), 0.2, Color(0.86, 0.86, 0.94))
			n.add_child(s.mesh())
		"rover":
			var c := Color(0.6, 0.62, 0.72)
			_box(n, Vector3(1.5, 0.3, 0.5), c, Vector3(0, 0.45, 0))
			_box(n, Vector3(1.2, 0.04, 0.6), Color(0.3, 0.36, 0.58), Vector3(-0.1, 0.85, 0), 6.0)
			_bar(n, Vector3(0.55, 0.7, 0), Vector3(0.55, 1.35, 0), 0.06, c.darkened(0.2))
			_box(n, Vector3(0.3, 0.16, 0.2), c.lightened(0.1), Vector3(0.6, 1.32, 0))
			for x: float in [-0.6, 0.0, 0.6]:
				_round(n, 0.24, 0.16, Color(0.28, 0.28, 0.38), Vector3(x, 0.24, 0.25))
				_round(n, 0.1, 0.03, c, Vector3(x, 0.24, 0.35))
		"lander":
			var c := Color(0.66, 0.6, 0.5)
			_cyl(n, 0.62, 0.5, c, Vector3(0, 0.5, 0), 0.62)
			_cyl(n, 0.5, 0.55, Color(0.62, 0.64, 0.74), Vector3(0, 1.0, 0), 0.26)
			_round(n, 0.14, 0.05, Color(0.42, 0.68, 0.8), Vector3(0, 1.25, 0.4))
			for s: float in [-1.0, 1.0]:
				_bar(n, Vector3(s * 0.45, 0.75, 0.1), Vector3(s * 0.95, 0.05, 0.1), 0.07, Color(0.45, 0.46, 0.56))
				_box(n, Vector3(0.34, 0.06, 0.3), Color(0.45, 0.46, 0.56), Vector3(s * 0.95, 0, 0.1))
			_cyl(n, 0.24, 0.28, Color(0.32, 0.32, 0.42), Vector3(0, 0.22, 0), 0.1)
		"rocks":
			for i in 3:
				var r := rng.randf_range(0.2, 0.42)
				Weapons.ball(n, r, Color(0.44, 0.44, 0.54), Vector3((i - 1) * 0.5, r * 0.4, 0), Vector3(1.2, 0.8, 0.8))


## Dark shapes in the bottom corners, near the camera, so the fight has a front
## as well as a back. They stay below where anyone can stand.
static func frame(theme: String, dark: Color, rng: RandomNumberGenerator) -> MeshInstance3D:
	var s := Sketch.new()
	var c := dark.darkened(0.55)
	for side: float in [-1.0, 1.0]:
		var at := func(x: float, y: float) -> Vector2: return Vector2(side * x, y)
		match theme:
			"forest", "night":
				for i in 26:
					var x := 11.5 + i * 0.42
					var h := (0.7 + (x - 11.5) * 0.2) * rng.randf_range(0.7, 1.25)
					s.line(at.call(x, -7.5), at.call(x + rng.randf_range(-0.5, 0.2), -5.0 + h), 0.42, c, 0.03)
				if theme == "night":
					for i in 3:
						# Bamboo.
						var x := 17.6 + i * 0.9
						for k in 5:
							s.rect(side * x - 0.13, -7.0 + k * 1.3, 0.26, 1.22, c.lightened(0.05))
			"ice":
				for i in 7:
					s.disc(at.call(13.5 + i * 1.3, -6.4 + i * 0.12), 1.8, Color(0.78, 0.88, 0.97), Color(0.6, 0.76, 0.92), 26)
			"canyon", "lava", "space":
				for i in 7:
					var x := 12.0 + i * 1.5
					var h := rng.randf_range(0.4, 1.4) + i * 0.28
					s.poly([at.call(x - 1.4, -8), at.call(x - 0.5, -5.2 + h * 0.6), at.call(x + 0.2, -5.0 + h), at.call(x + 0.9, -5.3 + h * 0.5), at.call(x + 1.7, -8)], c.lightened(0.07), c)
			"candy":
				for i in 7:
					s.disc(at.call(13.0 + i * 1.4, -6.3 + i * 0.12), 1.7, Color(0.86, 0.5, 0.72), Color(0.7, 0.36, 0.62), 26)
			"day", "sunset":
				s.lattice(at.call(14.88, -4.45), at.call(24.0, -3.9), 0.7, 0.13, c)
				for x: float in [15.0, 18.6]:
					s.rect(side * x - 0.12, -8.0, 0.24, 4.4, c)
			"factory":
				for k in 3:
					s.rect(side * 18.0 - 6.0, -4.9 - k * 0.9, 12.0, 0.6, c.lightened(0.1), c)
				for i in 3:
					s.rect(side * (14.0 + i * 2.6) - 0.2, -7.4, 0.4, 3.3, c.lightened(0.05))
	return s.mesh()
