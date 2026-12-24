class_name Ui
extends Control
## All 2D: the title, lobby, pause and results screens, and the in-fight HUD.

const INK := Color(0.07, 0.05, 0.12)
const GOLD := Color(1, 0.8, 0.22)
const PAPER := Color(1, 0.98, 0.93)

var main: Node
var fight: Fight
var screen := "title"
var result := {}
var _big: Font = preload("res://fonts/Bangers.ttf")
var _text: Font = preload("res://fonts/LilitaOne.ttf")
var _cursor := 0
var _items: Array = []  # [id, label] rows on the current menu
var _rects: Array[Rect2] = []
var _age := 0.0
var _mode := "versus"
var _slots: Array = []  # lobby entries: {device, name, skill}
var _wins := 5
var _back_to := "title"
var _stick_ready := {}
var _lag_hp := {}
var _opened := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(name: String) -> void:
	screen = name
	_age = 0.0
	_cursor = 0
	_opened = Time.get_ticks_msec()
	_build_items()


func _build_items() -> void:
	match screen:
		"title": _items = [["versus", "VERSUS"], ["coop", "CO-OP"], ["controls", "HOW TO FIGHT"], ["options", "OPTIONS"], ["quit", "QUIT"]]
		"pause": _items = [["resume", "RESUME"], ["controls", "HOW TO FIGHT"], ["options", "OPTIONS"], ["menu", "QUIT TO MENU"]]
		"results": _items = [["again", "FIGHT AGAIN"], ["menu", "MAIN MENU"]]
		"options": _items = [["music", "MUSIC  < %d >" % main.settings.music], ["sfx", "SOUND EFFECTS  < %d >" % main.settings.sfx],
			["fullscreen", "FULL SCREEN  < %s >" % ("ON" if main.settings.fullscreen else "OFF")], ["back", "BACK"]]
		"controls": _items = [["back", "BACK"]]
		"lobby":
			_items = [["start", "START"], ["bots", "BOTS  < %d >" % _bot_count()], ["level", "BOT SKILL  < %s >" % _skill_name()]]
			if _mode == "versus":
				_items.append(["wins", "FIRST TO  < %d >" % _wins])
			_items.append(["menu", "BACK"])
		_: _items = []
	_cursor = mini(_cursor, maxi(0, _items.size() - 1))


var _skill := 1


func _skill_name() -> String:
	return ["EASY", "NORMAL", "HARD"][_skill]


func _bot_count() -> int:
	var n := 0
	for s: Dictionary in _slots:
		if s.device == null:
			n += 1
	return n


# ---- input -----------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_F11 or (e.physical_keycode == KEY_ENTER and e.alt_pressed)):
		main.toggle_fullscreen()
		_build_items()
		return
	if screen == "hud":
		if (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START):
			main.set_paused(true)
		return
	if Time.get_ticks_msec() - _opened < 180:
		return
	if screen == "lobby" and _lobby_join(e):
		return
	var act := _action(e)
	match act:
		"up": _step(-1)
		"down": _step(1)
		"left": _adjust(-1)
		"right": _adjust(1)
		"ok": _choose(_cursor)
		"back": _go_back()
	if e is InputEventMouseMotion:
		for i in _rects.size():
			if _rects[i].has_point(e.position) and i != _cursor:
				_cursor = i
				Sound.play("ui_move", -8.0)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in _rects.size():
			if _rects[i].has_point(e.position):
				var id: String = _items[i][0]
				if id in ["music", "sfx", "bots", "level", "wins", "fullscreen"]:
					_adjust(1 if e.position.x > _rects[i].get_center().x else -1)
				else:
					_choose(i)
				return


