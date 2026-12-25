class_name Weapons
## Every weapon in the game, and the code that builds their models.

## "kick" is how hard the gun jumps in the hand, "flash" the size of the muzzle
## flash, "shell" what it spits out, and "rack" the sound of making it ready.
const DEFS := {
	"pistol": {"name": "Pistol", "ammo": 12, "rate": 0.17, "damage": 11.0, "speed": 58.0, "spread": 1.5, "kick": 0.8, "flash": 0.75, "shell": "brass",
		"rack": "cock", "recoil": 1.8, "knock": 5.0, "sfx": "pistol", "shot": "bullet", "weight": 10},
	"revolver": {"name": "Magnum", "ammo": 6, "rate": 0.42, "damage": 24.0, "speed": 66.0, "spread": 0.8, "kick": 1.7, "flash": 1.15, "shell": "",
		"rack": "cock", "recoil": 5.0, "knock": 11.0, "sfx": "revolver", "shot": "bullet", "weight": 7},
	"uzi": {"name": "Submachine Gun", "ammo": 32, "rate": 0.068, "damage": 5.0, "speed": 54.0, "spread": 6.0, "auto": true, "kick": 0.55, "flash": 0.65, "shell": "brass",
		"rack": "cock", "recoil": 1.0, "knock": 3.0, "sfx": "uzi", "shot": "bullet", "weight": 10},
	"rifle": {"name": "Assault Rifle", "ammo": 24, "rate": 0.105, "damage": 8.5, "speed": 68.0, "spread": 2.4, "auto": true, "kick": 0.8, "flash": 0.95, "shell": "brass",
		"rack": "cock", "recoil": 1.9, "knock": 4.5, "sfx": "rifle", "shot": "bullet", "weight": 9},
	"shotgun": {"name": "Pump Shotgun", "ammo": 6, "rate": 0.62, "damage": 7.0, "speed": 48.0, "spread": 9.0, "pellets": 8, "kick": 2.0, "flash": 1.5, "shell": "red",
		"rack": "pump", "recoil": 10.0, "knock": 4.5, "sfx": "shotgun", "shot": "bullet", "life": 0.28, "weight": 10},
	"sniper": {"name": "Sniper Rifle", "ammo": 5, "rate": 0.95, "damage": 42.0, "speed": 120.0, "spread": 0.0, "kick": 2.0, "flash": 1.4, "shell": "brass",
		"rack": "bolt", "recoil": 8.0, "knock": 14.0, "sfx": "sniper", "shot": "bullet", "weight": 6},
	"minigun": {"name": "Minigun", "ammo": 90, "rate": 0.036, "damage": 4.0, "speed": 60.0, "spread": 5.0, "auto": true, "kick": 0.45, "flash": 1.0, "shell": "brass",
		"rack": "pump", "recoil": 1.35, "knock": 2.6, "sfx": "minigun", "shot": "bullet", "weight": 5},
	"rocket": {"name": "Rocket Launcher", "ammo": 4, "rate": 0.8, "damage": 34.0, "speed": 23.0, "spread": 0.0, "kick": 1.6, "flash": 1.6, "shell": "", "back_blast": true,
		"rack": "pump", "recoil": 6.0, "knock": 10.0, "sfx": "rocket", "shot": "rocket", "weight": 8},
	"rail": {"name": "Rail Gun", "ammo": 4, "rate": 0.9, "damage": 38.0, "speed": 0.0, "spread": 0.0, "kick": 1.6, "flash": 1.3, "tint": Color(0.5, 0.95, 1), "shell": "",
		"rack": "bolt", "recoil": 9.0, "knock": 15.0, "sfx": "rail", "shot": "rail", "weight": 6},
	"glove": {"name": "Boxing Glove Cannon", "ammo": 7, "rate": 0.55, "damage": 13.0, "speed": 26.0, "spread": 0.0, "kick": 1.4, "flash": 0.0, "shell": "",
		"rack": "pump", "recoil": 4.0, "knock": 24.0, "sfx": "glove", "shot": "glove", "weight": 7},
	"chicken": {"name": "Chicken Launcher", "ammo": 6, "rate": 0.55, "damage": 26.0, "speed": 18.0, "spread": 3.0, "kick": 1.2, "flash": 0.8, "shell": "",
		"rack": "pump", "recoil": 3.0, "knock": 10.0, "sfx": "launcher", "shot": "chicken", "weight": 8},
	"banana": {"name": "Banana Blaster", "ammo": 12, "rate": 0.25, "damage": 6.0, "speed": 21.0, "spread": 5.0, "kick": 0.7, "flash": 0.0, "shell": "",
		"rack": "cock", "recoil": 1.0, "knock": 4.0, "sfx": "launcher", "shot": "banana", "weight": 6},
	"blackhole": {"name": "Black Hole Gun", "ammo": 2, "rate": 1.2, "damage": 30.0, "speed": 11.0, "spread": 0.0, "kick": 1.4, "flash": 1.2, "tint": Color(0.8, 0.4, 1), "shell": "",
		"rack": "bolt", "recoil": 4.0, "knock": 10.0, "sfx": "rail", "shot": "blackhole", "weight": 4},
	"saw": {"name": "Saw Slinger", "ammo": 8, "rate": 0.4, "damage": 20.0, "speed": 25.0, "spread": 1.0, "kick": 0.9, "flash": 0.0, "shell": "",
		"rack": "pump", "recoil": 2.0, "knock": 8.0, "sfx": "sawgun", "shot": "saw", "weight": 7},
	"bat": {"name": "Baseball Bat", "melee": true, "ammo": 14, "damage": 17.0, "sfx": "bat", "length": 0.95, "weight": 8},
	"pan": {"name": "Frying Pan", "melee": true, "ammo": 16, "damage": 15.0, "sfx": "pan", "length": 0.7, "weight": 8},
	"fish": {"name": "Giant Salmon", "melee": true, "ammo": 14, "damage": 14.0, "sfx": "fish", "length": 1.1,
		"force": 1.5, "weight": 7},
	"loot": {"name": "Bag of Loot", "melee": true, "ammo": 999, "damage": 17.0, "sfx": "cash", "length": 0.7,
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
## Guns carry a "Muzzle" marker and an "Eject" marker. A "Slide" part jerks back
## with each shot, a "Pump" part is worked after it, and "Barrels" spin.
static func model(id: String) -> Node3D:
	var n := Node3D.new()
	var steel := Color(0.36, 0.38, 0.44)
	var dark := Color(0.15, 0.155, 0.19)
	var black := Color(0.075, 0.08, 0.1)
	var shine := Color(0.68, 0.71, 0.78)
	var wood := Color(0.5, 0.27, 0.12)
	var tan := Color(0.55, 0.47, 0.33)
	var brass := Color(0.95, 0.72, 0.28)
	var tip := 0.4
	var line := 0.1  # height of the barrel
	var eject := 0.1
	match id:
		"pistol":
			_grip(n, 0.24, black, -14)
			box(n, Vector3(0.44, 0.06, 0.075), dark, Vector3(0.15, 0.055, 0))
			_trigger(n, 0.1, 0.0, dark)
			var slide := _named(n, "Slide")
			box(slide, Vector3(0.5, 0.085, 0.085), steel, Vector3(0.16, 0.125, 0))
			for i in 4:
				box(slide, Vector3(0.012, 0.07, 0.09), black, Vector3(-0.06 + i * 0.028, 0.125, 0))
			box(slide, Vector3(0.1, 0.03, 0.09), black, Vector3(0.17, 0.15, 0))
			box(slide, Vector3(0.02, 0.03, 0.02), black, Vector3(0.38, 0.18, 0))
			box(slide, Vector3(0.03, 0.03, 0.05), black, Vector3(-0.06, 0.18, 0))
			tube(n, 0.022, 0.06, black, Vector3(0.43, 0.13, 0))
			tip = 0.47
			line = 0.13
		"revolver":
			_grip(n, 0.25, wood, -22)
			box(n, Vector3(0.24, 0.13, 0.07), shine, Vector3(0.1, 0.1, 0))
			_trigger(n, 0.1, -0.005, shine)
			var drum := tube(n, 0.075, 0.15, steel, Vector3(0.13, 0.11, 0))
			drum.name = "Drum"
			for i in 6:
				var a := i * TAU / 6.0
				tube(n, 0.018, 0.16, black, Vector3(0.13, 0.11 + sin(a) * 0.05, cos(a) * 0.05))
			tube(n, 0.036, 0.42, shine, Vector3(0.42, 0.14, 0))
			box(n, Vector3(0.4, 0.03, 0.035), shine, Vector3(0.41, 0.19, 0))
			tube(n, 0.02, 0.3, steel, Vector3(0.36, 0.085, 0))
			box(n, Vector3(0.03, 0.04, 0.02), Color(1, 0.35, 0.1), Vector3(0.6, 0.215, 0))
			box(n, Vector3(0.05, 0.07, 0.025), dark, Vector3(-0.03, 0.19, 0), Vector3(0, 0, 30))
			tip = 0.65
			line = 0.14
		"uzi":
			_grip(n, 0.24, black, -4)
			box(n, Vector3(0.075, 0.34, 0.055), steel, Vector3(0.005, -0.2, 0), Vector3(0, 0, -4))
			box(n, Vector3(0.56, 0.13, 0.1), dark, Vector3(0.12, 0.1, 0))
			box(n, Vector3(0.5, 0.03, 0.06), steel, Vector3(0.12, 0.175, 0))
			_trigger(n, 0.11, 0.0, black)
			box(n, Vector3(0.12, 0.1, 0.085), black, Vector3(0.3, 0.02, 0))
			var bolt := _named(n, "Slide")
			box(bolt, Vector3(0.05, 0.06, 0.05), shine, Vector3(0.14, 0.21, 0))
			tube(n, 0.034, 0.16, steel, Vector3(0.47, 0.1, 0))
			tube(n, 0.045, 0.05, black, Vector3(0.53, 0.1, 0))
			box(n, Vector3(0.3, 0.025, 0.03), steel, Vector3(-0.28, 0.13, 0))
			box(n, Vector3(0.03, 0.18, 0.05), steel, Vector3(-0.42, 0.06, 0))
			box(n, Vector3(0.03, 0.05, 0.03), black, Vector3(0.36, 0.2, 0))
			tip = 0.58
		"rifle":
			_grip(n, 0.23, black, -20)
			box(n, Vector3(0.46, 0.12, 0.09), dark, Vector3(0.12, 0.09, 0))
			box(n, Vector3(0.44, 0.06, 0.075), steel, Vector3(0.12, 0.165, 0))
			_trigger(n, 0.1, 0.0, black)
			box(n, Vector3(0.1, 0.16, 0.055), steel, Vector3(0.24, -0.03, 0), Vector3(0, 0, 8))
			box(n, Vector3(0.1, 0.14, 0.055), steel, Vector3(0.275, -0.15, 0), Vector3(0, 0, 20))
			box(n, Vector3(0.36, 0.1, 0.1), tan, Vector3(0.52, 0.12, 0))
			for i in 4:
				box(n, Vector3(0.045, 0.03, 0.105), dark, Vector3(0.41 + i * 0.075, 0.14, 0))
			tube(n, 0.025, 0.36, steel, Vector3(0.82, 0.12, 0))
			tube(n, 0.04, 0.1, black, Vector3(0.98, 0.12, 0))
			box(n, Vector3(0.02, 0.12, 0.03), black, Vector3(0.74, 0.19, 0))
			tube(n, 0.05, 0.3, steel, Vector3(-0.2, 0.11, 0))
			box(n, Vector3(0.24, 0.17, 0.07), tan, Vector3(-0.32, 0.06, 0), Vector3(0, 0, 6))
			box(n, Vector3(0.03, 0.21, 0.075), black, Vector3(-0.45, 0.04, 0), Vector3(0, 0, 6))
			box(n, Vector3(0.1, 0.03, 0.05), black, Vector3(0.1, 0.21, 0))
			tube(n, 0.045, 0.2, black, Vector3(0.12, 0.255, 0))
			ball(n, 0.035, Color(1, 0.15, 0.1), Vector3(0.225, 0.255, 0), Vector3(0.3, 1, 1), 1.0)
			var charge := _named(n, "Slide")
			box(charge, Vector3(0.05, 0.03, 0.12), shine, Vector3(0.16, 0.17, 0.02))
			tip = 1.05
			line = 0.12
		"shotgun":
			_grip(n, 0.18, wood, -38)
			box(n, Vector3(0.3, 0.14, 0.085), wood, Vector3(-0.26, 0.0, 0), Vector3(0, 0, 14))
			box(n, Vector3(0.035, 0.17, 0.09), black, Vector3(-0.41, -0.04, 0), Vector3(0, 0, 14))
			box(n, Vector3(0.34, 0.14, 0.095), steel, Vector3(0.1, 0.09, 0))
			box(n, Vector3(0.12, 0.05, 0.1), black, Vector3(0.12, 0.12, 0.004))
			_trigger(n, 0.06, 0.0, black)
			tube(n, 0.036, 0.78, dark, Vector3(0.64, 0.135, 0))
			tube(n, 0.032, 0.6, steel, Vector3(0.55, 0.06, 0))
			tube(n, 0.045, 0.04, black, Vector3(0.86, 0.06, 0))
			ball(n, 0.018, brass, Vector3(1.0, 0.18, 0))
			var pump := _named(n, "Pump")
			tube(pump, 0.06, 0.26, wood, Vector3(0.56, 0.06, 0))
			for i in 4:
				tube(pump, 0.064, 0.018, wood.darkened(0.4), Vector3(0.47 + i * 0.06, 0.06, 0))
			tip = 1.04
			line = 0.135
		"sniper":
			_grip(n, 0.2, black, -24)
			box(n, Vector3(0.62, 0.1, 0.085), Color(0.27, 0.34, 0.24), Vector3(0.12, 0.05, 0))
			box(n, Vector3(0.36, 0.15, 0.075), Color(0.27, 0.34, 0.24), Vector3(-0.33, 0.02, 0), Vector3(0, 0, 7))
			box(n, Vector3(0.2, 0.05, 0.08), Color(0.2, 0.26, 0.18), Vector3(-0.3, 0.12, 0))
			box(n, Vector3(0.035, 0.2, 0.085), black, Vector3(-0.51, 0.0, 0), Vector3(0, 0, 7))
			tube(n, 0.045, 0.4, steel, Vector3(0.12, 0.125, 0))
			_trigger(n, 0.06, -0.01, black)
			box(n, Vector3(0.12, 0.1, 0.05), black, Vector3(0.2, -0.04, 0))
			tube(n, 0.026, 0.9, dark, Vector3(0.75, 0.125, 0))
			box(n, Vector3(0.13, 0.07, 0.085), black, Vector3(1.22, 0.125, 0))
			tube(n, 0.045, 0.34, black, Vector3(0.12, 0.25, 0))
			tube(n, 0.045, 0.1, black, Vector3(0.33, 0.25, 0), 0.068)
			tube(n, 0.06, 0.06, black, Vector3(-0.07, 0.25, 0))
			ball(n, 0.055, Color(0.35, 0.8, 1), Vector3(0.385, 0.25, 0), Vector3(0.25, 1, 1), 0.6)
			for x: float in [0.03, 0.22]:
				box(n, Vector3(0.04, 0.09, 0.04), steel, Vector3(x, 0.19, 0))
			for z: float in [-1.0, 1.0]:
				box(n, Vector3(0.025, 0.26, 0.025), steel, Vector3(0.62, -0.02, z * 0.05), Vector3(z * 18, 0, 14))
			var bolt := _named(n, "Pump")
			box(bolt, Vector3(0.03, 0.03, 0.12), shine, Vector3(-0.03, 0.12, 0.08))
			ball(bolt, 0.03, shine, Vector3(-0.03, 0.1, 0.15))
			tip = 1.3
			line = 0.125
		"minigun":
			box(n, Vector3(0.34, 0.24, 0.2), dark, Vector3(0.05, 0.05, 0))
			box(n, Vector3(0.36, 0.05, 0.05), black, Vector3(0.08, 0.26, 0))
			for x: float in [-0.08, 0.24]:
				box(n, Vector3(0.04, 0.12, 0.05), black, Vector3(x, 0.2, 0))
			tube(n, 0.15, 0.12, Color(0.85, 0.62, 0.12), Vector3(0.28, 0.05, 0))
			tube(n, 0.13, 0.12, steel, Vector3(-0.18, 0.05, 0), 0.09)
			var turn := _named(n, "Barrels")
			turn.position = Vector3(0, 0.05, 0)
			for i in 6:
				var a := i * TAU / 6.0
				tube(turn, 0.027, 0.78, steel, Vector3(0.72, sin(a) * 0.082, cos(a) * 0.082))
			tube(turn, 0.12, 0.045, dark, Vector3(0.6, 0, 0))
			tube(turn, 0.12, 0.06, dark, Vector3(1.0, 0, 0))
			# The belt of bullets.
			for i in 7:
				box(n, Vector3(0.035, 0.09, 0.11), brass, Vector3(0.02 + sin(i * 0.5) * 0.05, -0.1 - i * 0.05, 0.05), Vector3(0, 0, 80))
			box(n, Vector3(0.24, 0.2, 0.17), Color(0.3, 0.36, 0.22), Vector3(-0.02, -0.48, 0))
			tip = 1.14
			line = 0.05
		"rocket":
			_grip(n, 0.22, black, -10)
			_trigger(n, 0.09, 0.0, black)
			var green := Color(0.33, 0.42, 0.24)
			tube(n, 0.095, 1.15, green, Vector3(0.1, 0.17, 0))
			tube(n, 0.105, 0.05, dark, Vector3(0.3, 0.17, 0))
			tube(n, 0.105, 0.05, dark, Vector3(-0.1, 0.17, 0))
			tube(n, 0.1, 0.16, dark, Vector3(-0.53, 0.17, 0), 0.095).rotation_degrees.y = 0
			tube(n, 0.17, 0.16, dark, Vector3(-0.6, 0.17, 0), 0.1)
			tube(n, 0.1, 0.1, dark, Vector3(0.7, 0.17, 0), 0.12)
			tube(n, 0.085, 0.2, Color(0.75, 0.2, 0.15), Vector3(0.78, 0.17, 0), 0.02)
			box(n, Vector3(0.12, 0.1, 0.05), black, Vector3(0.12, 0.31, 0.05))
			box(n, Vector3(0.09, 0.2, 0.06), black, Vector3(0.38, 0.02, 0))
			box(n, Vector3(0.2, 0.08, 0.1), black, Vector3(-0.22, 0.06, 0))
			tip = 0.9
			line = 0.17
		"rail":
			_grip(n, 0.22, black, -16)
			_trigger(n, 0.1, 0.0, black)
			var white := Color(0.86, 0.89, 0.95)
			box(n, Vector3(0.44, 0.2, 0.13), white, Vector3(0.06, 0.12, 0))
			box(n, Vector3(0.24, 0.12, 0.1), dark, Vector3(-0.26, 0.09, 0), Vector3(0, 0, 8))
			box(n, Vector3(0.9, 0.045, 0.1), white, Vector3(0.68, 0.19, 0))
			box(n, Vector3(0.9, 0.045, 0.1), white, Vector3(0.68, 0.04, 0))
			box(n, Vector3(0.86, 0.03, 0.03), Color(0.25, 0.9, 1), Vector3(0.68, 0.115, 0), Vector3.ZERO, 1.6)
			for i in 5:
				box(n, Vector3(0.05, 0.21, 0.12), dark, Vector3(0.36 + i * 0.18, 0.115, 0))
				box(n, Vector3(0.02, 0.05, 0.125), Color(0.25, 0.9, 1), Vector3(0.36 + i * 0.18, 0.115, 0), Vector3.ZERO, 1.6)
			tube(n, 0.05, 0.2, Color(0.25, 0.9, 1), Vector3(-0.02, 0.27, 0), -1.0, 0.9)
			tube(n, 0.056, 0.03, dark, Vector3(-0.11, 0.27, 0))
			tube(n, 0.056, 0.03, dark, Vector3(0.07, 0.27, 0))
			tip = 1.16
			line = 0.115
		"glove":
			_grip(n, 0.22, black, -14)
			_trigger(n, 0.1, 0.0, black)
			tube(n, 0.12, 0.5, Color(0.24, 0.3, 0.42), Vector3(0.14, 0.12, 0))
			tube(n, 0.15, 0.08, shine, Vector3(0.36, 0.12, 0))
			tube(n, 0.13, 0.05, brass, Vector3(-0.02, 0.12, 0))
			tube(n, 0.05, 0.26, shine, Vector3(0.14, 0.27, 0))
			box(n, Vector3(0.24, 0.12, 0.08), black, Vector3(-0.22, 0.08, 0), Vector3(0, 0, 8))
			for i in 4:
				tube(n, 0.08, 0.02, shine, Vector3(0.44 + i * 0.045, 0.12, 0))
			ball(n, 0.17, Color(0.85, 0.12, 0.14), Vector3(0.72, 0.12, 0), Vector3(1.15, 1, 1))
			ball(n, 0.075, Color(0.85, 0.12, 0.14), Vector3(0.66, 0.26, 0.06))
			tube(n, 0.1, 0.06, Color(0.95, 0.95, 0.95), Vector3(0.59, 0.12, 0))
			tip = 0.9
			line = 0.12
		"chicken":
			_grip(n, 0.22, black, -14)
			_trigger(n, 0.08, 0.0, black)
			box(n, Vector3(0.28, 0.14, 0.1), dark, Vector3(0.04, 0.1, 0))
			tube(n, 0.15, 0.24, steel, Vector3(0.24, 0.09, 0))
			for i in 6:
				var a := i * TAU / 6.0
				tube(n, 0.04, 0.25, black, Vector3(0.24, 0.09 + sin(a) * 0.095, cos(a) * 0.095))
			tube(n, 0.085, 0.3, dark, Vector3(0.5, 0.14, 0))
			tube(n, 0.1, 0.05, black, Vector3(0.65, 0.14, 0))
			box(n, Vector3(0.28, 0.13, 0.07), wood, Vector3(-0.24, 0.05, 0), Vector3(0, 0, 10))
			# Someone is home.
			ball(n, 0.085, Color.WHITE, Vector3(0.69, 0.15, 0))
			for i in 3:
				ball(n, 0.028, Color(0.9, 0.12, 0.12), Vector3(0.66 + i * 0.035, 0.24, 0))
			tube(n, 0.035, 0.09, Color(1, 0.6, 0.1), Vector3(0.8, 0.14, 0), 0.0)
			ball(n, 0.018, Color.BLACK, Vector3(0.73, 0.175, 0.07))
			tip = 0.84
			line = 0.14
		"banana":
			_grip(n, 0.22, wood, -14)
			_trigger(n, 0.1, 0.0, black)
			var skin := Color(0.98, 0.8, 0.18)
			box(n, Vector3(0.4, 0.13, 0.09), skin, Vector3(0.12, 0.1, 0))
			box(n, Vector3(0.36, 0.03, 0.1), black, Vector3(0.12, 0.04, 0))
			tube(n, 0.05, 0.34, skin, Vector3(0.44, 0.13, 0))
			tube(n, 0.065, 0.06, dark, Vector3(0.6, 0.13, 0))
			box(n, Vector3(0.26, 0.09, 0.07), skin, Vector3(-0.2, 0.08, 0), Vector3(0, 0, 10))
			for i in 3:
				var b := tube(n, 0.04, 0.2, skin.lightened(0.15), Vector3(0.18 + i * 0.06, -0.1 - absf(i - 1) * 0.0, (i - 1) * 0.05), 0.02)
				b.rotation_degrees = Vector3(0, 0, -180 + 14 * i)
			tube(n, 0.03, 0.18, black, Vector3(0.12, 0.2, 0))
			tip = 0.64
			line = 0.13
		"blackhole":
			_grip(n, 0.22, black, -14)
			_trigger(n, 0.1, 0.0, black)
			var purple := Color(0.32, 0.2, 0.5)
			box(n, Vector3(0.42, 0.18, 0.13), purple, Vector3(0.08, 0.12, 0))
			box(n, Vector3(0.2, 0.1, 0.09), dark, Vector3(-0.22, 0.09, 0), Vector3(0, 0, 8))
			tube(n, 0.06, 0.2, Color(0.8, 0.35, 1), Vector3(0.06, 0.26, 0), -1.0, 0.9)
			for i in 3:
				var a := i * TAU / 3.0 + 0.5
				box(n, Vector3(0.4, 0.04, 0.05), shine, Vector3(0.48, 0.12 + sin(a) * 0.15, cos(a) * 0.15), Vector3(0, 0, sin(a) * 8))
			tube(n, 0.19, 0.035, Color(0.8, 0.35, 1), Vector3(0.4, 0.12, 0), -1.0, 1.0)
			ball(n, 0.11, Color(0.02, 0.0, 0.05), Vector3(0.54, 0.12, 0))
			tip = 0.72
			line = 0.12
		"saw":
			_grip(n, 0.22, black, -14)
			_trigger(n, 0.1, 0.0, black)
			var orange := Color(0.9, 0.38, 0.08)
			box(n, Vector3(0.4, 0.18, 0.15), orange, Vector3(0.02, 0.12, 0))
			for i in 3:
				box(n, Vector3(0.03, 0.12, 0.155), black, Vector3(-0.1 + i * 0.06, 0.12, 0))
			box(n, Vector3(0.24, 0.035, 0.05), black, Vector3(0.0, 0.26, 0))
			box(n, Vector3(0.5, 0.05, 0.05), steel, Vector3(0.42, 0.12, -0.07))
			box(n, Vector3(0.5, 0.05, 0.05), steel, Vector3(0.42, 0.12, 0.07))
			saw_disc(n, 0.21, Vector3(0.52, 0.12, 0))
			tip = 0.78
			line = 0.12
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
			for x: float in [0.3, 0.42, 0.54]:
				var coin := tube(n, 0.06, 0.03, Color(1, 0.8, 0.25), Vector3(x, 0.3, 0.05), -1.0, 0.25)
				coin.rotation_degrees = Vector3(70, 0, x * 90.0)
	if not DEFS[id].get("melee", false):
		var m := Marker3D.new()
		m.name = "Muzzle"
		m.position = Vector3(tip, line, 0)
		n.add_child(m)
		var e := Marker3D.new()
		e.name = "Eject"
		e.position = Vector3(eject, line + 0.05, 0.06)
		n.add_child(e)
	return n


static func _named(root: Node3D, called: String) -> Node3D:
	var part := Node3D.new()
	part.name = called
	root.add_child(part)
	return part


static func _grip(n: Node3D, length: float, color: Color, lean: float) -> void:
	box(n, Vector3(0.1, length, 0.07), color, Vector3(-0.01, 0.06 - length * 0.5, 0), Vector3(0, 0, lean))


static func _trigger(n: Node3D, x: float, y: float, color: Color) -> void:
	box(n, Vector3(0.11, 0.018, 0.03), color, Vector3(x, y - 0.045, 0))
	box(n, Vector3(0.018, 0.06, 0.03), color, Vector3(x + 0.055, y - 0.015, 0))
	box(n, Vector3(0.018, 0.045, 0.02), color, Vector3(x, y - 0.012, 0), Vector3(0, 0, 15))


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
