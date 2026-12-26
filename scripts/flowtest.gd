extends Node
## Drives the real menus with fake key presses, from title to results.
## Run with: godot --headless --path . -- --autotest --flow=1

var main: Node
var _fails := 0


func _ready() -> void:
	main = get_parent().get_parent()
	main.show_menu()
	_go()


func _key(k: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _tap(k: Key) -> void:
	_key(k)
	await _ticks(6)
	_key(k, false)
	await _ticks(6)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _real(ms: int) -> void:
	await get_tree().create_timer(ms / 1000.0, true, false, true).timeout


func _expect(what: String, ok: bool) -> void:
	print("%s  %s" % ["pass" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _go() -> void:
	var ui: Ui = main.ui
	await _real(1200)
	await _tap(KEY_DOWN); await _tap(KEY_DOWN); await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_expect("how to fight opens", ui.screen == "controls")
	await _real(300)
	await _tap(KEY_ESCAPE)
	_expect("escape returns to title", ui.screen == "title")
	await _real(300)
	ui.open("options")
	await _real(300)
	await _tap(KEY_DOWN); await _tap(KEY_DOWN); await _tap(KEY_RIGHT)
	_expect("the speed slider makes the game faster", main.settings.speed == 105 and Engine.physics_ticks_per_second == 111)
	await _tap(KEY_LEFT)
	_expect("and back to normal", main.settings.speed == 100 and Engine.physics_ticks_per_second == 106)
	ui.open("title")
	await _real(300)
	await _tap(KEY_ENTER)
	_expect("versus lobby opens with 3 bots", ui.screen == "lobby" and ui._slots.size() == 3)
	await _real(300)
	await _tap(KEY_E)
	await _tap(KEY_COMMA)
	_expect("two keyboard players join, bots make room", ui._slots.size() == 4 and ui._bot_count() == 2)
	await _tap(KEY_E)
	_expect("same player cannot join twice", ui._slots.size() == 4 and ui._bot_count() == 2)
	ui._wins = 1
	await _tap(KEY_ENTER)
	_expect("fight starts", ui.screen == "hud" and main.fight.mode == "versus" and main.fight.players.size() == 4)
	for f: Fighter in main.fight.players.slice(2):
		f.brain = null
	await _real(1200)
	_expect("everyone waits for the countdown", not main.fight.live and main.fight.count == 2)
	await _real(2600)
	_expect("the countdown ends", main.fight.live and main.fight.count == 0)
	var me: Fighter = main.fight.players[0]
	var p2: Fighter = main.fight.players[1]
	_key(KEY_LEFT); await _ticks(30)
	_expect("arrow keys steer player 2 only", p2.ctl.move.x == -1.0 and me.ctl.move.x == 0.0)
	_key(KEY_LEFT, false)
	_key(KEY_SPACE); await _ticks(8)
	_expect("player 1 jumps", me.mover.velocity.y > 5.0)
	_key(KEY_SPACE, false)
	await _ticks(200)
	_key(KEY_J); await _ticks(3)
	_expect("player 1 punches", me.state == Fighter.ATTACK)
	_key(KEY_J, false); await _ticks(90)
	_key(KEY_L); await _ticks(10)
	_expect("player 1 blocks", me.blocking)
	_key(KEY_L, false); await _ticks(10)
	await _tap(KEY_ESCAPE)
	_expect("pause", ui.screen == "pause" and get_tree().paused)
	await _real(300)
	await _tap(KEY_ENTER)
	_expect("resume", ui.screen == "hud" and not get_tree().paused)
	for f: Fighter in main.fight.players.slice(1):
		f.die()
	await _real(2200)
	_expect("the last knockout goes on in super slow motion", Engine.time_scale < 0.25 and main.fight.focus != null)
	await _real(1700)
	_expect("and then the winner is called", Engine.time_scale > 0.8 and main.fight.banner.ends_with("WINS"))
	await _real(4000)
	_expect("results for player 1", ui.screen == "results" and ui.result.get("winner") == 0)
	await _tap(KEY_ENTER)
	_expect("rematch", ui.screen == "hud" and main.fight.round_no == 1)
	main.show_menu()
	await _real(300)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	await _real(300)
	await _tap(KEY_ENTER)
	_expect("co-op starts solo", main.fight.mode == "coop" and main.fight.players.size() == 1)
	_expect("co-op is survival by default", main.fight.coop == "survival")
	await _real(6500)
	_expect("wave 1 brings bad guys", main.fight.wave == 1 and main.fight.standing(false) > 0)
	main.fight.players[0].die()
	await _real(4000)
	_expect("co-op results", ui.screen == "results" and ui.result.get("wave") == 1)
	main.show_menu()
	await _real(300)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	await _real(300)
	await _tap(KEY_DOWN)
	await _tap(KEY_RIGHT); await _tap(KEY_RIGHT)
	await _tap(KEY_UP)
	await _tap(KEY_ENTER)
	_expect("the mode picker starts Lava Climb", main.fight.coop == "climb" and main.fight.arena.def.has("tall"))
	await _online(ui)
	print("FLOW ", "OK" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(_fails)


func _online(ui: Ui) -> void:
	# Nothing may leave this computer during a test.
	Net.introducer.base_url = "http://127.0.0.1:9"
	Net.finder.stun_servers = PackedStringArray(["127.0.0.1:9"])
	Net.finder.use_upnp = false
	main.show_menu()
	await _real(300)
	await _tap(KEY_DOWN); await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_expect("play online opens", ui.screen == "online")
	await _real(300)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_expect("join asks for a code", ui.screen == "join" and ui._edit.visible)
	ui._edit.text = "nonsense"
	await _real(300)
	await _tap(KEY_ENTER)
	_expect("a wrong code is explained", ui.screen == "online" and ui._net_text.contains("room code"))
	await _real(300)
	await _tap(KEY_ENTER)
	for i in 100:
		await _real(100)
		if ui.screen == "lobby":
			break
	_expect("hosting opens a lobby with a code", ui.screen == "lobby" and Net.get_join_code().length() == 11)
	await _real(300)
	await _tap(KEY_DOWN)
	await _tap(KEY_RIGHT)
	_expect("the host changes the game", Net.lobby.coop == "chicken" and Net.lobby.game == "coop")
	await _tap(KEY_UP)
	await _tap(KEY_ENTER)
	_expect("the host starts it", ui.screen == "hud" and main.fight.coop == "chicken")
	await _real(300)
	await _tap(KEY_ESCAPE)
	_expect("an online fight goes on behind the menu", ui.screen == "pause" and not get_tree().paused)
	ui._choose_id("menu")
	_expect("leaving goes back to the title", ui.screen == "title" and not Net.online())