func _action(e: InputEvent) -> String:
	if e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_UP, KEY_W: return "up"
			KEY_DOWN, KEY_S: return "down"
			KEY_LEFT, KEY_A: return "left"
			KEY_RIGHT, KEY_D: return "right"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: return "" if e.echo else "ok"
			KEY_ESCAPE, KEY_BACKSPACE: return "" if e.echo else "back"
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: return "up"
			JOY_BUTTON_DPAD_DOWN: return "down"
			JOY_BUTTON_DPAD_LEFT: return "left"
			JOY_BUTTON_DPAD_RIGHT: return "right"
			JOY_BUTTON_A, JOY_BUTTON_START: return "ok"
			JOY_BUTTON_B: return "back"
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var key := "%d/%d" % [e.device, e.axis]
		if absf(e.axis_value) < 0.35:
			_stick_ready[key] = true
		elif absf(e.axis_value) > 0.65 and _stick_ready.get(key, true):
			_stick_ready[key] = false
			if e.axis == JOY_AXIS_LEFT_X:
				return "right" if e.axis_value > 0 else "left"
			return "down" if e.axis_value > 0 else "up"
	return ""


func _step(d: int) -> void:
	if _items.is_empty():
		return
	_cursor = wrapi(_cursor + d, 0, _items.size())
	Sound.play("ui_move", -8.0)


func _go_back() -> void:
	match screen:
		"lobby", "results": main.show_menu()
		"pause": main.set_paused(false)
		"controls", "options":
			main.save()
			open(_back_to)
	Sound.play("ui_move", -6.0, 0.0, 0.7)


func _choose(i: int) -> void:
	if i >= _items.size():
		return
	Sound.play("ui_ok", -5.0)
	match _items[i][0]:
		"versus", "coop": _open_lobby(_items[i][0])
		"controls", "options":
			_back_to = screen
			open(_items[i][0])
		"quit": get_tree().quit()
		"resume": main.set_paused(false)
		"menu": main.show_menu()
		"again": main.rematch()
		"back": _go_back()
		"start": _start()
		_: _adjust(1)


func _adjust(d: int) -> void:
	if _items.is_empty():
		return
	match _items[_cursor][0]:
		"music", "sfx":
			var k: String = _items[_cursor][0]
			main.settings[k] = clampi(main.settings[k] + d, 0, 10)
			main.apply()
		"fullscreen": main.toggle_fullscreen()
		"wins": _wins = clampi(_wins + d, 1, 15)
		"level": _skill = clampi(_skill + d, 0, 2)
		"bots":
			if d > 0:
				_add_bot()
			else:
				_drop_bot()
		_: return
	Sound.play("ui_move", -6.0)
	_build_items()


# ---- lobby -----------------------------------------------------------------

func _open_lobby(mode: String) -> void:
	_mode = mode
	_slots.clear()
	open("lobby")
	if mode == "versus":
		for i in 3:
			_add_bot()
	_build_items()


func _add_bot() -> void:
	if _slots.size() >= 4:
		return
	var names := Fight.BOT_NAMES.duplicate()
	for s: Dictionary in _slots:
		names.erase(s.name)
	_slots.append({"device": null, "name": names.pick_random()})


func _drop_bot() -> void:
	for i in range(_slots.size() - 1, -1, -1):
		if _slots[i].device == null:
			_slots.remove_at(i)
			return


## Any player joins by pressing one of their own buttons.
func _lobby_join(e: InputEvent) -> bool:
	var device := 99
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_E, KEY_F, KEY_J, KEY_K, KEY_Q]:
			device = HumanBrain.MOUSE
		elif e.physical_keycode in [KEY_KP_0, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_COMMA, KEY_PERIOD]:
			device = HumanBrain.ARROWS
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_START]:
		device = e.device
	if device == 99:
		return false
	return _join(device)


func _join(device: int) -> bool:
	var humans := 0
	for s: Dictionary in _slots:
		if s.device != null:
			humans += 1
			if s.device == device:
				return false
	if _slots.size() >= 4:
		if _bot_count() == 0:
			return false
		_drop_bot()
	_slots.insert(humans, {"device": device, "name": "P%d" % (humans + 1)})
	Sound.play("ui_ok")
	_build_items()
	return true


