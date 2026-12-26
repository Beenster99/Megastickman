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
var _big: Font = preload("res://fonts/LilitaOne.ttf")
var _text: Font = preload("res://fonts/LilitaOne.ttf")
var _cursor := 0
var _items: Array = []  # [id, label] rows on the current menu
var _rects: Array[Rect2] = []
var _age := 0.0
var _mode := "versus"
var _slots: Array = []  # lobby entries: {device, name, skill}
var _wins := 5
var _coop := "survival"
var _back_to := "title"
var _stick_ready := {}
var _lag_hp := {}
var _hurt_at := {}
var _opened := 0
var _edit: LineEdit
var _pad := HumanBrain.MOUSE  # what this player last pressed something on
var _net_text := ""
var _note := ""
var _note_until := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_edit = LineEdit.new()
	_edit.visible = false
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.add_theme_font_override("font", _text)
	_edit.add_theme_font_size_override("font_size", 46)
	_edit.text_changed.connect(func(t: String) -> void:
		if screen == "online":
			main.settings.player_name = t
			Net.player_name = t)
	add_child(_edit)
	Net.state_changed.connect(_on_net_state)
	Net.lobby_changed.connect(_on_net_lobby)
	Net.join_failed.connect(func(why: String) -> void:
		main.show_menu()
		open("online")
		_net_text = why)
	Net.connection_progress.connect(func(t: String) -> void: _net_text = t)
	Net.notice.connect(func(t: String) -> void:
		_note = t
		_note_until = Time.get_ticks_msec() + 4500)


# ---- online ----------------------------------------------------------------

func _on_net_state(state: String) -> void:
	match state:
		"hosting":
			open("wait")
			_net_text = "Opening your game to friends"
		"joining":
			open("wait")
			_net_text = "Looking for the game"
		"reconnecting": open("wait")
		"lobby":
			if fight == null or fight.mode != "demo" or fight.remote:
				main.show_menu()
			_mode = "versus"
			open("lobby")
			_on_net_lobby()


func _on_net_lobby() -> void:
	if Net.lobby.is_empty():
		return
	_mode = Net.lobby.game
	_coop = Net.lobby.coop
	_wins = Net.lobby.wins
	_skill = Net.lobby.skill
	_slots = []
	for s: Dictionary in Net.lobby.slots:
		_slots.append({"device": s.pad, "name": s.name, "peer": s.peer})
	if screen == "lobby":
		_build_items()


func start_online() -> void:
	if Net.lobby.game == "versus" and Net.lobby.slots.size() < 2:
		Net.set_bots(1)
	main.start_fight(Net.lobby.game, Net.make_roster(), Net.lobby.wins, Net.lobby.coop)
	open("hud")


func _copy(text: String, said: String) -> void:
	DisplayServer.clipboard_set(text)
	_note = said
	_note_until = Time.get_ticks_msec() + 3000


func _place_edit() -> void:
	var want := screen in ["online", "join"]
	if want and not _edit.visible:
		_edit.max_length = 14 if screen == "online" else 128
		_edit.placeholder_text = "Your name" if screen == "online" else "ABCDE-23456"
		_edit.text = main.settings.player_name if screen == "online" else ""
		_edit.visible = true
	elif not want and _edit.visible:
		_edit.visible = false
		_edit.release_focus()
	if want:
		_edit.size = Vector2(620, 78)
		_edit.position = Vector2(size.x * 0.5 - 310, 345)
		if screen == "join" and _age < 0.2:
			_edit.grab_focus()


func open(name: String) -> void:
	if name != screen:
		_edit.visible = false
	screen = name
	_age = 0.0
	_cursor = 0
	_opened = Time.get_ticks_msec()
	_build_items()


