class_name Pose
## Stick-figure poses and fighting moves.
##
## A pose is 13 floats, authored for a fighter facing right. Limb angles are in
## degrees in world space: 0 hangs straight down, 90 points forward, 180 is up.
## Torso and head angles lean forward from upright.

enum { TORSO, HEAD, ARM_F, FORE_F, ARM_B, FORE_B, THIGH_F, SHIN_F, THIGH_B, SHIN_B, OFF_X, OFF_Y, SPIN }

const COUNT := 13

# Body proportions in metres at size 1.
const THIGH := 0.40
const SHIN := 0.42
const SPINE := 0.52
const NECK := 0.24
const ARM := 0.29
const FORE := 0.30
const STAND := 0.78

## Striking limb for each move: which part and how fat its hit sphere is.
## Keys are [time, pose overrides]. "active" is the hit window in seconds.
const MOVES := {
	"jab": {
		"time": 0.23, "active": [0.04, 0.12], "part": FORE_F, "radius": 0.24, "damage": 8.0,
		"knock": Vector2(5.0, 2.5), "stun": 0.22, "lunge": 4.0, "sfx": "whoosh", "aimed": true,
		"keys": [
			[0.03, {ARM_F: 20, FORE_F: 120, TORSO: 4}],
			[0.07, {ARM_F: 88, FORE_F: 92, TORSO: 16, OFF_X: 0.1, ARM_B: 20, FORE_B: 140}],
			[0.13, {ARM_F: 88, FORE_F: 92, TORSO: 16, OFF_X: 0.1}]],
	},
	"cross": {
		"time": 0.27, "active": [0.05, 0.14], "part": FORE_B, "radius": 0.26, "damage": 9.0,
		"knock": Vector2(6.5, 3.5), "stun": 0.28, "lunge": 5.5, "sfx": "whoosh", "aimed": true,
		"keys": [
			[0.04, {ARM_B: -35, FORE_B: 95, TORSO: -4, OFF_X: -0.04}],
			[0.08, {ARM_B: 92, FORE_B: 90, TORSO: 24, OFF_X: 0.16, ARM_F: 10, FORE_F: 130, THIGH_B: -38, SHIN_B: -48}],
			[0.15, {ARM_B: 92, FORE_B: 90, TORSO: 24, OFF_X: 0.16, THIGH_B: -38, SHIN_B: -48}]],
	},
	"uppercut": {
		"time": 0.42, "active": [0.09, 0.20], "part": FORE_B, "radius": 0.32, "damage": 12.0,
		"knock": Vector2(4.5, 11.5), "stun": 0.5, "launch": true, "lunge": 5.0, "sfx": "whoosh", "hop": 4.0,
		"keys": [
			[0.07, {ARM_B: -30, FORE_B: 40, TORSO: 30, OFF_Y: -0.22, THIGH_F: 70, SHIN_F: -20, THIGH_B: 10, SHIN_B: -70}],
			[0.13, {ARM_B: 135, FORE_B: 172, TORSO: -6, OFF_Y: 0.1, ARM_F: -20, FORE_F: 40, THIGH_F: 10, SHIN_F: 0, THIGH_B: -25, SHIN_B: -30}],
			[0.26, {ARM_B: 150, FORE_B: 178, TORSO: -10, OFF_Y: 0.08, ARM_F: -20, FORE_F: 40}]],
	},
	"roundhouse": {
		"time": 0.46, "active": [0.10, 0.21], "part": SHIN_B, "radius": 0.30, "damage": 12.0,
		"knock": Vector2(10.5, 3.5), "stun": 0.42, "heavy": true, "lunge": 5.0, "sfx": "whoosh",
		"keys": [
			[0.08, {THIGH_B: 35, SHIN_B: -75, TORSO: 6, ARM_F: 40, ARM_B: -30, FORE_B: 40}],
			[0.14, {THIGH_B: 98, SHIN_B: 96, TORSO: -32, OFF_X: 0.12, ARM_F: -20, FORE_F: 60, ARM_B: -70, FORE_B: -30, THIGH_F: -8, SHIN_F: -6}],
			[0.24, {THIGH_B: 98, SHIN_B: 92, TORSO: -32, OFF_X: 0.12, ARM_B: -70, FORE_B: -30, THIGH_F: -8, SHIN_F: -6}],
			[0.33, {THIGH_B: 60, SHIN_B: -30, TORSO: -8}]],
	},
	"headkick": {
		"time": 0.52, "active": [0.11, 0.23], "part": SHIN_B, "radius": 0.32, "damage": 14.0,
		"knock": Vector2(5.5, 9.0), "stun": 0.5, "launch": true, "lunge": 4.0, "sfx": "whoosh",
		"keys": [
			[0.09, {THIGH_B: 60, SHIN_B: -60, TORSO: 4, OFF_Y: -0.05}],
			[0.15, {THIGH_B: 138, SHIN_B: 142, TORSO: -48, ARM_F: -30, FORE_F: 30, ARM_B: -80, FORE_B: -50, THIGH_F: -10, SHIN_F: -4}],
			[0.26, {THIGH_B: 134, SHIN_B: 134, TORSO: -46, ARM_B: -80, FORE_B: -50, THIGH_F: -10, SHIN_F: -4}],
			[0.38, {THIGH_B: 60, SHIN_B: -20, TORSO: -8}]],
	},
	"sweep": {
		"time": 0.42, "active": [0.09, 0.22], "part": SHIN_F, "radius": 0.30, "damage": 7.0,
		"knock": Vector2(-2.5, 5.0), "stun": 0.4, "launch": true, "low": true, "lunge": 3.5, "sfx": "whoosh",
		"keys": [
			[0.08, {OFF_Y: -0.42, TORSO: 20, THIGH_F: 80, SHIN_F: -50, THIGH_B: 60, SHIN_B: -100}],
			[0.13, {OFF_Y: -0.44, TORSO: -26, THIGH_F: 74, SHIN_F: 80, THIGH_B: 75, SHIN_B: -70, ARM_B: -50, FORE_B: -20}],
			[0.26, {OFF_Y: -0.44, TORSO: -26, THIGH_F: 72, SHIN_F: 76, THIGH_B: 75, SHIN_B: -70, ARM_B: -50, FORE_B: -20}]],
	},
	"ankle": {
		"time": 0.34, "active": [0.07, 0.17], "part": FORE_F, "radius": 0.28, "damage": 6.0,
		"knock": Vector2(2.0, 4.5), "stun": 0.35, "launch": true, "low": true, "lunge": 4.0, "sfx": "whoosh", "flat": true,
		"keys": [
			[0.05, {ARM_F: 10, FORE_F: 120}],
			[0.10, {ARM_F: 94, FORE_F: 96, OFF_X: 0.14}],
			[0.17, {ARM_F: 94, FORE_F: 96, OFF_X: 0.14}]],
	},
	"teep": {
		"time": 0.46, "active": [0.08, 0.22], "part": SHIN_F, "radius": 0.32, "damage": 13.0,
		"knock": Vector2(13.0, 5.0), "stun": 0.5, "launch": true, "lunge": 11.0, "sfx": "whoosh",
		"keys": [
			[0.06, {THIGH_F: 105, SHIN_F: -10, TORSO: 0}],
			[0.11, {THIGH_F: 92, SHIN_F: 90, TORSO: -38, OFF_Y: 0.06, THIGH_B: -40, SHIN_B: -55, ARM_F: -30, FORE_F: 20, ARM_B: -60, FORE_B: -20}],
			[0.26, {THIGH_F: 92, SHIN_F: 90, TORSO: -38, OFF_Y: 0.06, THIGH_B: -40, SHIN_B: -55, ARM_F: -30, FORE_F: 20, ARM_B: -60, FORE_B: -20}]],
	},
	"dropkick": {
		"time": 0.48, "active": [0.07, 0.36], "part": SHIN_F, "radius": 0.36, "damage": 14.0,
		"knock": Vector2(13.0, 5.5), "stun": 0.5, "launch": true, "lunge": 10.0, "sfx": "whoosh", "air": true,
		"keys": [
			[0.06, {THIGH_F: 120, SHIN_F: 20, THIGH_B: 110, SHIN_B: 10, TORSO: -20}],
			[0.12, {THIGH_F: 90, SHIN_F: 88, THIGH_B: 78, SHIN_B: 78, TORSO: -74, HEAD: -40, ARM_F: -80, FORE_F: -60, ARM_B: -100, FORE_B: -80}],
			[0.38, {THIGH_F: 90, SHIN_F: 88, THIGH_B: 78, SHIN_B: 78, TORSO: -74, HEAD: -40, ARM_F: -80, FORE_F: -60, ARM_B: -100, FORE_B: -80}]],
	},
	"stomp": {
		"time": 0.55, "active": [0.05, 0.50], "part": SHIN_F, "radius": 0.36, "damage": 12.0,
		"knock": Vector2(3.0, -9.0), "stun": 0.5, "launch": true, "dive": 17.0, "bounce": 9.0, "sfx": "whoosh", "air": true,
		"keys": [
			[0.06, {THIGH_F: 5, SHIN_F: 2, THIGH_B: -2, SHIN_B: -4, TORSO: 4, ARM_F: 140, FORE_F: 160, ARM_B: -140, FORE_B: -160}],
			[0.50, {THIGH_F: 5, SHIN_F: 2, THIGH_B: -2, SHIN_B: -4, TORSO: 4, ARM_F: 140, FORE_F: 160, ARM_B: -140, FORE_B: -160}]],
	},
	"superman": {
		"time": 0.40, "active": [0.07, 0.28], "part": FORE_B, "radius": 0.32, "damage": 10.0,
		"knock": Vector2(9.0, 4.0), "stun": 0.45, "heavy": true, "lunge": 9.0, "sfx": "whoosh", "air": true, "aimed": true,
		"keys": [
			[0.05, {ARM_B: -50, FORE_B: 60, TORSO: 10}],
			[0.10, {ARM_B: 95, FORE_B: 92, TORSO: 58, HEAD: 10, ARM_F: -20, FORE_F: 60, THIGH_F: 30, SHIN_F: -50, THIGH_B: -70, SHIN_B: -85}],
			[0.30, {ARM_B: 95, FORE_B: 92, TORSO: 58, HEAD: 10, ARM_F: -20, FORE_F: 60, THIGH_F: 30, SHIN_F: -50, THIGH_B: -70, SHIN_B: -85}]],
	},
	"hammer": {
		"time": 0.34, "active": [0.10, 0.20], "part": FORE_F, "radius": 0.36, "damage": 9.0,
		"knock": Vector2(1.0, 3.0), "stun": 0.5, "low": true, "lunge": 2.0, "sfx": "whoosh",
		"keys": [
			[0.08, {ARM_F: 170, FORE_F: 200, ARM_B: 165, FORE_B: 195, TORSO: -5, OFF_Y: -0.1}],
			[0.14, {ARM_F: 45, FORE_F: 25, ARM_B: 40, FORE_B: 20, TORSO: 60, OFF_Y: -0.38, THIGH_F: 75, SHIN_F: -30, THIGH_B: 40, SHIN_B: -85}],
			[0.24, {ARM_F: 45, FORE_F: 25, ARM_B: 40, FORE_B: 20, TORSO: 60, OFF_Y: -0.38, THIGH_F: 75, SHIN_F: -30, THIGH_B: 40, SHIN_B: -85}]],
	},
	"grab": {
		"time": 0.40, "active": [0.07, 0.20], "part": FORE_F, "radius": 0.40, "damage": 0.0,
		"knock": Vector2.ZERO, "stun": 0.0, "grab": true, "lunge": 8.0, "sfx": "throw",
		"keys": [
			[0.05, {ARM_F: 40, FORE_F: 60, ARM_B: 30, FORE_B: 50, TORSO: 20, OFF_Y: -0.1}],
			[0.11, {ARM_F: 85, FORE_F: 88, ARM_B: 78, FORE_B: 84, TORSO: 38, OFF_Y: -0.14, OFF_X: 0.14}],
			[0.24, {ARM_F: 85, FORE_F: 88, ARM_B: 78, FORE_B: 84, TORSO: 38, OFF_Y: -0.14, OFF_X: 0.14}]],
	},
	"swing": {
		"time": 0.42, "active": [0.10, 0.21], "part": FORE_F, "radius": 0.34, "damage": 0.0,
		"knock": Vector2(12.0, 7.0), "stun": 0.5, "launch": true, "weapon": true, "lunge": 5.0, "sfx": "whoosh",
		"keys": [
			[0.09, {ARM_F: 175, FORE_F: 235, ARM_B: 150, FORE_B: 200, TORSO: -14, OFF_X: -0.06}],
			[0.15, {ARM_F: 85, FORE_F: 75, ARM_B: 60, FORE_B: 70, TORSO: 26, OFF_X: 0.12}],
			[0.24, {ARM_F: 30, FORE_F: 10, ARM_B: 20, FORE_B: 20, TORSO: 32, OFF_X: 0.12}]],
	},
	"throw": {
		"time": 0.40, "active": [9.0, 9.0], "part": FORE_F, "radius": 0.0, "damage": 0.0,
		"knock": Vector2.ZERO, "stun": 0.0, "lunge": 0.0, "sfx": "whoosh",
		"keys": [
			[0.10, {ARM_F: 110, FORE_F: 95, ARM_B: 105, FORE_B: 90, TORSO: 34, OFF_X: 0.1}],
			[0.22, {ARM_F: 95, FORE_F: 88, ARM_B: 90, FORE_B: 84, TORSO: 30, OFF_X: 0.1}]],
	},
	"suplex": {
		"time": 0.55, "active": [9.0, 9.0], "part": FORE_F, "radius": 0.0, "damage": 0.0,
		"knock": Vector2.ZERO, "stun": 0.0, "lunge": 0.0, "sfx": "whoosh",
		"keys": [
			[0.14, {ARM_F: 195, FORE_F: 215, ARM_B: 190, FORE_B: 210, TORSO: -62, HEAD: -30, OFF_Y: -0.14, THIGH_F: 35, SHIN_F: -35, THIGH_B: 25, SHIN_B: -45}],
			[0.34, {ARM_F: 205, FORE_F: 225, ARM_B: 200, FORE_B: 220, TORSO: -70, HEAD: -30, OFF_Y: -0.2, THIGH_F: 40, SHIN_F: -45, THIGH_B: 30, SHIN_B: -50}]],
	},
}