func _start() -> void:
	var humans := _slots.size() - _bot_count()
	if humans == 0:
		_join(HumanBrain.MOUSE)
	if _mode == "versus" and _slots.size() < 2:
		_add_bot()
	var roster := []
	for s: Dictionary in _slots:
		var r := s.duplicate()
		r.skill = [0.2, 0.55, 0.9][_skill]
		roster.append(r)
	main.start_fight(_mode, roster, _wins)
	open("hud")


# ---- drawing ---------------------------------------------------------------

func _process(dt: float) -> void:
	size = get_viewport_rect().size
	_age += dt / maxf(0.05, Engine.time_scale)
	queue_redraw()


func _write(at: Vector2, s: String, px: int, tint := PAPER, font: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0.16) -> void:
	var f := font if font else _text
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var ink := INK
	ink.a = tint.a
	if outline > 0.0:
		draw_string_outline(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(2, int(px * outline)), ink)
	draw_string(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _panel(r: Rect2, tint: Color, radius := 18, border := 0, border_tint := INK) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_tint
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _draw() -> void:
	_rects.clear()
	if fight and is_instance_valid(fight) and screen in ["hud", "pause", "results"]:
		_draw_hud()
	match screen:
		"title": _draw_title()
		"lobby": _draw_lobby()
		"pause": _draw_simple("PAUSED")
		"options": _draw_simple("OPTIONS")
		"results": _draw_results()
		"controls": _draw_controls()
	if fight and is_instance_valid(fight) and fight.wipe > 0.0:
		var k := fight.wipe * fight.wipe
		draw_rect(Rect2(0, 0, size.x, size.y * 0.5 * k), INK)
		draw_rect(Rect2(0, size.y * (1.0 - 0.5 * k), size.x, size.y * 0.5 * k), INK)


func _shade(a := 0.6) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.12, a))