func _build_items() -> void:
	match screen:
		"title": _items = [["versus", "VERSUS"], ["coop", "CO-OP"], ["online", "PLAY ONLINE"], ["controls", "HOW TO FIGHT"], ["options", "OPTIONS"], ["quit", "QUIT"]]
		"online": _items = [["host", "HOST A GAME"], ["join", "JOIN WITH A CODE"], ["menu", "BACK"]]
		"join": _items = [["connect", "JOIN"], ["paste", "PASTE THE CODE"], ["online", "BACK"]]
		"wait": _items = [["menu", "CANCEL"]]
		"pause":
			_items = [["resume", "RESUME"], ["controls", "HOW TO FIGHT"], ["options", "OPTIONS"]]
			if Net.is_host():
				_items.append(["to_lobby", "BACK TO THE LOBBY"])
			_items.append(["menu", "LEAVE THE GAME" if Net.online() else "QUIT TO MENU"])
		"results":
			_items = [["again", "FIGHT AGAIN"]] if not Net.online() or Net.is_host() else [["stay", "WAITING FOR THE HOST"]]
			if Net.is_host():
				_items.append(["to_lobby", "BACK TO THE LOBBY"])
			_items.append(["menu", "LEAVE THE GAME" if Net.online() else "MAIN MENU"])
		"options": _items = [["music", "MUSIC"], ["sfx", "SOUND EFFECTS"], ["speed", "GAME SPEED"],
			["fullscreen", "FULL SCREEN  < %s >" % ("ON" if main.settings.fullscreen else "OFF")], ["gore", "GORE  < %s >" % ("ON" if main.settings.gore else "OFF")], ["back", "BACK"]]
		"controls": _items = [["back", "BACK"]]
		"lobby" when Net.online():
			if Net.is_host():
				var game: String = "VERSUS" if _mode == "versus" else CoopMode.MODES[_coop].name.to_upper()
				_items = [["start", "START"], ["game", "GAME  < %s >" % game], ["bots", "BOTS  < %d >" % _bot_count()], ["level", "BOT SKILL  < %s >" % _skill_name()]]
				if _mode == "versus":
					_items.append(["wins", "FIRST TO  < %d >" % _wins])
				_level_items()
				_items.append(["copy", "COPY THE CODE"])
				if Net.get_host_link().long_code != "" and Net.get_host_link().status != "open":
					_items.append(["copy_long", "COPY LONG CODE"])
				_items.append(["menu", "CLOSE THE GAME"])
			else:
				_items = [["stay", "WAITING FOR THE HOST"], ["menu", "LEAVE THE GAME"]]
		"lobby":
			_items = [["start", "START"], ["bots", "BOTS  < %d >" % _bot_count()], ["level", "BOT SKILL  < %s >" % _skill_name()]]
			if _mode == "versus":
				_items.append(["wins", "FIRST TO  < %d >" % _wins])
			else:
				_items.insert(1, ["coop_mode", "MODE  < %s >" % CoopMode.MODES[_coop].name.to_upper()])
			_level_items()
			_items.append(["menu", "BACK"])
		_: _items = []
	_cursor = mini(_cursor, maxi(0, _items.size() - 1))


const LEVELS := {"numbered": "1 TO 100", "wild": "ENDLESS RANDOM", "classic": "THE TEN ARENAS", "mix": "MIX OF ALL"}
## Settings that slide. The numbers are what gets saved.
const SLIDERS := {"music": {"from": 0, "to": 10, "step": 1}, "sfx": {"from": 0, "to": 10, "step": 1}, "speed": {"from": 50, "to": 150, "step": 5}}
## Where a slider starts, right of the middle of the screen, and how long it is.
const SLIDER_X := -20.0
const SLIDER_W := 400.0

var _drag := ""
## Black bars above and below the last knockout, from 0 to 1.
var _bars := 0.0
## The start of a round: which one it is, its age, and the number shown.
var _intro_of := []
var _intro := 0.0
var _count := 0
var _count_age := 0.0


## Lava Climb and Stick Heist bring their own places.
func _level_items() -> void:
	if _mode == "coop" and _coop in ["climb", "heist"]:
		return
	_items.append(["levels", "LEVELS  < %s >" % LEVELS[main.settings.levels]])
	if main.settings.levels == "numbered":
		_items.append(["next_level", "START AT LEVEL  < %d >" % main.settings.next_level])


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
	if e is InputEventJoypadButton and e.pressed:
		_pad = e.device
	elif e is InputEventKey or e is InputEventMouseButton:
		_pad = HumanBrain.MOUSE
	if _edit.has_focus() and e is InputEventKey and not e.physical_keycode in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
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
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_drag = ""
	if e is InputEventMouseMotion and _drag != "":
		_slide_to(_drag, e.position.x)
	elif e is InputEventMouseMotion:
		for i in _rects.size():
			if _rects[i].has_point(e.position) and i != _cursor:
				_cursor = i
				Sound.play("ui_move", -8.0)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in _rects.size():
			if _rects[i].has_point(e.position):
				var id: String = _items[i][0]
				if SLIDERS.has(id):
					_drag = id
					_slide_to(id, e.position.x)
				elif id in ["bots", "level", "wins", "fullscreen", "gore", "coop_mode", "game", "levels", "next_level"]:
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
		"online": _choose_id("menu")
		"join": open("online")
		"wait": _choose_id("menu")
		"lobby", "results":
			if Net.online():
				return  # too easy to throw everyone out by accident
			main.show_menu()
		"pause": main.set_paused(false)
		"controls", "options":
			main.save()
			open(_back_to)
	Sound.play("ui_move", -6.0, 0.0, 0.7)