## Flat on the belly, head up. "raise" is how many degrees the chest is propped up.
static func lying(raise: float) -> PackedFloat32Array:
	return PackedFloat32Array([90.0 - raise, 58.0 - raise * 0.6, 48, 112, 62, 118, -87, -92, -80, -95, 0, 0.16 - STAND, 0])


static func guard() -> PackedFloat32Array:
	return PackedFloat32Array([4, -2, 24, 52, -20, 6, 25, -12, -18, -32, 0, 0, 0])


## Two-bone reach. Returns [upper, lower] angles in degrees for a target given
## relative to the joint. bend is +1 for knees and -1 for elbows.
static func reach(target: Vector2, upper: float, lower: float, bend: float) -> Vector2:
	var d := clampf(target.length(), absf(upper - lower) + 0.02, upper + lower - 0.004)
	var base := atan2(target.x, -target.y)
	if bend < 0.0 and base < -PI * 0.5:
		base += TAU
	var a := acos(clampf((upper * upper + d * d - lower * lower) / (2.0 * upper * d), -1.0, 1.0))
	var b := acos(clampf((lower * lower + d * d - upper * upper) / (2.0 * lower * d), -1.0, 1.0))
	return Vector2(rad_to_deg(base + a * bend), rad_to_deg(base - b * bend))


## Blends a move's keyframes over the base pose at time t.
static func apply_move(move: Dictionary, t: float, base: PackedFloat32Array, aim_deg: float) -> void:
	var prev_time := 0.0
	var prev := base.duplicate()
	for key: Array in move.keys:
		var target := base.duplicate()
		for i: int in key[1]:
			target[i] = key[1][i]
		if move.get("aimed", false):
			var arm := ARM_F if move.part == FORE_F else ARM_B
			if key[1].get(arm, 0) > 60:
				target[arm] += aim_deg
				target[arm + 1] += aim_deg
		if t <= key[0]:
			var k := smoothstep(prev_time, key[0], t)
			for i in COUNT:
				base[i] = lerpf(prev[i], target[i], k)
			return
		prev = target
		prev_time = key[0]
	var out := smoothstep(prev_time, move.time, t)
	for i in COUNT:
		base[i] = lerpf(prev[i], base[i], out)
