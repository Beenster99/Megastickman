class_name Levels
## What every arena is made of.
##
## A platform is [x, top, width, height, type, options]. Types: "solid", "thin"
## (jump through from below), "ice", "bounce", "belt" (speed), "move" (dx, dy,
## period), "swing" (length, angle, period), "orbit" (r, period, phase, around
## x and top).
##
## Options for any platform:
##   hp, stuff, back   it breaks after that much damage and grows back later
##   crumble           standing on it wears it out
##   by, to            slides by "to" when the switches of group "by" are thrown
##   tucked            with "by": hidden and untouchable until it slides out
##   flip              a belt that the group turns round
##
## Other parts:
##   switches  [x, y, group, hold]: "hold" seconds until it flips back, 0 = stays
##   ropes     [x, top, length, kind, options]: "rope", "chain", "hook", "vine"; dx and period move it
##   panes     [x, y, height, stuff, hp]: walls to smash through. Not on a floor that breaks or moves
##   crates, barrels   [x, y]
##   saws      x, y, dx, dy, period, r, and "off": a group that stops them
##   balls     x, y (anchor), length, angle, period, r, kind: heavy things on chains
##   presses   x, y (where it lands), height, w, period, phase
##   lava_by   [group, metres], gravity_by [group, strength]

## Every arena is four or five storeys high. Storeys are about 3.7 m apart,
## which a double jump clears.
const ARENAS := {
	"rooftop": {"name": "High Rise", "theme": "sunset", "bounds": [-19, 19, -7, 19], "wide": true, "echo": 0.03,
		"platforms": [[0, 0, 31, 8, "solid"], [-10, 3.8, 8, 0.35, "thin"], [10, 3.8, 8, 0.35, "thin"],
			[0, 3.7, 3.6, 0.35, "move", {"dx": 0, "dy": 2.9, "period": 8.0, "lift": true}],
			[0, 7.5, 11, 0.35, "thin", {"hp": 60, "stuff": "glass", "back": 16}],
			[-14.5, 7.5, 5, 0.35, "thin"], [14.5, 7.5, 5, 0.35, "thin"], [-8.6, 11.2, 7.2, 0.35, "thin"], [8.6, 11.2, 7.2, 0.35, "thin"],
			[-8.6, 11.17, 5.0, 0.3, "thin", {"by": "a", "to": [6.1, 0], "tucked": true}], [8.6, 11.17, 5.0, 0.3, "thin", {"by": "a", "to": [-6.1, 0], "tucked": true}],
			[0, 14.9, 7, 0.35, "thin"]],
		"crates": [[-3.5, 0], [4.5, 0], [4.5, 1], [-9, 3.8], [8, 11.2]], "barrels": [[-13, 0], [11.5, 3.8]],
		"panes": [[-6.6, 0, 2.7, "glass", 18], [6.6, 0, 2.7, "glass", 18]],
		"ropes": [[-4.3, 20.5, 8.5, "hook", {"dx": 0.5, "period": 9.0}], [4.3, 20.5, 8.5, "hook", {"dx": -0.5, "period": 9.0}], [-15.6, 20.5, 8.0, "hook"], [15.6, 20.5, 8.0, "hook"]],
		"switches": [[-2.6, 14.9, "a", 0], [14.9, 7.5, "a", 0]]},
	"lava": {"name": "Lava Lounge", "theme": "lava", "bounds": [-19, 19, -6, 18], "lava": -3.0, "echo": 0.12,
		"platforms": [[-13, 0, 9, 4, "solid"], [13, 0, 9, 4, "solid"], [0, 0, 6, 4, "solid"],
			[-5.8, 3.2, 3.4, 0.4, "move", {"dx": 1.6, "dy": 0, "period": 5.0}], [5.8, 3.2, 3.4, 0.4, "move", {"dx": -1.6, "dy": 0, "period": 5.0}],
			[-12.5, 6.4, 8, 0.35, "thin"], [12.5, 6.4, 8, 0.35, "thin"], [0, 7.2, 7, 0.4, "thin", {"hp": 70, "stuff": "stone", "crumble": true, "back": 12}],
			[-7.4, 10.6, 5.4, 0.4, "thin", {"hp": 60, "stuff": "stone", "crumble": true, "back": 12}], [7.4, 10.6, 5.4, 0.4, "thin", {"hp": 60, "stuff": "stone", "crumble": true, "back": 12}],
			[0, 14.2, 7, 0.35, "thin"], [-14, 13.4, 4.6, 0.35, "thin"], [14, 13.4, 4.6, 0.35, "thin"]],
		"barrels": [[-15.5, 0], [15.5, 0]], "crates": [[-11, 6.4], [11, 6.4]],
		"ropes": [[-3.9, 20.5, 9.6, "chain"], [3.9, 20.5, 9.6, "chain"], [-10.9, 20.5, 7.4, "chain"], [10.9, 20.5, 7.4, "chain"]],
		"lava_by": ["lava", 4.4],
		"switches": [[2.6, 14.2, "lava", 8], [-14.8, 6.4, "lava", 8], [14.8, 6.4, "lava", 8]]},
	"ice": {"name": "Slippery Summit", "theme": "ice", "bounds": [-19, 19, -7, 18], "wide": true, "echo": 0.08,
		"platforms": [[0, 0, 19, 6, "ice"], [-14.4, 2.2, 6.5, 8, "ice", {"by": "a", "to": [0, 2.7]}], [14.4, 2.2, 6.5, 8, "ice", {"by": "a", "to": [0, 2.7]}],
			[-6.5, 5.8, 7, 0.4, "ice", {"hp": 50, "stuff": "ice", "crumble": true, "back": 11}], [6.5, 5.8, 7, 0.4, "ice", {"hp": 50, "stuff": "ice", "crumble": true, "back": 11}],
			[0, 9.4, 8, 0.35, "ice"], [-13.5, 9.0, 5, 0.35, "thin"], [13.5, 9.0, 5, 0.35, "thin"],
			[0, 3.0, 3.4, 0.35, "move", {"dx": 0, "dy": 2.2, "period": 7.0, "lift": true}], [-7.5, 13.0, 6, 0.35, "thin"], [7.5, 13.0, 6, 0.35, "thin"]],
		"crates": [[-3, 0], [1, 9.4]], "barrels": [[14.4, 2.2]],
		"panes": [[-5.6, 0, 2.6, "ice", 24], [5.6, 0, 2.6, "ice", 24]],
		"ropes": [[-2.9, 20.5, 8.4, "rope"], [2.9, 20.5, 8.4, "rope"], [-11.2, 20.5, 8.6, "rope"], [11.2, 20.5, 8.6, "rope"]],
		"switches": [[-2.8, 9.4, "a", 0], [8.0, 0, "a", 0]]},
	"sawmill": {"name": "The Sawmill", "theme": "forest", "bounds": [-19, 19, -6, 18], "echo": 0.05,
		"platforms": [[0, 0, 34, 6, "solid"], [-10.5, 3.8, 9, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}], [10.5, 3.8, 9, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}],
			[0, 7.4, 9, 0.35, "thin"], [-15.5, 7.4, 3.4, 0.35, "thin"], [15.5, 7.4, 3.4, 0.35, "thin"],
			[-11, 11.0, 7, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}], [11, 11.0, 7, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}], [0, 14.6, 9, 0.35, "thin"]],
		"saws": [{"x": 0, "y": 0, "dx": 6.0, "dy": 0, "period": 6.5, "r": 0.9, "off": "saws"}],
		"balls": [{"x": 0, "y": 14.2, "length": 4.6, "angle": 50, "period": 4.2, "r": 0.8, "kind": "log"}],
		"crates": [[-12, 0], [12, 0], [12, 1], [-11, 11]], "barrels": [[-15.6, 0]],
		"ropes": [[-6.3, 20.5, 13.8, "rope"], [6.3, 20.5, 13.8, "rope"]],
		"switches": [[3.3, 7.4, "saws", 0], [15.4, 0, "saws", 0]]},
	"castle": {"name": "Bouncy Castle", "theme": "candy", "bounds": [-19, 19, -7, 18], "echo": 0.04,
		"platforms": [[-12.5, 0, 9.4, 5, "solid"], [12.5, 0, 9.4, 5, "solid"], [0, -1.2, 15.7, 1.4, "bounce"],
			[-13, 4.0, 7, 0.35, "thin"], [13, 4.0, 7, 0.35, "thin"],
			[-13, 3.97, 6.2, 0.3, "thin", {"by": "a", "to": [6.4, 0], "tucked": true}], [13, 3.97, 6.2, 0.3, "thin", {"by": "a", "to": [-6.4, 0], "tucked": true}],
			[0, 9.4, 3.2, 0.35, "orbit", {"r": 4.3, "period": 18.0, "phase": 0.0}], [0, 9.4, 3.2, 0.35, "orbit", {"r": 4.3, "period": 18.0, "phase": 0.25}],
			[0, 9.4, 3.2, 0.35, "orbit", {"r": 4.3, "period": 18.0, "phase": 0.5}], [0, 9.4, 3.2, 0.35, "orbit", {"r": 4.3, "period": 18.0, "phase": 0.75}],
			[-10.4, 8.2, 5.4, 0.4, "thin", {"hp": 70, "stuff": "candy", "back": 13}], [10.4, 8.2, 5.4, 0.4, "thin", {"hp": 70, "stuff": "candy", "back": 13}], [-12, 12.6, 5.4, 0.35, "thin"], [12, 12.6, 5.4, 0.35, "thin"]],
		"panes": [[-9.0, 0, 2.7, "candy", 30], [9.0, 0, 2.7, "candy", 30]], "crates": [[-13, 0], [13, 0], [-12, 12.6]],
		"ropes": [[-7.9, 20.5, 7.2, "rope"], [7.9, 20.5, 7.2, "rope"]],
		"switches": [[-15.7, 4.0, "a", 0], [13.4, 12.6, "a", 0]]},
	"bridge": {"name": "Rickety Bridge", "theme": "canyon", "bounds": [-19, 19, -7, 18], "echo": 0.1,
		"platforms": [[-13.6, 0, 9, 8, "solid"], [13.6, 0, 9, 8, "solid"], [0, 4.0, 8, 0.4, "thin", {"hp": 70, "stuff": "stone", "crumble": true, "back": 13}],
			[-11, 4.6, 6, 0.35, "thin", {"hp": 80, "stuff": "wood", "back": 13}], [11, 4.6, 6, 0.35, "thin", {"hp": 80, "stuff": "wood", "back": 13}],
			[-7, 8.4, 6.4, 0.35, "thin"], [7, 8.4, 6.4, 0.35, "thin"], [0, 16.0, 6.0, 0.35, "thin", {"by": "a", "to": [0, -3.8], "chains": true}],
			[0, 12.2, 7.4, 0.35, "thin", {"by": "a", "to": [0, -3.8], "chains": true}], [-11, 12.6, 6, 0.35, "thin"], [11, 12.6, 6, 0.35, "thin"]],
		"bridge": [-9.1, 9.1, -0.1], "crates": [[-14, 0], [12, 12.6]], "barrels": [[14.5, 0], [-11, 4.6]],
		"ropes": [[-5.4, 20.5, 8.6, "vine"], [5.4, 20.5, 8.6, "vine"], [-15.2, 20.5, 10.8, "vine"], [15.2, 20.5, 10.8, "vine"]],
		"switches": [[-16.6, 0, "a", 0], [9.4, 8.4, "a", 0]]},
	"dojo": {"name": "Midnight Dojo", "theme": "night", "bounds": [-17, 17, -3, 18], "wide": true, "echo": 0.09,
		"platforms": [[0, 0, 37, 6, "solid"], [-17.6, 18, 1.8, 18, "solid"], [17.6, 18, 1.8, 18, "solid"], [-9.8, 3.8, 7.4, 0.35, "thin"], [9.8, 3.8, 7.4, 0.35, "thin"],
			[-3.2, 7.4, 6.4, 0.35, "thin", {"by": "a", "to": [-3.4, 0], "hp": 90, "stuff": "wood", "back": 13}], [3.2, 7.4, 6.4, 0.35, "thin", {"by": "a", "to": [3.4, 0], "hp": 90, "stuff": "wood", "back": 13}],
			[-12.5, 11.0, 7, 0.35, "thin"], [12.5, 11.0, 7, 0.35, "thin"], [0, 14.6, 8, 0.35, "thin"]],
		"panes": [[-5.2, 0, 3.0, "paper", 6], [5.2, 0, 3.0, "paper", 6], [-9.8, 3.8, 3.0, "paper", 6], [9.8, 3.8, 3.0, "paper", 6], [-12, 11, 3.0, "paper", 6], [12, 11, 3.0, "paper", 6]],
		"balls": [{"x": 0, "y": 14.2, "length": 3.1, "angle": 40, "period": 3.6, "r": 0.75, "kind": "bell"}],
		"crates": [[-13, 0], [13, 0]], "barrels": [[14.6, 11]],
		"ropes": [[-6.9, 20.5, 7.6, "rope"], [6.9, 20.5, 7.6, "rope"]],
		"switches": [[-14.8, 0, "a", 0], [2.8, 14.6, "a", 0]]},
	"cranes": {"name": "Crane Chaos", "theme": "day", "bounds": [-19, 19, -7, 18], "echo": 0.05,
		"platforms": [[-13.5, 0, 9, 8, "solid"], [13.5, 0, 9, 8, "solid"], [0, 0, 6.4, 0.45, "swing", {"length": 20.0, "angle": 8.0, "period": 5.2}],
			[-10, 3.8, 6.6, 0.35, "thin"], [10, 3.8, 6.6, 0.35, "thin"], [-13.5, -3.0, 8.6, 0.4, "thin", {"by": "a", "to": [8.9, 0], "tucked": true}], [13.5, -3.0, 8.6, 0.4, "thin", {"by": "a", "to": [-8.9, 0], "tucked": true}],
			[0, 7.4, 5.4, 0.45, "swing", {"length": 13.0, "angle": 12.0, "period": 4.4}],
			[-13, 7.6, 6, 0.35, "thin"], [13, 7.6, 6, 0.35, "thin"], [-9.5, 11.4, 6, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}], [9.5, 11.4, 6, 0.35, "thin", {"hp": 90, "stuff": "wood", "back": 14}], [-6.0, 14.8, 4.4, 0.35, "thin"], [6.0, 14.8, 4.4, 0.35, "thin"]],
		"balls": [{"x": 0, "y": 24.0, "length": 12.6, "angle": 14, "period": 6.2, "r": 1.1, "kind": "iron"}],
		"crates": [[-15, 0], [15, 0], [-13, 7.6]], "barrels": [[-12, 3.8], [11.4, 7.6]],
		"ropes": [[-4.9, 14.4, 5.0, "hook", {"dx": 0.8, "period": 8.0}], [4.9, 14.4, 5.0, "hook", {"dx": -0.8, "period": 8.0}], [-17.2, 20.5, 9.6, "hook"], [17.2, 20.5, 9.6, "hook"]],
		"switches": [[-16.4, 0, "a", 0], [15.2, 7.6, "a", 0]]},
	"factory": {"name": "Beatdown Factory", "theme": "factory", "bounds": [-19, 19, -6, 18], "wide": true, "echo": 0.13,
		"platforms": [[-8.6, 0, 17.2, 5, "belt", {"speed": 2.8, "flip": "a"}], [8.6, 0, 17.2, 5, "belt", {"speed": -2.8, "flip": "a"}],
			[-11.5, 3.8, 7, 0.35, "thin"], [11.5, 3.8, 7, 0.35, "thin"], [0, 5.6, 8, 0.35, "belt", {"speed": 3.0, "flip": "a"}], [-11, 8.6, 7.4, 0.35, "belt", {"speed": 2.4, "flip": "a"}], [11, 8.6, 7.4, 0.35, "belt", {"speed": -2.4, "flip": "a"}],
			[0, 11.0, 4.4, 0.4, "move", {"dx": 0, "dy": 2.0, "period": 5.0, "lift": true}], [-8.5, 12.8, 6.5, 0.35, "thin", {"hp": 80, "stuff": "metal", "back": 14}], [8.5, 12.8, 6.5, 0.35, "thin", {"hp": 80, "stuff": "metal", "back": 14}]],
		"presses": [{"x": -5.0, "y": 0, "height": 4.4, "w": 1.9, "period": 4.2, "phase": 0.0, "off": "a"}, {"x": 5.0, "y": 0, "height": 4.4, "w": 1.9, "period": 4.2, "phase": 0.5, "off": "a"}],
		"crates": [[-13, 0], [13, 0], [11, 3.8]], "barrels": [[-12.5, 3.8], [12.5, 8.6]],
		"ropes": [[-3.75, 20.5, 9.8, "hook", {"dx": 0.8, "period": 7.0}], [3.75, 20.5, 9.8, "hook", {"dx": -0.8, "period": 7.0}], [-15.8, 20.5, 8.6, "chain"], [15.8, 20.5, 8.6, "chain"]],
		"switches": [[14.2, 3.8, "a", 0], [-14.2, 3.8, "a", 0]]},
	"moon": {"name": "Moon Brawl", "theme": "space", "bounds": [-19, 19, -7, 19], "gravity": 0.55, "echo": 0.0,
		"platforms": [[0, 0, 15, 4, "solid"], [-14, 2.4, 8, 2, "solid"], [14, 2.4, 8, 2, "solid"], [-7, 6.4, 6, 0.35, "thin", {"hp": 60, "stuff": "glass", "back": 14}], [7, 6.4, 6, 0.35, "thin", {"hp": 60, "stuff": "glass", "back": 14}],
			[-14.5, 9.6, 5, 0.35, "thin"], [14.5, 9.6, 5, 0.35, "thin"], [0, 10.6, 7, 0.35, "thin"], [0, 6.2, 3.4, 0.4, "move", {"dx": 0, "dy": 3.0, "period": 9.0}],
			[-8, 14.4, 5.4, 0.35, "thin"], [8, 14.4, 5.4, 0.35, "thin"]],
		"gravity_by": ["g", 1.35], "panes": [[-5, 0, 2.5, "stone", 34], [5, 0, 2.5, "stone", 34]],
		"crates": [[-3, 0], [3, 0], [0, 10.6]], "barrels": [[-14, 2.4], [14, 2.4]],
		"ropes": [[-4.4, 20.5, 8.8, "chain"], [4.4, 20.5, 8.8, "chain"]],
		"switches": [[2.6, 10.6, "g", 12], [-16.6, 2.4, "g", 12]]},
}