func _menu(x: float, y: float, px := 64, gap := 88.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	for i in _items.size():
		var on := i == _cursor
		var s: String = _items[i][1]
		var p := px + (10 if on else 0)
		var w := _big.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x
		var at := Vector2(x + (sin(_age * 7.0) * 3.0 if on else 0.0), y + i * gap)
		var left := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
		var r := Rect2(left - 26, at.y - gap * 0.72, w + 52, gap * 0.94)
		_rects.append(r)
		if on:
			_panel(r, Color(0.93, 0.2, 0.3), 14, 5)
		_write(at, s, p, PAPER if on else Color(0.95, 0.92, 1, 0.92), _big, align)


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, size.x * 0.46, size.y), Color(0.06, 0.04, 0.12, 0.62))
	draw_colored_polygon([Vector2(size.x * 0.46, 0), Vector2(size.x * 0.54, 0), Vector2(size.x * 0.46, size.y)], Color(0.06, 0.04, 0.12, 0.62))
	var pop := 1.0 + 0.5 * exp(-_age * 9.0)
	draw_set_transform(Vector2(90, 250), -0.05, Vector2.ONE * pop)
	_write(Vector2.ZERO, "MEGA", 210, GOLD, _big, HORIZONTAL_ALIGNMENT_LEFT, 0.17)
	_write(Vector2(6, 150), "STICKMAN", 170, PAPER, _big, HORIZONTAL_ALIGNMENT_LEFT, 0.17)
	draw_set_transform(Vector2.ZERO)
	_menu(120, 560, 62, 86, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(size.x - 40, size.y - 34), "v" + main.version(), 28, Color(1, 1, 1, 0.85), null, HORIZONTAL_ALIGNMENT_RIGHT)
	_write(Vector2(size.x - 40, size.y - 74), "Now playing: " + Sound.TITLES.get(Sound.track, ""), 26, Color(1, 1, 1, 0.7), null, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_simple(title: String) -> void:
	_shade()
	_write(Vector2(size.x * 0.5, 260), title, 150, GOLD, _big)
	_menu(size.x * 0.5, 460)


func _draw_lobby() -> void:
	_shade(0.68)
	_write(Vector2(size.x * 0.5, 150), "VERSUS" if _mode == "versus" else "CO-OP", 130, GOLD, _big)
	_write(Vector2(size.x * 0.5, 205), "Last stick standing wins the round" if _mode == "versus" else "Up to four friends against waves of bad guys, with a boss every fifth wave", 34, PAPER)
	var w := 340.0
	var gap := 34.0
	var x0 := size.x * 0.5 - (w * 4 + gap * 3) * 0.5
	for i in 4:
		var r := Rect2(x0 + i * (w + gap), 260, w, 300)
		var taken := i < _slots.size()
		var tint: Color = Fight.COLORS[i]
		_panel(r, tint.darkened(0.45) if taken else Color(0.14, 0.11, 0.22, 0.85), 24, 6, tint if taken else Color(1, 1, 1, 0.2))
		var c := r.get_center()
		if taken:
			_stick(c + Vector2(0, -44), tint, i)
			var label: String = _slots[i].name.to_upper()
			_write(Vector2(c.x, r.end.y - 58), label, 40 if label.length() < 11 else 31, PAPER)
			_write(Vector2(c.x, r.end.y - 24), "BOT" if _slots[i].device == null else HumanBrain.label(_slots[i].device), 25, Color(1, 1, 1, 0.85))
		else:
			_write(Vector2(c.x, c.y + 14), "PRESS TO JOIN", 36, Color(1, 1, 1, 0.55 + 0.3 * sin(_age * 4.0)))
	_write(Vector2(size.x * 0.5, 608), "Join:  gamepad X or A   /   E for WASD + mouse   /   comma or numpad 1 for arrow keys", 29, PAPER)
	_menu(size.x * 0.5, 708, 54, 76)


func _stick(at: Vector2, tint: Color, seed_no: int) -> void:
	var b := sin(_age * 7.0 + seed_no) * 4.0
	var pts := [[Vector2(0, -34 + b), Vector2(0, 26 + b)], [Vector2(0, -22 + b), Vector2(30, -6 + b)], [Vector2(30, -6 + b), Vector2(40, -40 + b)],
		[Vector2(0, -22 + b), Vector2(14, 2 + b)], [Vector2(14, 2 + b), Vector2(38, -20 + b)],
		[Vector2(0, 26 + b), Vector2(20, 52)], [Vector2(20, 52), Vector2(14, 84)], [Vector2(0, 26 + b), Vector2(-16, 56)], [Vector2(-16, 56), Vector2(-30, 84)]]
	for pass_no in 2:
		var c := INK if pass_no == 0 else tint
		var t := 24.0 if pass_no == 0 else 14.0
		for s: Array in pts:
			draw_line(at + s[0], at + s[1], c, t, true)
			draw_circle(at + s[0], t * 0.5, c)
			draw_circle(at + s[1], t * 0.5, c)
		draw_circle(at + Vector2(4, -62 + b), 33.0 if pass_no == 0 else 28.0, c)
	draw_circle(at + Vector2(10, -64 + b), 4.5, INK)
	draw_circle(at + Vector2(22, -64 + b), 4.5, INK)


func _draw_results() -> void:
	_shade(0.62)
	if result.get("mode") == "coop":
		_write(Vector2(size.x * 0.5, 250), "GAME OVER", 170, Color(1, 0.35, 0.35), _big)
		_write(Vector2(size.x * 0.5, 370), "You reached wave %d" % result.wave, 70, PAPER)
		_write(Vector2(size.x * 0.5, 450), "%d points" % result.score, 54, GOLD)
		var best := "New best!" if result.get("record", false) else "Best: wave %d" % main.settings.best_wave
		_write(Vector2(size.x * 0.5, 520), best, 40, PAPER)
	else:
		var tint: Color = Fight.COLORS[result.winner].lightened(0.2)
		draw_set_transform(Vector2(size.x * 0.5, 280), -0.04, Vector2.ONE * (1.0 + 0.6 * exp(-_age * 8.0)))
		_write(Vector2.ZERO, "%s WINS!" % str(result.name).to_upper(), 190, tint, _big)
		draw_set_transform(Vector2.ZERO)
		var n: int = result.wins.size()
		for i in n:
			_write(Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 300, 410), fight.roster[i].name, 40, Fight.COLORS[i].lightened(0.2))
			_write(Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 300, 490), str(result.wins[i]), 72, PAPER, _big)
	_menu(size.x * 0.5, 690)


