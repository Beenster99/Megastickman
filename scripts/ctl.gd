class_name Ctl
extends RefCounted
## One tick of intent for a fighter. Filled in by a human or AI brain.

var move := Vector2.ZERO
## Direction to aim in, or zero to aim straight ahead.
var aim := Vector2.ZERO
var jump := false
var jump_held := false
var punch := false
var punch_held := false
var kick := false
var block := false
var grab := false
var grab_held := false


func clear() -> void:
	move = Vector2.ZERO
	aim = Vector2.ZERO
	jump = false
	jump_held = false
	punch = false
	punch_held = false
	kick = false
	block = false
	grab = false
	grab_held = false