## The tower of the Lava Climb: different every time, but the same for the same seed.
static func tower(stage: int, seed_no: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var height: float = ClimbMode.HEIGHT[stage]
	var stuff: String = ["stone", "wood", "glass"][stage]
	var list := [[0, 0, 24, 5, "solid"]]
	var ropes := []
	var barrels := []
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
		var roll := rng.randf()
		if stage > 0 and roll < 0.25:
			list.append([x, y, w, 0.4, "move", {"dx": 1.6, "dy": 0.0, "period": rng.randf_range(4.0, 6.0)}])
		elif roll < 0.55:
			list.append([x, y, w, 0.4, "thin", {"hp": 55, "stuff": stuff, "crumble": true, "back": 7}])
		else:
			list.append([x, y, w, 0.35, "thin"])
			if roll > 0.9:
				barrels.append([x, y])
		if rng.randf() < 0.55:
			# A second way up.
			var other := clampf(x - signf(x + 0.01) * rng.randf_range(8.0, 12.0), -11.0, 11.0)
			list.append([other, y + rng.randf_range(-0.4, 0.4), w * 0.85, 0.35, "thin"])
		elif rng.randf() < 0.7:
			# Or a rope to swing across on.
			ropes.append([-signf(x + 0.01) * rng.randf_range(2.0, 6.0), y + 8.0, 7.4, "chain" if stage == 0 else "rope"])
	height = y + 2.9
	list.append([0, height, 14, 0.35, "thin"])
	return {"name": "The Tower", "theme": ["lava", "day", "space"][stage], "bounds": [-15, 15, -9, height + 9.0], "echo": 0.08,
		"platforms": list, "ropes": ropes, "barrels": barrels, "lava": -7.5, "tall": height, "rests": rests}