func _draw_controls() -> void:
	_shade(0.8)
	_write(Vector2(size.x * 0.5, 130), "HOW TO FIGHT", 110, GOLD, _big)
	var rows := [
		["", "GAMEPAD", "WASD + MOUSE", "ARROWS + NUMPAD"],
		["Move, aim", "Sticks", "WASD, mouse", "Arrow keys"],
		["Jump, double, wall jump", "A", "Space", "Numpad 0 or Ctrl"],
		["Punch, fire", "X or RT", "Left click", "Numpad 1 or ,"],
		["Kick", "B or RB", "Q or F", "Numpad 2 or ."],
		["Block, parry", "LT or LB", "Right click or Shift", "Numpad 3 or /"],
		["Grab, pick up, throw", "Y", "E", "Numpad 5 or M"],
	]
	var cols := [size.x * 0.5 - 800, size.x * 0.5 - 180, size.x * 0.5 + 220, size.x * 0.5 + 640]
	for r in rows.size():
		var y := 205.0 + r * 52
		if r % 2 == 1:
			_panel(Rect2(size.x * 0.5 - 830, y - 37, 1660, 50), Color(1, 1, 1, 0.08), 10)
		for c in 4:
			_write(Vector2(cols[c], y), rows[r][c], 32, GOLD if r == 0 else PAPER, null,
				HORIZONTAL_ALIGNMENT_LEFT if c == 0 else HORIZONTAL_ALIGNMENT_CENTER, 0.1)
	var tips := [
		"Punch three times for jab, cross, uppercut.  Hold up and punch to uppercut straight away.",
		"Kick changes with direction: up is a head kick, down is a sweep, running is a flying teep.",
		"In the air, kick to dropkick, or hold down and kick to stomp.",
		"Block just before a hit lands to parry it.  Parried bullets fly back at the shooter.",
		"Grabs beat blocks.  Then punch for knees, or kick to throw.  Hold back or up for a suplex.",
		"Tap a direction while blocking to roll.  Punch someone on the floor for ground and pound.",
		"Down and jump drops through thin platforms.  In co-op, hold grab beside a fallen friend to revive them.",
	]
	for i in tips.size():
		_write(Vector2(size.x * 0.5, 610 + i * 46), tips[i], 30, Color(0.93, 0.93, 1), null, HORIZONTAL_ALIGNMENT_CENTER, 0.1)
	_menu(size.x * 0.5, 1010, 54, 76)