func _choose(i: int) -> void:
	if i >= _items.size():
		return
	Sound.play("ui_ok", -5.0)
	_choose_id(_items[i][0])


func _choose_id(id: String) -> void:
	match id:
		"versus", "coop": _open_lobby(id)
		"online", "join":
			_net_text = ""
			open(id)
		"host":
			main.save()
			Net.host_session([_pad])
		"paste": _edit.text = DisplayServer.clipboard_get().strip_edges().left(128)
		"connect":
			main.save()
			Net.join_session(_edit.text, [_pad])
		"copy": _copy(Net.get_join_code(), "Code copied. Send it to your friends")
		"copy_long": _copy(Net.get_host_link().long_code, "Long code copied. It holds your internet address, so only send it to friends")
		"to_lobby": Net.end_match()
		"controls", "options":
			_back_to = screen
			open(id)
		"quit": get_tree().quit()
		"resume": main.set_paused(false)
		"menu":
			Net.leave_session()
			main.save()
			main.show_menu()
		"again": main.rematch()
		"back": _go_back()
		"start": _start()
		_: _adjust(1)


func _adjust(d: int) -> void:
	if _items.is_empty():
		return
	if Net.is_host() and _items[_cursor][0] in ["game", "bots", "level", "wins"]:
		_adjust_online(_items[_cursor][0], d)
		return
	match _items[_cursor][0]:
		"music", "sfx", "speed":
			var k: String = _items[_cursor][0]
			var s: Dictionary = SLIDERS[k]
			main.settings[k] = clampi(main.settings[k] + d * s.step, s.from, s.to)
			main.apply()
		"fullscreen": main.toggle_fullscreen()
		"gore":
			main.settings.gore = not main.settings.gore
			main.apply()
		"wins": _wins = clampi(_wins + d, 1, 15)
		"coop_mode":
			var all := CoopMode.MODES.keys()
			_coop = all[wrapi(all.find(_coop) + d, 0, all.size())]
		"level": _skill = clampi(_skill + d, 0, 2)
		"levels":
			var ways := LEVELS.keys()
			main.settings.levels = ways[wrapi(ways.find(main.settings.levels) + d, 0, ways.size())]
		"next_level": main.settings.next_level = wrapi(main.settings.next_level + d, 1, Generator.COUNT + 1)
		"bots":
			if d > 0:
				_add_bot()
			else:
				_drop_bot()
		_: return
	Sound.play("ui_move", -6.0)
	_build_items()


## Sets a slider to where the mouse is.
func _slide_to(id: String, x: float) -> void:
	var s: Dictionary = SLIDERS[id]
	var k := clampf((x - size.x * 0.5 - SLIDER_X) / SLIDER_W, 0.0, 1.0)
	var value := clampi(snappedi(int(lerpf(s.from, s.to, k) + 0.5), s.step), s.from, s.to)
	if value != main.settings[id]:
		main.settings[id] = value
		main.apply()
		Sound.play("ui_move", -6.0)


func _adjust_online(id: String, d: int) -> void:
	match id:
		"game":
			var all: Array = ["versus"] + CoopMode.MODES.keys()
			var now: String = all[wrapi(all.find("versus" if _mode == "versus" else _coop) + d, 0, all.size())]
			if now != "versus":
				Net.lobby.coop = now
			Net.set_choice("game", "versus" if now == "versus" else "coop")
		"bots": Net.set_bots(_bot_count() + d)
		"level": Net.set_choice("skill", clampi(_skill + d, 0, 2))
		"wins": Net.set_choice("wins", clampi(_wins + d, 1, 15))
	Sound.play("ui_move", -6.0)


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
	if Net.online():
		var before: int = Net._pads.size()
		Net.add_pad(device)
		return Net._pads.size() > before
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
	if Net.is_host():
		start_online()
		return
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
	main.start_fight(_mode, roster, _wins, _coop)
	open("hud")


# ---- drawing ---------------------------------------------------------------

func _process(dt: float) -> void:
	size = get_viewport_rect().size
	_place_edit()
	var real := dt / maxf(0.05, Engine.time_scale)
	_age += real
	_tick_intro(real)
	queue_redraw()


