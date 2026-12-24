class_name Weapons
## Every weapon in the game, and the code that builds their models.

const DEFS := {
	"pistol": {"name": "Pistol", "ammo": 12, "rate": 0.17, "damage": 11.0, "speed": 48.0, "spread": 1.5,
		"recoil": 1.5, "knock": 5.0, "sfx": "pistol", "shot": "bullet", "weight": 10},
	"uzi": {"name": "Uzi", "ammo": 40, "rate": 0.065, "damage": 5.0, "speed": 46.0, "spread": 6.0, "auto": true,
		"recoil": 0.9, "knock": 3.0, "sfx": "uzi", "shot": "bullet", "weight": 10},
	"shotgun": {"name": "Shotgun", "ammo": 6, "rate": 0.6, "damage": 7.0, "speed": 42.0, "spread": 9.0, "pellets": 8,
		"recoil": 10.0, "knock": 4.5, "sfx": "shotgun", "shot": "bullet", "life": 0.28, "weight": 10},
	"minigun": {"name": "Minigun", "ammo": 120, "rate": 0.035, "damage": 4.0, "speed": 52.0, "spread": 5.0, "auto": true,
		"recoil": 1.35, "knock": 2.6, "sfx": "uzi", "shot": "bullet", "weight": 5},
	"rocket": {"name": "Rocket Launcher", "ammo": 4, "rate": 0.8, "damage": 34.0, "speed": 21.0, "spread": 0.0,
		"recoil": 6.0, "knock": 10.0, "sfx": "rocket", "shot": "rocket", "weight": 8},
	"rail": {"name": "Rail Gun", "ammo": 4, "rate": 0.9, "damage": 38.0, "speed": 0.0, "spread": 0.0,
		"recoil": 9.0, "knock": 15.0, "sfx": "rail", "shot": "rail", "weight": 6},
	"glove": {"name": "Boxing Glove Cannon", "ammo": 7, "rate": 0.55, "damage": 13.0, "speed": 26.0, "spread": 0.0,
		"recoil": 4.0, "knock": 24.0, "sfx": "glove", "shot": "glove", "weight": 9},
	"chicken": {"name": "Chicken Launcher", "ammo": 6, "rate": 0.55, "damage": 26.0, "speed": 17.0, "spread": 3.0,
		"recoil": 3.0, "knock": 10.0, "sfx": "cluck", "shot": "chicken", "weight": 9},
	"banana": {"name": "Banana Blaster", "ammo": 12, "rate": 0.25, "damage": 6.0, "speed": 20.0, "spread": 5.0,
		"recoil": 1.0, "knock": 4.0, "sfx": "squish", "shot": "banana", "weight": 8},
	"blackhole": {"name": "Black Hole Gun", "ammo": 2, "rate": 1.2, "damage": 30.0, "speed": 11.0, "spread": 0.0,
		"recoil": 4.0, "knock": 10.0, "sfx": "rail", "shot": "blackhole", "weight": 4},
	"saw": {"name": "Saw Slinger", "ammo": 8, "rate": 0.4, "damage": 20.0, "speed": 24.0, "spread": 1.0,
		"recoil": 2.0, "knock": 8.0, "sfx": "saw", "shot": "saw", "weight": 8},
	"bat": {"name": "Baseball Bat", "melee": true, "ammo": 14, "damage": 17.0, "sfx": "bat", "length": 0.95, "weight": 8},
	"pan": {"name": "Frying Pan", "melee": true, "ammo": 16, "damage": 15.0, "sfx": "pan", "length": 0.7, "weight": 8},
	"fish": {"name": "Giant Salmon", "melee": true, "ammo": 14, "damage": 14.0, "sfx": "fish", "length": 1.1,
		"force": 1.5, "weight": 7},
	"loot": {"name": "Bag of Loot", "melee": true, "ammo": 999, "damage": 17.0, "sfx": "glove", "length": 0.7,
		"force": 1.4, "weight": 0},
}


static func random_id() -> String:
	var total := 0
	for d: Dictionary in DEFS.values():
		total += int(d.weight)
	var roll := randi() % total
	for id: String in DEFS:
		roll -= int(DEFS[id].weight)
		if roll < 0:
			return id
	return "pistol"


