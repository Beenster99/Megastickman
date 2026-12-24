class_name HumanBrain
extends RefCounted
## Reads one player's keyboard, mouse or gamepad.

const MOUSE := -1  # WASD and mouse
const ARROWS := -2  # arrow keys and number pad

## Set while a menu is open over an online fight, which cannot be paused.
static var asleep := false

var device := MOUSE
var _last := {}


func _init(which: int) -> void:
	device = which


static func label(which: int) -> String:
	if which == MOUSE:
		return "WASD + MOUSE"
	if which == ARROWS:
		return "ARROWS + NUMPAD"
	return "GAMEPAD %d" % (which + 1)


func _pressed(name: String, down: bool) -> bool:
	var was: bool = _last.get(name, false)
	_last[name] = down
	return down and not was


static func _any(keys: Array) -> bool:
	for k: Key in keys:
		if Input.is_physical_key_pressed(k):
			return true
	return false


func think(f: Fighter, c: Ctl, _dt: float) -> void:
	if asleep:
		return
	var jump := false
	var punch := false
	var kick := false
	var grab := false
	match device:
		MOUSE:
			c.move.x = float(_any([KEY_D])) - float(_any([KEY_A]))
			c.move.y = float(_any([KEY_W])) - float(_any([KEY_S]))
			jump = _any([KEY_SPACE])
			punch = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _any([KEY_J])
			kick = _any([KEY_Q, KEY_F, KEY_K]) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
			c.block = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _any([KEY_SHIFT, KEY_L])
			grab = _any([KEY_E])
			var cam := f.get_viewport().get_camera_3d()
			if cam:
				var m := f.get_viewport().get_mouse_position()
				var from := cam.project_ray_origin(m)
				var dir := cam.project_ray_normal(m)
				if absf(dir.z) > 0.001:
					var at := from - dir * (from.z / dir.z)
					var d := at - (f.center() + Vector3(0, 0.25 * f.size, 0))
					c.aim = Vector2(d.x, d.y).normalized()
		ARROWS:
			c.move.x = float(_any([KEY_RIGHT])) - float(_any([KEY_LEFT]))
			c.move.y = float(_any([KEY_UP])) - float(_any([KEY_DOWN]))
			jump = _any([KEY_KP_0, KEY_CTRL])
			punch = _any([KEY_KP_1, KEY_COMMA])
			kick = _any([KEY_KP_2, KEY_PERIOD])
			c.block = _any([KEY_KP_3, KEY_SLASH])
			grab = _any([KEY_KP_5, KEY_KP_4, KEY_M])
		_:
			var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), -Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
			c.move = stick if stick.length() > 0.25 else Vector2.ZERO
			if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT): c.move.x = -1
			if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT): c.move.x = 1
			if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP): c.move.y = 1
			if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN): c.move.y = -1
			var aim := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
			c.aim = aim.normalized() if aim.length() > 0.35 else Vector2.ZERO
			jump = Input.is_joy_button_pressed(device, JOY_BUTTON_A)
			punch = Input.is_joy_button_pressed(device, JOY_BUTTON_X) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.4
			kick = Input.is_joy_button_pressed(device, JOY_BUTTON_B) or Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER)
			c.block = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.4 or Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER)
			grab = Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
	c.jump = _pressed("jump", jump)
	c.jump_held = jump
	c.punch = _pressed("punch", punch)
	c.punch_held = punch
	c.kick = _pressed("kick", kick)
	c.grab = _pressed("grab", grab)
	c.grab_held = grab


## Buzzes the controller, if there is one.
func rumble(strength: float) -> void:
	if device >= 0:
		Input.start_joy_vibration(device, strength * 0.6, strength, 0.12 + strength * 0.15)