func _write(at: Vector2, s: String, px: int, tint := PAPER, font: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0.0) -> void:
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
		"pause":
			_draw_simple("PAUSED")
			_write(Vector2(size.x * 0.5, 330), fight.level_title() if is_instance_valid(fight) else "", 40, PAPER)
		"options":
			_draw_simple("OPTIONS")
			if Net.online() and _items[_cursor][0] == "speed":
				_write(Vector2(size.x * 0.5, 920), "Online, the host's speed counts for everyone", 32, PAPER)
		"results": _draw_results()
		"controls": _draw_controls()
		"online", "join", "wait": _draw_online()
	if Time.get_ticks_msec() < _note_until:
		_write(Vector2(size.x * 0.5, size.y - 30 if screen != "lobby" else 48.0), _note, 28, PAPER)
	if fight and is_instance_valid(fight) and fight.wipe > 0.0:
		var k := fight.wipe * fight.wipe
		draw_rect(Rect2(0, 0, size.x, size.y * 0.5 * k), INK)
		draw_rect(Rect2(0, size.y * (1.0 - 0.5 * k), size.x, size.y * 0.5 * k), INK)


func _draw_online() -> void:
	_shade(0.72)
	_write(Vector2(size.x * 0.5, 190), "PLAY ONLINE" if screen != "join" else "JOIN A GAME", 96, GOLD, _big)
	if screen == "online":
		_write(Vector2(size.x * 0.5, 315), "Your name", 30, PAPER)
	elif screen == "join":
		_write(Vector2(size.x * 0.5, 315), "Ask the host for the code shown in their lobby", 30, PAPER)
	if screen == "wait":
		_write(Vector2(size.x * 0.5, 430), _net_text + "...".left(1 + int(_age * 2.0) % 3), 40, PAPER)
		_menu(size.x * 0.5, 640)
		return
	_menu(size.x * 0.5, 540, 58, 82)
	_wrapped(Vector2(size.x * 0.5, 840), _net_text, 30, Color(1, 0.75, 0.6))


func _wrapped(at: Vector2, s: String, px: int, tint: Color, width := 1300.0) -> void:
	var line := ""
	for word: String in s.replace("\n", " ").split(" ", false):
		if _text.get_string_size(line + " " + word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			_write(at, line, px, tint)
			at.y += px * 1.35
			line = word
		else:
			line = (line + " " + word).strip_edges()
	_write(at, line, px, tint)


func _shade(a := 0.6) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.12, a))


