extends Node3D
## Top level: owns the current fight, the menus and saved settings.

const SAVE := "user://settings.cfg"

var fight: Fight
var ui: Ui
var settings := {"music": 8, "sfx": 9, "speed": 100, "fullscreen": true, "gore": true, "player_name": "", "levels": "numbered", "next_level": 1,
	"best_survival": 0, "best_chicken": 0, "best_climb": 0, "best_chained": 0, "best_heist": 0, "best_bossrush": 0}
var last_setup := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_load()
	Net.main = self
	Net.player_name = settings.player_name
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Ui.new()
	ui.main = self
	layer.add_child(ui)
	# Developer tools: automated play and screenshots, run with "-- --autotest".
	var args := OS.get_cmdline_user_args()
	if args.has("--autotest"):
		add_child(load("res://scripts/autotest.gd").new())
	elif args.has("--net-test"):
		add_child(load("res://net/tests/peer.gd").new())
	else:
		show_menu()


func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


func show_menu() -> void:
	start_fight("demo", _bots(4))
	ui.open("title")


func _bots(n: int) -> Array:
	var names := Fight.BOT_NAMES.duplicate()
	names.shuffle()
	var out := []
	for i in n:
		out.append({"device": null, "name": names[i], "skill": 0.65})
	return out


func start_fight(mode: String, roster: Array, target_wins := 5, coop := "survival") -> void:
	get_tree().paused = false
	HumanBrain.asleep = false
	if fight:
		remove_child(fight)
		fight.free()
	fight = Fight.new()
	fight.process_mode = Node.PROCESS_MODE_PAUSABLE
	fight.mode = mode
	fight.roster = roster
	fight.coop = coop
	fight.target_wins = target_wins
	fight.levels = settings.levels if mode != "demo" else "mix"
	fight.level_no = settings.next_level
	fight.level_started.connect(func(n: int) -> void: settings.next_level = n)
	fight.finished.connect(_on_finished)
	if Net.is_host() and mode != "demo":
		Net.begin_match(fight)
	if mode != "demo":
		last_setup = {"mode": mode, "roster": roster, "wins": target_wins, "coop": coop}
	add_child(fight)
	ui.fight = fight


## Shows a fight that is running on the host's computer.
func start_remote(setup: Dictionary) -> void:
	get_tree().paused = false
	HumanBrain.asleep = false
	if fight:
		remove_child(fight)
		fight.free()
	fight = Fight.new()
	fight.remote = true
	fight.mode = setup.mode
	fight.coop = setup.coop
	fight.target_wins = setup.wins
	fight.finished.connect(_on_finished)
	add_child(fight)
	ui.fight = fight
	ui.open("hud")


func rematch() -> void:
	if Net.is_host():
		ui.start_online()
		return
	start_fight(last_setup.mode, last_setup.roster, last_setup.wins, last_setup.coop)
	ui.open("hud")


func _on_finished(result: Dictionary) -> void:
	if Net.sharing:
		Net.tell_result(result)
	if result.mode == "coop":
		var key := "best_" + str(result.coop)
		result.record = result.score > settings[key]
		settings[key] = maxi(settings[key], result.score)
		save()
	if not fight.remote and fight.arena.id.begins_with("level:") and fight.levels == "numbered":
		# The next game carries on from here.
		settings.next_level = settings.next_level % Generator.COUNT + 1
		save()
	ui.result = result
	HumanBrain.asleep = false
	ui.open("results")


func set_paused(on: bool) -> void:
	# The others are still playing, so an online fight goes on behind the menu.
	get_tree().paused = on and not Net.online()
	HumanBrain.asleep = on and Net.online()
	ui.open("pause" if on else "hud")


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) == OK:
		for k: String in settings:
			settings[k] = c.get_value("game", k, settings[k])
	apply()


func save() -> void:
	var c := ConfigFile.new()
	for k: String in settings:
		c.set_value("game", k, settings[k])
	c.save(SAVE)


func apply() -> void:
	Fx.set_speed(settings.speed)
	Fx.gore = settings.gore
	for pair: Array in [["Music", settings.music, -8.5], ["Sfx", settings.sfx, 2.0]]:
		var bus := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_mute(bus, pair[1] == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(pow(pair[1] / 10.0, 1.6)) + pair[2] if pair[1] > 0 else -80.0)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--autotest"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


func toggle_fullscreen() -> void:
	settings.fullscreen = not settings.fullscreen
	apply()
	save()