static func _part(root: Node3D, mesh: PrimitiveMesh, color: Color, pos: Vector3, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	mesh.material = Toon.make(color, 0.02, glow)
	m.mesh = mesh
	m.position = pos
	m.rotation_degrees = rot
	root.add_child(m)
	return m


static func box(root: Node3D, size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _part(root, b, color, pos, rot, glow)


## A cylinder lying along the x axis.
static func tube(root: Node3D, radius: float, length: float, color: Color, pos: Vector3, end_radius := -1.0, glow := 0.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius if end_radius < 0.0 else end_radius
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 16
	c.rings = 1
	return _part(root, c, color, pos, Vector3(0, 0, -90), glow)


static func ball(root: Node3D, radius: float, color: Color, pos: Vector3, stretch := Vector3.ONE, glow := 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 20
	s.rings = 10
	var m := _part(root, s, color, pos, Vector3.ZERO, glow)
	m.scale = stretch
	return m


## Builds a model with its grip at the origin, pointing along +x.
## Guns carry a "Muzzle" marker.
static func model(id: String) -> Node3D:
	var n := Node3D.new()
	var dark := Color(0.2, 0.2, 0.27)
	var grey := Color(0.5, 0.52, 0.6)
	var tip := 0.4
	match id:
		"pistol":
			box(n, Vector3(0.36, 0.1, 0.08), grey, Vector3(0.14, 0.07, 0))
			box(n, Vector3(0.1, 0.2, 0.07), dark, Vector3(0, -0.04, 0), Vector3(0, 0, -12))
			tip = 0.34
		"uzi":
			box(n, Vector3(0.42, 0.13, 0.1), dark, Vector3(0.12, 0.08, 0))
			box(n, Vector3(0.09, 0.3, 0.07), grey, Vector3(0.06, -0.1, 0))
			tube(n, 0.03, 0.16, grey, Vector3(0.4, 0.09, 0))
			tip = 0.5
		"shotgun":
			box(n, Vector3(0.34, 0.12, 0.09), Color(0.6, 0.33, 0.15), Vector3(-0.2, 0.0, 0), Vector3(0, 0, 12))
			tube(n, 0.045, 0.72, dark, Vector3(0.34, 0.08, 0))
			box(n, Vector3(0.2, 0.1, 0.1), Color(0.6, 0.33, 0.15), Vector3(0.36, 0.0, 0))
			tip = 0.72
		"minigun":
			tube(n, 0.15, 0.36, Color(0.95, 0.7, 0.15), Vector3(0.08, 0.02, 0))
			for i in 4:
				var a := i * TAU / 4.0
				tube(n, 0.035, 0.6, grey, Vector3(0.52, 0.02 + sin(a) * 0.07, cos(a) * 0.07))
			tube(n, 0.12, 0.06, dark, Vector3(0.72, 0.02, 0))
			tip = 0.86
		"rocket":
			tube(n, 0.12, 1.0, Color(0.3, 0.5, 0.3), Vector3(0.1, 0.12, 0))
			tube(n, 0.12, 0.16, dark, Vector3(0.66, 0.12, 0), 0.17)
			tube(n, 0.17, 0.16, dark, Vector3(-0.44, 0.12, 0), 0.12)
			box(n, Vector3(0.08, 0.18, 0.07), dark, Vector3(0.05, -0.05, 0))
			tip = 0.8
		"rail":
			box(n, Vector3(0.95, 0.07, 0.1), Color(0.92, 0.94, 1), Vector3(0.36, 0.15, 0))
			box(n, Vector3(0.95, 0.07, 0.1), Color(0.92, 0.94, 1), Vector3(0.36, 0.0, 0))
			box(n, Vector3(0.8, 0.05, 0.05), Color(0.2, 0.9, 1), Vector3(0.36, 0.075, 0), Vector3.ZERO, 1.2)
			box(n, Vector3(0.2, 0.24, 0.12), dark, Vector3(-0.1, 0.05, 0))
			tip = 0.9
		"glove":
			tube(n, 0.14, 0.5, Color(0.25, 0.35, 0.85), Vector3(0.1, 0.06, 0), 0.18)
			ball(n, 0.2, Color(0.95, 0.16, 0.2), Vector3(0.46, 0.06, 0))
			ball(n, 0.09, Color(0.95, 0.16, 0.2), Vector3(0.42, 0.22, 0.05))
			tip = 0.75
		"chicken":
			tube(n, 0.16, 0.55, Color(0.98, 0.8, 0.3), Vector3(0.14, 0.06, 0), 0.22)
			ball(n, 0.16, Color.WHITE, Vector3(0.44, 0.08, 0))
			ball(n, 0.05, Color(0.95, 0.2, 0.2), Vector3(0.46, 0.25, 0))
			box(n, Vector3(0.12, 0.06, 0.06), Color(1, 0.6, 0.1), Vector3(0.62, 0.08, 0))
			tip = 0.7
		"banana":
			for i in 3:
				var a := -0.5 + i * 0.5
				tube(n, 0.1 - absf(a) * 0.06, 0.32, Color(1, 0.88, 0.2), Vector3(0.05 + i * 0.22, 0.12 - absf(a) * 0.12, 0)).rotation_degrees.z = -90 + a * 50
			box(n, Vector3(0.09, 0.2, 0.07), Color(0.45, 0.3, 0.12), Vector3(0.05, -0.05, 0))
			tip = 0.62
		"blackhole":
			tube(n, 0.1, 0.6, Color(0.35, 0.2, 0.6), Vector3(0.12, 0.06, 0))
			ball(n, 0.17, Color(0.05, 0.02, 0.1), Vector3(0.5, 0.06, 0))
			tube(n, 0.24, 0.05, Color(0.8, 0.3, 1), Vector3(0.44, 0.06, 0), -1.0, 1.0)
			tip = 0.75
		"saw":
			box(n, Vector3(0.5, 0.12, 0.12), Color(0.9, 0.4, 0.1), Vector3(0.1, 0.04, 0))
			saw_disc(n, 0.24, Vector3(0.44, 0.06, 0))
			tip = 0.75
		"bat":
			tube(n, 0.035, 0.95, Color(0.86, 0.62, 0.34), Vector3(0.42, 0, 0), 0.08)
			tube(n, 0.05, 0.05, dark, Vector3(-0.07, 0, 0))
		"pan":
			tube(n, 0.035, 0.45, dark, Vector3(0.16, 0, 0))
			var p := CylinderMesh.new()
			p.top_radius = 0.25
			p.bottom_radius = 0.2
			p.height = 0.1
			_part(n, p, Color(0.28, 0.3, 0.36), Vector3(0.58, 0, 0), Vector3(90, 0, 0))
		"fish":
			ball(n, 0.2, Color(1, 0.52, 0.42), Vector3(0.55, 0, 0), Vector3(2.4, 1.0, 0.7))
			ball(n, 0.12, Color(0.75, 0.82, 0.9), Vector3(0.6, -0.07, 0), Vector3(2.8, 0.9, 1.1))
			ball(n, 0.05, Color.WHITE, Vector3(0.88, 0.06, 0.12))
			ball(n, 0.025, Color.BLACK, Vector3(0.9, 0.06, 0.17))
			box(n, Vector3(0.18, 0.18, 0.05), Color(1, 0.42, 0.35), Vector3(0.05, 0, 0), Vector3(0, 0, 45))
		"loot":
			ball(n, 0.32, Color(0.72, 0.6, 0.38), Vector3(0.42, 0, 0), Vector3(1.1, 1, 0.85))
			tube(n, 0.09, 0.2, Color(0.72, 0.6, 0.38), Vector3(0.06, 0, 0), 0.15)
			tube(n, 0.1, 0.05, Color(0.35, 0.22, 0.1), Vector3(0.12, 0, 0))
			var l := Label3D.new()
			l.text = "$"
			l.font = Fx.font
			l.font_size = 96
			l.outline_size = 12
			l.modulate = Color(0.25, 0.75, 0.3)
			l.pixel_size = 0.0045
			l.position = Vector3(0.42, 0, 0.32)
			n.add_child(l)
	if not DEFS[id].get("melee", false):
		var m := Marker3D.new()
		m.name = "Muzzle"
		m.position = Vector3(tip, 0.07, 0)
		n.add_child(m)
	return n


static func saw_disc(root: Node3D, radius: float, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	root.add_child(n)
	var c := CylinderMesh.new()
	c.top_radius = radius * 0.84
	c.bottom_radius = radius * 0.84
	c.height = 0.05
	_part(n, c, Color(0.78, 0.8, 0.88), Vector3.ZERO, Vector3(90, 0, 0))
	for i in 10:
		var a := i * TAU / 10.0
		box(n, Vector3.ONE * radius * 0.34 * Vector3(1, 1, 0.12), Color(0.78, 0.8, 0.88),
			Vector3(cos(a), sin(a), 0) * radius * 0.84, Vector3(0, 0, rad_to_deg(a) + 20))
	ball(n, radius * 0.2, Color(0.85, 0.2, 0.2), Vector3(0, 0, 0.03))
	return n