func _menu(x: float, y: float, px := 64, gap := 88.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	for i in _items.size():
		var on := i == _cursor
		var s: String = _items[i][1]
		if SLIDERS.has(_items[i][0]):
			_draw_slider(_items[i][0], s, y + i * gap, px, gap, on)
			continue
		var p := px + (10 if on else 0)
		var w := _big.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x
		var at := Vector2(x + (sin(_age * 7.0) * 3.0 if on else 0.0), y + i * gap)
		var left := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
		var r := Rect2(left - 26, at.y - gap * 0.72, w + 52, gap * 0.94)
		_rects.append(r)
		if on:
			_panel(r, Color(1, 1, 1, 0.14), 10)
		_write(at, s, p, PAPER if on else Color(0.95, 0.92, 1, 0.92), _big, align)


func _draw_slider(id: String, label: String, y: float, px: int, gap: float, on: bool) -> void:
	var s: Dictionary = SLIDERS[id]
	var mid := size.x * 0.5
	var r := Rect2(mid - 560, y - gap * 0.72, 1120, gap * 0.94)
	_rects.append(r)
	if on:
		_panel(r, Color(1, 1, 1, 0.14), 10)
	var tint := PAPER if on else Color(0.95, 0.92, 1, 0.92)
	_write(Vector2(mid + SLIDER_X - 50, y), label, px, tint, _big, HORIZONTAL_ALIGNMENT_RIGHT)
	var k := inverse_lerp(s.from, s.to, main.settings[id])
	var at := Vector2(mid + SLIDER_X, r.get_center().y)
	_panel(Rect2(at - Vector2(0, 7), Vector2(SLIDER_W, 14)), Color(INK, 0.9), 7)
	if k > 0.03:
		_panel(Rect2(at - Vector2(0, 7), Vector2(SLIDER_W * k, 14)), GOLD, 7)
	if id == "speed":
		# The normal speed is marked, so it is easy to go back to.
		draw_rect(Rect2(at + Vector2(SLIDER_W * inverse_lerp(s.from, s.to, 100) - 2, -20), Vector2(4, 40)), Color(PAPER, 0.5))
	draw_circle(at + Vector2(SLIDER_W * k, 0), 21 if on else 17, PAPER)
	_write(Vector2(at.x + SLIDER_W + 45, y), "%d%s" % [main.settings[id], "%" if id == "speed" else ""], int(px * 0.8), tint, _big, HORIZONTAL_ALIGNMENT_LEFT)


## Closes up when there are too many rows for the space down to the bottom.
func _tight_menu(y: float, px: int, gap: float) -> void:
	var g := minf(gap, (1046.0 - y) / maxf(1.0, _items.size() - 1))
	_menu(size.x * 0.5, y, mini(px, int(g * 0.76)), g)


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, size.x * 0.46, size.y), Color(0.06, 0.04, 0.12, 0.62))
	draw_colored_polygon([Vector2(size.x * 0.46, 0), Vector2(size.x * 0.54, 0), Vector2(size.x * 0.46, size.y)], Color(0.06, 0.04, 0.12, 0.62))
	draw_set_transform(Vector2(110, 250), 0.0, Vector2.ONE)
	_write(Vector2.ZERO, "MEGA", 150, GOLD, _big, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(0, 130), "STICKMAN", 126, PAPER, _big, HORIZONTAL_ALIGNMENT_LEFT)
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
	_write(Vector2(size.x * 0.5, 150), "VERSUS" if _mode == "versus" else CoopMode.MODES[_coop].name.to_upper(), 96, GOLD, _big)
	_write(Vector2(size.x * 0.5, 205), "Last stick standing wins the round" if _mode == "versus" else CoopMode.MODES[_coop].blurb, 34, PAPER)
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
			_write(Vector2(c.x, r.end.y - 24), _slot_note(_slots[i]), 25, Color(1, 1, 1, 0.85))
		else:
			_write(Vector2(c.x, c.y + 14), "PRESS TO JOIN" if not Net.online() else "OPEN", 36, Color(1, 1, 1, 0.55 + 0.3 * sin(_age * 4.0)))
	if Net.online():
		_draw_online_lobby()
		return
	_write(Vector2(size.x * 0.5, 608), "Join:  gamepad X or A   /   E for WASD + mouse   /   comma or numpad 1 for arrow keys", 29, PAPER)
	_tight_menu(700, 54, 76)


func _slot_note(s: Dictionary) -> String:
	if s.device == null:
		return "BOT"
	if s.get("peer", 1) == 1 and not Net.is_host() and Net.online():
		return "HOST"
	if not Net.online() or s.peer == multiplayer.get_unique_id():
		return HumanBrain.label(s.device)
	return "%d ms" % Net.pings.get(s.peer, 0)


func _draw_online_lobby() -> void:
	if not Net.is_host():
		_menu(size.x * 0.5, 700, 50, 76)
		return
	_write(Vector2(size.x * 0.5, 618), "Room code:  " + Net.get_join_code(), 46, GOLD, _big)
	_tight_menu(688, 38, 51)
	var link := Net.get_host_link()
	if not link.text.is_empty():
		_wrapped(Vector2(330, 700), link.text, 22, Color(1, 1, 1, 0.8), 500.0)


func _stick(at: Vector2, tint: Color, seed_no: int) -> void:
	var b := sin(_age * 7.0 + seed_no) * 4.0
	var pts := [[Vector2(0, -34 + b), Vector2(0, 26 + b)], [Vector2(0, -22 + b), Vector2(30, -6 + b)], [Vector2(30, -6 + b), Vector2(40, -40 + b)],
		[Vector2(0, -22 + b), Vector2(14, 2 + b)], [Vector2(14, 2 + b), Vector2(38, -20 + b)],
		[Vector2(0, 26 + b), Vector2(20, 52)], [Vector2(20, 52), Vector2(14, 84)], [Vector2(0, 26 + b), Vector2(-16, 56)], [Vector2(-16, 56), Vector2(-30, 84)]]
	for s: Array in pts:
		draw_line(at + s[0], at + s[1], tint, 11.0, true)
		draw_circle(at + s[0], 5.5, tint)
		draw_circle(at + s[1], 5.5, tint)
	draw_circle(at + Vector2(4, -58 + b), 23.0, tint)


