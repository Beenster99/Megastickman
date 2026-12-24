class_name RemoteBrain
extends RefCounted
## Fills in a fighter's controls from what a friend presses on another computer.
##
## Button presses travel as running counts, so one that gets lost on the way is
## noticed with the next message.

const BUTTONS := ["jump", "punch", "kick", "grab"]

var _held := Ctl.new()
var _counts := [-1, -1, -1, -1]
var _due := [0, 0, 0, 0]
var _heard := 0


static func write(out: PackedByteArray, pad: int, c: Ctl, counts: Dictionary) -> void:
	for b: String in BUTTONS:
		if c.get(b):
			counts[b] = (counts[b] + 1) % 16
	var at := out.size()
	out.resize(at + 8)
	out.encode_s8(at, pad)
	out.encode_s8(at + 1, roundi(clampf(c.move.x, -1, 1) * 100.0))
	out.encode_s8(at + 2, roundi(clampf(c.move.y, -1, 1) * 100.0))
	out[at + 3] = 255 if c.aim == Vector2.ZERO else int(fposmod(c.aim.angle(), TAU) / TAU * 254.0) % 255
	out[at + 4] = int(c.jump_held) | int(c.punch_held) << 1 | int(c.block) << 2 | int(c.grab_held) << 3
	out[at + 5] = counts.jump | counts.punch << 4
	out[at + 6] = counts.kick | counts.grab << 4
	out[at + 7] = 0


func read(data: PackedByteArray, at: int) -> void:
	_heard = Time.get_ticks_msec()
	_held.move = Vector2(data.decode_s8(at) / 100.0, data.decode_s8(at + 1) / 100.0).clamp(-Vector2.ONE, Vector2.ONE)
	_held.aim = Vector2.ZERO if data[at + 2] == 255 else Vector2.from_angle(data[at + 2] / 254.0 * TAU)
	var bits := data[at + 3]
	_held.jump_held = bits & 1
	_held.punch_held = bits & 2
	_held.block = bits & 4
	_held.grab_held = bits & 8
	var now := [data[at + 4] & 15, data[at + 4] >> 4, data[at + 5] & 15, data[at + 5] >> 4]
	for i in 4:
		if _counts[i] >= 0 and _counts[i] != now[i]:
			_due[i] = mini(2, _due[i] + posmod(now[i] - _counts[i], 16))
		_counts[i] = now[i]


func think(_f: Fighter, c: Ctl, _dt: float) -> void:
	if Time.get_ticks_msec() - _heard > 800:
		return
	c.move = _held.move
	c.aim = _held.aim
	c.jump_held = _held.jump_held
	c.punch_held = _held.punch_held
	c.block = _held.block
	c.grab_held = _held.grab_held
	for i in 4:
		if _due[i] > 0:
			_due[i] -= 1
			c.set(BUTTONS[i], true)