func _draw_hud() -> void:
	var list := fight.players
	var w := 330.0
	var gap := 40.0
	var x0 := size.x * 0.5 - (w * list.size() + gap * (list.size() - 1)) * 0.5
	for i in list.size():
		var f := list[i]
		var r := Rect2(x0 + i * (w + gap), size.y - 118, w, 92)
		_panel(r, Color(0.07, 0.05, 0.12, 0.8), 18, 5, f.color if f.alive() else Color(0.4, 0.4, 0.45))
		_write(r.position + Vector2(18, 36), f.title, 28, f.color.lightened(0.25) if f.alive() else Color(0.6, 0.6, 0.65), null, HORIZONTAL_ALIGNMENT_LEFT, 0.1)
		var bar := Rect2(r.position + Vector2(16, 48), Vector2(w - 32, 20))
		_lag_hp[f] = move_toward(_lag_hp.get(f, 0.0), f.hp, get_process_delta_time() * 55.0) if _lag_hp.get(f, 0.0) > f.hp else f.hp
		_panel(bar, Color(0.22, 0.18, 0.3), 9)
		for part: Array in [[_lag_hp[f], PAPER], [f.hp, f.color if f.hp > 28.0 or fmod(_age, 0.4) < 0.25 else Color(1, 0.2, 0.2)]]:
			if part[0] > 1.0:
				_panel(Rect2(bar.position, Vector2(maxf(18.0, bar.size.x * part[0] / f.max_hp), bar.size.y)), part[1], 9)
		_panel(Rect2(r.position + Vector2(16, 73), Vector2((w - 32) * maxf(0.03, f.guard / 100.0), 7)), Color(0.55, 0.85, 1, 0.9), 3)
		if f.weapon != "":
			_write(Vector2(r.get_center().x, r.position.y - 34), "%s  %d" % [Weapons.DEFS[f.weapon].name, f.ammo], 25, GOLD, null, HORIZONTAL_ALIGNMENT_CENTER, 0.2)
		if fight.mode == "versus":
			for k in fight.target_wins:
				var at := Vector2(r.get_center().x + (k - (fight.target_wins - 1) * 0.5) * 20.0, r.position.y - 16)
				draw_circle(at, 8.0, INK)
				draw_circle(at, 5.5, f.color if k < fight.wins[i] else Color(1, 1, 1, 0.3))
	var cam := fight.camera
	for f in list:
		# Name tags, so everyone can find themselves in the chaos.
		var c := f.center()
		if cam.is_position_behind(c):
			continue
		var p := cam.unproject_position(c + Vector3(0, 1.15 * f.size, 0))
		if f.alive() and fight.roster[f.index].device != null and screen == "hud":
			p = p.clamp(Vector2(50, 60), size - Vector2(50, 150))
			draw_colored_polygon([p + Vector2(-11, -8), p + Vector2(11, -8), p + Vector2(0, 6)], f.color)
			_write(p + Vector2(0, -14), f.title, 24, f.color.lightened(0.35), null, HORIZONTAL_ALIGNMENT_CENTER, 0.22)
		elif not f.alive() and fight.mode == "coop":
			var k := fight.revive_progress(f)
			_write(p, "HOLD GRAB TO REVIVE", 24, Color(1, 1, 1, 0.9))
			draw_arc(p + Vector2(0, 30), 17, 0, TAU, 32, INK, 10, true)
			if k > 0.0:
				draw_arc(p + Vector2(0, 30), 17, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(0.4, 1, 0.5), 7, true)
	if fight.mode == "coop":
		_write(Vector2(50, 78), "WAVE %d" % maxi(1, fight.wave), 58, PAPER, _big, HORIZONTAL_ALIGNMENT_LEFT)
		_write(Vector2(size.x - 50, 78), "%d" % fight.score, 58, GOLD, _big, HORIZONTAL_ALIGNMENT_RIGHT)
		for f in fight.fighters:
			if f.team != 0 and f.alive() and f != fight.boss and f.hp < f.max_hp:
				var p := cam.unproject_position(f.center() + Vector3(0, 1.1 * f.size, 0))
				draw_rect(Rect2(p - Vector2(34, 5), Vector2(68, 10)), INK)
				draw_rect(Rect2(p - Vector2(32, 3), Vector2(64 * f.hp / f.max_hp, 6)), Color(1, 0.35, 0.3))
		if fight.boss and is_instance_valid(fight.boss):
			var bar := Rect2(size.x * 0.5 - 420, 70, 840, 30)
			_write(Vector2(size.x * 0.5, 56), fight.boss.title, 44, Color(1, 0.45, 0.4), _big)
			_panel(bar.grow(5), INK, 14)
			_panel(Rect2(bar.position, Vector2(maxf(20.0, bar.size.x * fight.boss.hp / fight.boss.max_hp), bar.size.y)), Color(0.93, 0.2, 0.3), 10)
	if fight.banner != "" and fight.banner_age < 1.5 and screen == "hud":
		var t := fight.banner_age
		var pop := 1.0 + 1.6 * exp(-t * 14.0)
		var tint := fight.banner_color
		tint.a = clampf((1.5 - t) * 4.0, 0.0, 1.0)
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.36), -0.035, Vector2.ONE * pop)
		_write(Vector2.ZERO, fight.banner, 170, tint, _big)
		draw_set_transform(Vector2.ZERO)