func _draw_results() -> void:
	_shade(0.62)
	if result.get("mode") == "coop":
		_write(Vector2(size.x * 0.5, 250), result.title, 120, Color(0.55, 1, 0.5) if result.won else Color(1, 0.35, 0.35), _big)
		_write(Vector2(size.x * 0.5, 350), result.line, 50, PAPER)
		_write(Vector2(size.x * 0.5, 450), "%d points" % result.score, 70, GOLD)
		_write(Vector2(size.x * 0.5, 520), "New best!" if result.get("record", false) else "Best: %d" % main.settings["best_" + str(result.coop)], 40, PAPER)
	else:
		var tint: Color = Fight.COLORS[result.winner].lightened(0.2)
		draw_set_transform(Vector2(size.x * 0.5, 280), 0.0, Vector2.ONE)
		_write(Vector2.ZERO, "%s WINS!" % str(result.name).to_upper(), 130, tint, _big)
		draw_set_transform(Vector2.ZERO)
		var n: int = result.wins.size()
		for i in n:
			_write(Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 300, 410), fight.roster[i].name, 40, Fight.COLORS[i].lightened(0.2))
			_write(Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 300, 490), str(result.wins[i]), 72, PAPER, _big)
	_menu(size.x * 0.5, 690)


func _draw_controls() -> void:
	_shade(0.8)
	_write(Vector2(size.x * 0.5, 130), "HOW TO FIGHT", 84, GOLD, _big)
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
		"Jump at a ledge to grab it, then hold up or toward it to climb.  Down lets go.",
		"Hold jump in mid-air to catch a rope or hook.  Left and right swing, up and down climb, jump lets go.",
		"Hit, shoot or grab a switch to change the level.  Glass, planks, crates and barrels all break.",
		"Kick changes with direction: up is a head kick, down is a sweep, running is a flying teep.",
		"Hold up and punch for an uppercut.  In the air, kick to dropkick, or hold down and kick to stomp.",
		"Block just before a hit lands to parry it.  Parried bullets fly back at the shooter.",
		"Grabs beat blocks.  Then punch for knees, or kick to throw.  Hold back or up for a suplex.",
		"Tap a direction while blocking to roll.  Punch someone on the floor for ground and pound.",
		"Hold down to lie flat, under the bullets, and crawl.  Down and jump drops through thin platforms.",
		"In co-op, hold grab beside a fallen friend to revive them.",
	]
	for i in tips.size():
		_write(Vector2(size.x * 0.5, 596 + i * 38), tips[i], 27, Color(0.93, 0.93, 1), null, HORIZONTAL_ALIGNMENT_CENTER, 0.1)
	_menu(size.x * 0.5, 1010, 54, 76)


# ---- the start of a round --------------------------------------------------

func _tick_intro(real: float) -> void:
	if fight == null or not is_instance_valid(fight) or get_tree().paused:
		return
	_intro += real
	_count_age += real
	var id := [fight.get_instance_id(), fight.epoch]
	if fight.count > 0 and id != _intro_of:
		_intro_of = id
		_intro = 0.0
	if fight.count != _count:
		_count = fight.count
		_count_age = 0.0


## Whether someone at this computer plays this fighter.
func _is_mine(f: Fighter) -> bool:
	if f.index >= fight.roster.size() or not fight.players.has(f):
		return false
	var r: Dictionary = fight.roster[f.index]
	return r.device != null and (not Net.online() or r.get("peer", 1) == multiplayer.get_unique_id())


## Counts down, and shows everyone at this computer where they are.
func _draw_intro() -> void:
	if _intro_of != [fight.get_instance_id(), fight.epoch]:
		return
	var fade := 1.0 if fight.count > 0 else clampf(1.0 - _count_age / 0.8, 0.0, 1.0)
	if fade <= 0.0:
		return
	var mine := fight.players.filter(func(f: Fighter) -> bool: return f.alive() and _is_mine(f))
	for f: Fighter in mine:
		_show_where(fight.camera.unproject_position(f.center()), f.color.lightened(0.15), fade, mine.size() == 1)
	var at := Vector2(size.x * 0.5, size.y * 0.56)
	var pop := 1.0 + 0.6 * pow(maxf(0.0, 1.0 - _count_age * 4.0), 2.0)
	if fight.count > 0:
		_write(at + Vector2(0, 60 * pop), str(fight.count), int(230 * pop), Color(GOLD, clampf(_count_age * 8.0, 0.0, 1.0)), _big, HORIZONTAL_ALIGNMENT_CENTER, 0.09)
	else:
		_write(at + Vector2(0, 50 * pop), "FIGHT!", int(190 * pop), Color(PAPER, fade), _big, HORIZONTAL_ALIGNMENT_CENTER, 0.09)


## A light from above, rings that close in and an arrow, all in the player's colour.
func _show_where(p: Vector2, tint: Color, fade: float, alone: bool) -> void:
	var t := _intro
	if alone:
		# The rest of the screen goes dark for a moment, around a circle that closes in on them.
		var shut := ease(clampf(t / 0.8, 0.0, 1.0), 0.3)
		var dark := 0.5 * clampf(t * 4.0, 0.0, 1.0) * clampf((2.2 - t) * 1.6, 0.0, 1.0)
		if dark > 0.0:
			var hole := lerpf(1100.0, 125.0, shut)
			draw_arc(p, hole + 1500.0, 0, TAU, 96, Color(INK, dark), 3000.0, true)
	var glow := Color(tint, 0.34 * fade)
	var none := Color(tint, 0.0)
	for side: float in [-1.0, 1.0]:
		draw_polygon([Vector2(p.x, 0), Vector2(p.x + side * 26, 0), Vector2(p.x + side * 62, p.y + 45), Vector2(p.x, p.y + 45)], [glow, none, none, glow])
	for i in 3:
		var k := (t - 0.1 - i * 0.22) / 0.75
		if k > 0.0 and k < 1.0:
			draw_arc(p, lerpf(620.0, 58.0, ease(k, 0.4)), 0, TAU, 72, Color(tint, k * fade), 5.0 + 5.0 * k, true)
	draw_arc(p, 58.0 + 5.0 * sin(t * 8.0), 0, TAU, 48, Color(tint, fade * clampf(t - 0.6, 0.0, 1.0)), 6.0, true)
	var tip := p - Vector2(0, 82 + 16.0 * absf(sin(t * 5.0)))
	for grow: float in [7.0, 0.0]:
		var c := Color(INK if grow > 0.0 else tint, fade)
		draw_colored_polygon([tip + Vector2(0, grow * 1.6), tip + Vector2(-30 - grow * 1.4, -34 - grow), tip + Vector2(30 + grow * 1.4, -34 - grow)], c)
		draw_rect(Rect2(tip + Vector2(-12 - grow, -66 - grow), Vector2(24 + grow * 2, 33 + grow)), c)


func _life_line(p: Vector2, f: Fighter) -> void:
	draw_rect(Rect2(p - Vector2(28, 3), Vector2(56, 6)), Color(INK, 0.6))
	draw_rect(Rect2(p - Vector2(28, 3), Vector2(56 * f.hp / f.max_hp, 6)), f.color)


## What is left in the gun: a little row of cartridges, or a bar for the big magazines.
func _draw_rounds(p: Vector2, f: Fighter) -> void:
	var full: int = Weapons.DEFS[f.weapon].ammo
	var low := f.ammo <= maxi(1, full / 5)
	var tint := Color(1, 0.35, 0.3) if low and fmod(_age, 0.3) < 0.2 else Color(1, 0.88, 0.5)
	if full > 16:
		draw_rect(Rect2(p - Vector2(25, 3), Vector2(50, 5)), Color(INK, 0.6))
		draw_rect(Rect2(p - Vector2(25, 3), Vector2(50.0 * f.ammo / full, 5)), tint)
		return
	for i in full:
		var x := p.x + (i - (full - 1) * 0.5) * 5.5
		draw_rect(Rect2(x - 1.5, p.y - 4, 3, 8), tint if i < f.ammo else Color(INK, 0.55))


func _draw_hud() -> void:
	if fight.remote and (not fight.arena or fight.replica.silence() > 1.5):
		_write(Vector2(size.x * 0.5, size.y * 0.5), "Waiting for the host", 40, PAPER)
	if not fight.arena:
		return
	var list := fight.players
	if fight.mode == "versus":
		# Rounds won, and nothing else to look at.
		for i in mini(list.size(), fight.wins.size()):
			var x := size.x * 0.5 + (i - (list.size() - 1) * 0.5) * 110.0
			draw_circle(Vector2(x, 58), 34, Color(INK, 0.55))
			_write(Vector2(x, 75), str(fight.wins[i]), 48, list[i].color if list[i].alive() else Color(0.5, 0.5, 0.55), null, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	var cam := fight.camera
	for f in list:
		# Name tags, so everyone can find themselves in the chaos.
		var c := f.center()
		if cam.is_position_behind(c):
			continue
		var p := cam.unproject_position(c + Vector3(0, 1.15 * f.size, 0))
		if f.alive():
			var human: bool = f.index < fight.roster.size() and fight.roster[f.index].device != null
			if human and screen == "hud" and (fight.count > 0 and not _is_mine(f) or p != p.clamp(Vector2.ZERO, size)):
				# Where the friends start, and anyone who is off screen.
				var q := p.clamp(Vector2(50, 60), size - Vector2(50, 60))
				draw_colored_polygon([q + Vector2(-9, -12), q + Vector2(9, -12), q], f.color)
			if _lag_hp.get(f, f.hp) != f.hp:
				_hurt_at[f] = _age
			_lag_hp[f] = f.hp
			var fresh: float = _age - _hurt_at.get(f, -9.0)
			if fight.mode == "coop" or (fresh < 1.4 and fresh >= 0.0):
				_life_line(p, f)
			if human and f.weapon != "" and f.weapon != "loot":
				_draw_rounds(p - Vector2(0, 13), f)
		elif not f.alive() and fight.mode == "coop":
			var k := fight.revive_progress(f)
			var beat := 1.0 + 0.12 * sin(_age * 7.0)
			draw_circle(p + Vector2(0, 30), 17, Color(INK, 0.8))
			draw_rect(Rect2(p + Vector2(-9, 30 - 3) * Vector2(beat, 1), Vector2(18 * beat, 6)), Color(1, 0.35, 0.4))
			draw_rect(Rect2(p + Vector2(-3, 30 - 9 * beat), Vector2(6, 18 * beat)), Color(1, 0.35, 0.4))
			draw_arc(p + Vector2(0, 30), 20, 0, TAU, 32, INK, 8, true)
			if k > 0.0:
				draw_arc(p + Vector2(0, 30), 20, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(0.4, 1, 0.5), 7, true)
	if fight.mode == "coop":
		_write(Vector2(50, 78), fight.hud_left, 58, PAPER, _big, HORIZONTAL_ALIGNMENT_LEFT)
		_write(Vector2(size.x - 50, 78), "%d" % fight.score, 58, GOLD, _big, HORIZONTAL_ALIGNMENT_RIGHT)
		for f in fight.fighters:
			if f.team != 0 and f.alive() and not f in fight.bosses and f.hp < f.max_hp:
				_life_line(cam.unproject_position(f.center() + Vector3(0, 1.1 * f.size, 0)), f)
		var row := 0
		for b in fight.bosses:
			if not is_instance_valid(b):
				continue
			var bar := Rect2(size.x * 0.5 - 420, 70 + row * 88, 840, 30)
			row += 1
			_write(Vector2(size.x * 0.5, bar.position.y - 14), b.title, 44, Color(1, 0.45, 0.4) if b.alive() else Color(0.6, 0.6, 0.65), _big)
			_panel(bar.grow(5), INK, 14)
			if b.alive():
				_panel(Rect2(bar.position, Vector2(maxf(20.0, bar.size.x * b.hp / b.max_hp), bar.size.y)), Color(0.93, 0.2, 0.3), 10)
		if fight.guest and is_instance_valid(fight.guest):
			var g := fight.guest
			var bar := Rect2(size.x * 0.5 - 300, 70, 600, 26)
			_write(Vector2(size.x * 0.5, 56), g.title, 42, GOLD, _big)
			_panel(bar.grow(5), INK, 14)
			if g.alive():
				_panel(Rect2(bar.position, Vector2(maxf(20.0, bar.size.x * g.hp / g.max_hp), bar.size.y)), GOLD if g.hp > g.max_hp * 0.3 or fmod(_age, 0.4) < 0.25 else Color(1, 0.2, 0.2), 10)
		if fight.hud_tip != "":
			_write(Vector2(size.x * 0.5, 100 + row * 88), fight.hud_tip, 32, PAPER)
	_bars = move_toward(_bars, 1.0 if is_instance_valid(fight.focus) else 0.0, 0.05)
	if _bars > 0.0:
		var h := size.y * 0.1 * ease(_bars, 0.4)
		draw_rect(Rect2(0, 0, size.x, h), INK)
		draw_rect(Rect2(0, size.y - h, size.x, h), INK)
	if screen == "hud":
		_draw_intro()
	if fight.banner != "" and fight.banner_age < 1.5 and screen == "hud":
		var t := fight.banner_age
		var tint := fight.banner_color
		tint.a = clampf((1.5 - t) * 4.0, 0.0, 1.0)
		_write(Vector2(size.x * 0.5, size.y * 0.3), fight.banner, 84, tint, _big, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
