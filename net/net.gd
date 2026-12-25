extends Node
## Online play. Autoloaded as Net.
##
## Getting two homes connected works as it does in Venturer: the host's computer
## runs the game over UDP, friends join with a short room code, and sealed
## introductions through ntfy.sh, STUN, UPnP and hole punching find a way
## through the routers. The half below that is this game's own: the lobby, the
## buttons friends press, and the picture of the fight the host sends back.

signal state_changed(state: String)      ## "offline", "hosting", "joining", "lobby", "fight" or "reconnecting"
signal join_failed(reason: String)
signal connection_progress(text: String)
signal host_link_changed(status: String, text: String)
signal notice(text: String)
signal lobby_changed

const PROTOCOL := 1
const DEFAULT_PORT := 24652
const MAX_PEERS := 4
const MAX_SLOTS := 4
const REJOIN_LIMIT_S := 60.0
const HOST_GONE_S := 12.0
const AUTH_LIMIT_S := 10.0
const SILENCE_S := 20.0           ## the introduction service may be quiet this long before the host hears of it
const RENEW_WAY_S := 10800.0
const KNOCK_AGAIN_MS := 60000

const CH_SNAP := 1
const CH_KEYS := 2
const CH_FX := 3

var introducer: Introducer
var finder: AddressFinder
var player_id := ""
var player_name := ""
## What everyone sees: {game, coop, wins, skill, slots: [{peer, seat, pad, name, host_name, gone}]}.
## A slot without a pad is a bot.
var lobby := {}
## True on the host while a fight is being shown to friends.
var sharing := false
var pings := {}
var main: Node

var _state := "offline"
var _epoch := 0
var _code: RoomCode
var _code_ready := false
var _hosting := false
var _host_link := {"status": "", "text": "", "port": 0, "long_code": ""}
var _way := {}                 ## host: what is known of the way in: outside, router, firewall, introduced
var _finding_way := false
var _way_age := 0.0
var _silence := 0.0
var _seats: Array[Dictionary] = []      # host only: one for each computer
var _peer: ENetMultiplayerPeer
var _port := 0
var _banned := {}
var _challenges := {}
var _budget := {}
var _punches: Array[Dictionary] = []
var _punch_timer := 0.0
var _keepalive := 0.0
var _ping_timer := 0.0
var _offer := {}
var _offer_age := 0.0

# Client
var _last_route := {}
var _auth_reply := {}
var _client_nonce := PackedByteArray()
var _connected := false
var _knocked_at := -1000000
var _knocked_for := 0.0        # the host's introduction that the last knock answered
var _progress_quiet := false   # the steps of calling again would hide what matters more
var _pads: Array = [-1]
var _brains := {}              # pad -> HumanBrain reading it
var _presses := {}             # pad -> how often each button has gone down
var _keys_at := 0

# Host, during a fight
var _match := 0
var _setup := {}
var _replica := Replica.new()
var _snap_tick := 0
## Game time, which slow motion slows down.
var _snap_clock := 0.0
var _hud_sent := PackedByteArray()
var _hud_wait := 0.0
var _fx: Array = []
var _fx_depth := 0
var _keys := {}                # "seat/pad" -> RemoteBrain


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	introducer = Introducer.new()
	finder = AddressFinder.new()
	add_child(introducer)
	add_child(finder)
	introducer.message_received.connect(_on_introduction)
	introducer.reachable_changed.connect(_on_introducer_reachable)
	introducer.woke.connect(func() -> void: _way_age = maxf(_way_age, 60.0))
	player_id = _load_player_id()
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.allow_object_decoding = false
	api.auth_callback = _on_auth
	api.auth_timeout = AUTH_LIMIT_S
	api.peer_authenticating.connect(_on_peer_authenticating)
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(func() -> void: _connected = true)
	api.server_disconnected.connect(_on_server_lost)


# ---- the lobby -------------------------------------------------------------

func online() -> bool:
	return _state != "offline"


func host_session(pads: Array) -> void:
	if _state != "offline":
		return
	_epoch += 1
	_hosting = true
	_reset_session()
	_pads = pads
	_seats.append({"peer_id": 1, "id": player_id, "name": clean_name(player_name), "connected": true, "live": true, "pads": pads, "heard": 0})
	lobby = {"game": "coop", "coop": "survival", "wins": 5, "skill": 1, "slots": []}
	_fill_slots()
	_set_state("hosting")
	_open_session(_epoch)


func join_session(code_or_address: String, pads: Array) -> void:
	if _state != "offline":
		return
	var target := parse_target(code_or_address)
	if target.is_empty():
		join_failed.emit("That isn't a room code. A room code has ten letters and numbers, like ABCDE-23456.")
		return
	_epoch += 1
	_hosting = false
	_reset_session()
	_pads = pads
	_code = target.code
	_last_route = {"address": target.address, "port": target.port} if not target.address.is_empty() else {}
	_set_state("joining")
	_join(_epoch, target)


func leave_session() -> void:
	if _state == "offline":
		return
	_epoch += 1
	if _hosting and _peer != null:
		_closing.rpc("%s has closed the game." % clean_name(player_name))
		if not _offer.is_empty():
			introducer.send({"type": "closed", "t": Time.get_unix_time_from_system()})
	_shut_peer(true)
	finder.close_router_port()
	_hosting = false
	_reset_session()
	_set_state("offline")
	if not _offer.is_empty():
		_offer = {}
		await get_tree().create_timer(9.0).timeout  # let the goodbye reach the service
	if _state == "offline":
		introducer.close()


## Changes one of the host's choices and tells everyone.
func set_choice(key: String, value: Variant) -> void:
	if _hosting:
		lobby[key] = value
		_push_lobby()


## Another player on this computer picks up a pad.
func add_pad(pad: int) -> void:
	if pad in _pads or lobby.get("slots", []).size() >= MAX_SLOTS and not lobby.slots.any(_is_bot):
		return
	_pads = _pads + [pad]
	if _hosting:
		_seats[0].pads = _pads
		_fill_slots()
		_push_lobby()
	elif _connected:
		_ask_pads.rpc_id(1, _pads)


func set_bots(count: int) -> void:
	if not _hosting:
		return
	var people: Array = lobby.slots.filter(func(s: Dictionary) -> bool: return not _is_bot(s))
	count = clampi(count, 0, MAX_SLOTS - people.size())
	var bots: Array = lobby.slots.filter(_is_bot).slice(0, count)
	var names := Fight.BOT_NAMES.duplicate()
	for b: Dictionary in bots:
		names.erase(b.name)
	while bots.size() < count:
		var called: String = names.pick_random()
		names.erase(called)
		bots.append({"peer": 0, "seat": "", "pad": null, "name": called, "host_name": ""})
	lobby.slots = people + bots
	_push_lobby()


static func _is_bot(slot: Dictionary) -> bool:
	return slot.pad == null


## Gives every pad on every connected computer a slot, first come first served.
func _fill_slots() -> void:
	var bots: Array = lobby.slots.filter(_is_bot)
	var slots := []
	for seat in _seats:
		if not seat.connected:
			continue
		for i in seat.pads.size():
			if slots.size() < MAX_SLOTS:
				slots.append({"peer": seat.peer_id, "seat": seat.id, "pad": seat.pads[i],
					"name": seat.name if i == 0 else "%s %d" % [seat.name, i + 1], "host_name": seat.name})
	lobby.slots = slots + bots.slice(0, MAX_SLOTS - slots.size())


func _push_lobby() -> void:
	if not _hosting:
		return
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			_take_lobby.rpc_id(seat.peer_id, lobby)
	lobby_changed.emit()


func _tell_all(text: String) -> void:
	notice.emit(text)
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			_take_notice.rpc_id(seat.peer_id, text)


func _on_peer_connected(id: int) -> void:
	if not _hosting:
		return
	var who: Dictionary = _challenges.get(-id, {})
	_challenges.erase(-id)
	if who.is_empty():
		_peer.disconnect_peer(id)
		return
	var seat := {}
	for candidate in _seats:
		if candidate.id == who.id:
			seat = candidate
	if not seat.is_empty():
		var old: int = seat.peer_id
		seat.peer_id = id  # first, so the old link's farewell isn't taken for this player leaving
		if seat.connected and old != id and old in multiplayer.get_peers():
			_peer.disconnect_peer(old, true)
		seat.connected = true
	else:
		if _seats.filter(func(s: Dictionary) -> bool: return s.connected).size() >= MAX_PEERS:
			_peer.disconnect_peer(id)
			return
		seat = {"peer_id": id, "id": who.id, "name": _unique_name(who.name), "connected": true, "pads": []}
		_seats.append(seat)
	seat.heard = Time.get_ticks_msec()
	seat.live = false
	_budget[id] = 80.0
	_set_patience(id)


func _on_peer_disconnected(id: int) -> void:
	if not _hosting:
		return
	_budget.erase(id)
	var seat := _seat_of(id)
	if seat.is_empty():
		return
	seat.connected = false
	seat.live = false
	_tell_all("%s has left." % seat.name)
	if _state == "fight":
		# Their fighters carry on as bots, and are given back if they return.
		_hand_over(seat, false)
	else:
		_seats.erase(seat)
		_fill_slots()
		_push_lobby()


## Swaps a friend's fighters between their own buttons and a bot.
func _hand_over(seat: Dictionary, back: bool) -> void:
	if not is_instance_valid(main.fight):
		return
	for i in main.fight.roster.size():
		var r: Dictionary = main.fight.roster[i]
		if r.get("seat", "") != seat.id:
			continue
		r.gone = not back
		if i < main.fight.players.size():
			main.fight.players[i].brain = brain_for(r) if back else AiBrain.new(0.6)


func brain_for(r: Dictionary) -> RefCounted:
	if r.get("gone", false):
		return AiBrain.new(0.6)
	var key := "%s/%d" % [r.seat, r.pad]
	if not _keys.has(key):
		_keys[key] = RemoteBrain.new()
	return _keys[key]


@rpc("any_peer", "call_remote", "reliable")
func _ask_pads(pads: Array) -> void:
	var seat := _sender()
	if seat.is_empty() or not _spend(seat):
		return
	var first: bool = not seat.live
	seat.live = true
	seat.pads = []
	for p: Variant in pads.slice(0, MAX_SLOTS):
		if p is int and p >= -2 and p < 16 and not p in seat.pads:
			seat.pads.append(p)
	_fill_slots()
	_push_lobby()
	if first:
		_tell_all("%s has joined." % seat.name)
		if _state == "fight":
			_hand_over(seat, true)
			_catch_up(seat.peer_id)


@rpc("authority", "call_remote", "reliable")
func _take_lobby(news: Dictionary) -> void:
	lobby = news
	if _state in ["joining", "reconnecting"]:
		introducer.close()
		_set_state("lobby")
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_remote", "reliable")
func _closing(reason: String) -> void:
	_fail(reason)


@rpc("authority", "call_remote", "unreliable")
func _take_pings(news: Dictionary) -> void:
	pings = news


func _measure_pings() -> void:
	var out := {}
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			var link := _peer.get_peer(seat.peer_id)
			if link != null:
				out[seat.peer_id] = int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	pings = out
	for seat in _seats:
		if seat.live and seat.connected and seat.peer_id != 1:
			_take_pings.rpc_id(seat.peer_id, out)


func _live_peers() -> Array[int]:
	var out: Array[int] = []
	for seat in _seats:
		if seat.live and seat.connected and seat.peer_id != 1:
			out.append(seat.peer_id)
	return out


func _set_state(state: String) -> void:
	if state == _state:
		return
	_state = state
	state_changed.emit(state)


func _reset_session() -> void:
	_seats.clear()
	lobby = {}
	_code = null
	_code_ready = false
	sharing = false
	pings = {}
	_punches.clear()
	_banned.clear()
	_challenges.clear()
	_budget.clear()
	_keys.clear()
	_presses.clear()
	_fx.clear()
	_setup = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _peer != null:
		if _hosting:
			_closing.rpc("%s has closed the game." % clean_name(player_name))
		_shut_peer(true)


func _free_port() -> int:
	for offset in 12:
		var probe := PacketPeerUDP.new()
		var ok := probe.bind(DEFAULT_PORT + offset) == OK
		probe.close()
		if ok:
			return DEFAULT_PORT + offset
	return 0


# ---- the fight, on the host ------------------------------------------------

## The roster for a fight, made from the lobby's slots.
func make_roster() -> Array:
	var out := []
	for s: Dictionary in lobby.slots:
		out.append({"device": s.pad, "pad": s.pad, "name": s.name, "peer": s.peer, "seat": s.seat, "skill": [0.2, 0.55, 0.9][lobby.skill]})
	return out


## Call before the fight enters the tree: from then on it is shown to everyone.
func begin_match(fight: Fight) -> void:
	_match = (_match + 1) % 250
	_replica = Replica.new()
	_keys.clear()
	_fx.clear()
	_hud_sent = PackedByteArray()
	_setup = {"match": _match, "mode": fight.mode, "coop": fight.coop, "wins": fight.target_wins}
	sharing = true
	_set_state("fight")
	for id in _live_peers():
		_take_start.rpc_id(id, _setup)


func tell_arena(epoch: int, id: String) -> void:
	for peer in _live_peers():
		_take_arena.rpc_id(peer, _match, epoch, id)


func tell_fighter(f: Fighter) -> void:
	for peer in _live_peers():
		_take_fighter.rpc_id(peer, _match, f.net_id, _replica.describe(f))


func tell_result(result: Dictionary) -> void:
	for peer in _live_peers():
		_take_result.rpc_id(peer, _match, result)


## Everyone back to the lobby.
func end_match() -> void:
	if not _hosting or _state != "fight":
		return
	sharing = false
	for i in range(_seats.size() - 1, -1, -1):
		if not _seats[i].connected:
			_seats.remove_at(i)
	_fill_slots()
	_set_state("lobby")
	for peer in _live_peers():
		_take_end.rpc_id(peer)
	_push_lobby()


func _catch_up(peer: int) -> void:
	var fight: Fight = main.fight
	_take_start.rpc_id(peer, _setup)
	_take_arena.rpc_id(peer, _match, fight.epoch, fight.arena.id)
	for f in fight.fighters:
		_take_fighter.rpc_id(peer, _match, f.net_id, _replica.describe(f))
	_hud_sent = PackedByteArray()


## Sounds and sparks. They ride along with the picture and may get lost.
func share(what: Array) -> void:
	if sharing and _fx_depth == 0 and _fx.size() < 60:
		_fx.append(what)


## Between these two, only the outer effect is sent and friends work out the rest.
func hold_fx() -> void:
	_fx_depth += 1


func free_fx() -> void:
	_fx_depth -= 1


func _physics_process(dt: float) -> void:
	if not sharing or not is_instance_valid(main.fight) or not main.fight.arena or get_tree().paused:
		return
	_snap_tick += 1
	_snap_clock += dt
	# Every second step, or every step when the game is set to run slowly.
	if _snap_tick % 2 and Engine.physics_ticks_per_second > 80:
		return
	var fight: Fight = main.fight
	var peers := _live_peers()
	var clock := _snap_clock
	if not peers.is_empty():
		var picture := _replica.pack(fight, _match, clock)
		var sparks := var_to_bytes(_fx) if not _fx.is_empty() else PackedByteArray()
		for peer in peers:
			_take_picture.rpc_id(peer, picture)
			if not sparks.is_empty():
				_take_fx.rpc_id(peer, _match, clock, sparks)
	_fx.clear()


func _tend_hud(dt: float) -> void:
	_hud_wait -= dt
	if _hud_wait > 0.0 or not is_instance_valid(main.fight):
		return
	_hud_wait = 0.1
	var hud := _replica.hud(main.fight)
	var packed := var_to_bytes(hud)
	if packed != _hud_sent:
		_hud_sent = packed
		for peer in _live_peers():
			_take_hud.rpc_id(peer, _match, hud)


@rpc("any_peer", "call_remote", "unreliable_ordered", CH_KEYS)
func _ask_keys(data: PackedByteArray) -> void:
	var seat := _sender()
	if seat.is_empty() or data.size() > 64 or data.size() % 8 != 0:
		return
	for i in data.size() / 8:
		var key := "%s/%d" % [seat.id, data.decode_s8(i * 8)]
		if _keys.has(key):
			_keys[key].read(data, i * 8 + 1)


# ---- the fight, on a friend's computer -------------------------------------

@rpc("authority", "call_remote", "reliable")
func _take_start(setup: Dictionary) -> void:
	_match = setup.match
	_setup = setup
	_set_state("fight")
	main.start_remote(setup)


@rpc("authority", "call_remote", "reliable")
func _take_arena(match_no: int, epoch: int, id: String) -> void:
	if match_no == _match and _watching():
		main.fight.replica.arenas[epoch] = id


@rpc("authority", "call_remote", "reliable")
func _take_fighter(match_no: int, id: int, about: Dictionary) -> void:
	if match_no == _match and _watching():
		main.fight.replica.people[id] = about


@rpc("authority", "call_remote", "reliable")
func _take_hud(match_no: int, hud: Dictionary) -> void:
	if match_no == _match and _watching():
		main.fight.replica.take_hud(main.fight, hud)


@rpc("authority", "call_remote", "reliable")
func _take_result(match_no: int, result: Dictionary) -> void:
	if match_no == _match and _watching():
		main.fight.finished.emit(result)


@rpc("authority", "call_remote", "reliable")
func _take_end() -> void:
	_set_state("lobby")


@rpc("authority", "call_remote", "unreliable", CH_SNAP)
func _take_picture(data: PackedByteArray) -> void:
	if _watching() and data.size() > 8 and data[0] == _match:
		main.fight.replica.receive(data)


@rpc("authority", "call_remote", "unreliable", CH_FX)
func _take_fx(match_no: int, clock: float, data: PackedByteArray) -> void:
	if match_no == _match and _watching():
		main.fight.replica.receive_fx(clock, bytes_to_var(data))


func _watching() -> bool:
	return _state == "fight" and not _hosting and is_instance_valid(main.fight) and main.fight.remote


## The fighter that one of this computer's pads is steering, if any.
func my_fighter(pad: int) -> Fighter:
	for f: Fighter in main.fight.players:
		var r: Dictionary = main.fight.roster[f.index] if f.index < main.fight.roster.size() else {}
		if r.get("peer", 0) == multiplayer.get_unique_id() and r.get("pad") == pad:
			return f
	return null


func _send_keys() -> void:
	var now := Time.get_ticks_msec()
	if now - _keys_at < 15:
		return
	_keys_at = now
	var out := PackedByteArray()
	for pad: int in _pads.slice(0, 4):
		if not _brains.has(pad):
			_brains[pad] = HumanBrain.new(pad)
		if not _presses.has(pad):
			_presses[pad] = {"jump": 0, "punch": 0, "kick": 0, "grab": 0}
		var c := Ctl.new()
		var f := my_fighter(pad)
		if f and f.limbs.size():
			_brains[pad].think(f, c, 0.0)
		RemoteBrain.write(out, pad, c, _presses[pad])
	_ask_keys.rpc_id(1, out)


# ---- every frame -----------------------------------------------------------

func _process(delta: float) -> void:
	# Slow motion must not slow the network down.
	delta /= maxf(0.05, Engine.time_scale)
	if _watching() and _connected:
		_send_keys()
	if not _hosting or _peer == null:
		return
	_tend_links(delta)
	for id: int in _budget:
		_budget[id] = minf(_budget[id] + delta * 40.0, 80.0)
	if sharing:
		_tend_hud(delta)


# ---- finding each other, as in Venturer ------------------------------------

func get_state() -> String:
	return _state


func get_join_code() -> String:
	return _code.display() if _code != null and _code_ready else ""


## How friends can reach this host. status is "checking", "open" (the router opened the port), "manual" (something may
## stand in the way, and text says what to do) or "offline" (no internet address found). long_code lets a friend join
## without the introduction service. It holds this computer's address, so it is for copying, not for showing.
func get_host_link() -> Dictionary:
	return _host_link.duplicate()


func is_host() -> bool:
	return _hosting


## Accepts a room code, an address on the home network, or CODE@address:port for a port opened by hand.
static func parse_target(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var code: RoomCode = null
	var address := ""
	var at := text.find("@")
	if at >= 0:
		code = RoomCode.from_text(text.substr(0, at))
		if code == null:
			return {}
		address = text.substr(at + 1)
	else:
		code = RoomCode.from_text(text)
		if code == null:
			address = text
	var port := DEFAULT_PORT
	if not address.is_empty():
		if address.begins_with("["):
			var end := address.find("]")
			if address.substr(end + 1).begins_with(":"):
				port = int(address.substr(end + 2))
			address = address.substr(1, end - 1)
		elif address.count(":") == 1:
			port = int(address.get_slice(":", 1))
			address = address.get_slice(":", 0)
		var named := address.contains(".") and not address.contains(" ") and not address.begins_with(".")
		if port < 1 or port > 65535 or not (address.is_valid_ip_address() or named or address == "localhost"):
			return {}
	return {"code": code, "address": address, "port": port} if code != null or not address.is_empty() else {}


func _open_session(epoch: int) -> void:
	_code = RoomCode.generate()
	await get_tree().process_frame
	_port = _free_port()
	_way = {"outside": {}, "router": {"state": ""}, "firewall": "", "introduced": true}
	_way_age = 0.0
	_silence = 0.0
	_finding_way = false
	_set_host_link("checking", "Asking your router to open port %d." % _port)
	var outside := await finder.look_up_public(_port)
	if epoch != _epoch:
		return
	var peer := ENetMultiplayerPeer.new()
	if _port == 0 or peer.create_server(_port, MAX_PEERS + 2) != OK:
		_fail("The game could not open a network port. Another copy may be running.")
		return
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_way.outside = outside
	_code_ready = true
	_set_state("lobby")
	_push_lobby()
	introducer.open(_code)
	_make_offer()
	introducer.send(_offer)
	_watch_firewall(epoch)
	await _ask_router(epoch)


func _ask_router(epoch: int) -> void:
	_finding_way = true
	_way_age = 0.0
	var answer := await finder.open_router_port(_port)
	if epoch != _epoch:
		finder.close_router_port()
		return
	_finding_way = false
	if answer.state != "":
		_way.router = answer
	_make_offer()
	_describe_way()
	_introduce(epoch)


## Host: after a sleep, a restarted router or a long evening the address may be another one.
func _find_way_again() -> void:
	if _finding_way or _way_age < 60.0:
		return
	var epoch := _epoch
	_finding_way = true
	var outside := await finder.look_up_public(0)
	if epoch != _epoch:
		return
	if not outside.is_empty():
		var before: Dictionary = _way.outside
		_way.outside = {"address": outside.address, "port": before.get("port", _port)}
	await _ask_router(epoch)


func _introduce(epoch: int) -> void:
	var sent := await introducer.send(_offer)
	if epoch != _epoch:
		return
	if sent != _way.introduced:
		_way.introduced = sent
		_describe_way()


func _on_introducer_reachable(yes: bool) -> void:
	if _hosting and yes and _state != "offline" and not _way.is_empty():
		_silence = 0.0
		if not _way.introduced:
			_introduce(_epoch)
		_find_way_again()


## Windows asks its question when the game first hosts, perhaps behind a full screen, so look again for the answer.
func _watch_firewall(epoch: int) -> void:
	for pause: float in [0.0, 5.0, 10.0, 20.0, 40.0, 80.0]:
		await get_tree().create_timer(pause + 0.1).timeout
		if epoch != _epoch:
			return
		var thread := Thread.new()
		thread.start(WindowsFirewall.look)
		while thread.is_alive():
			await get_tree().process_frame
		var found: String = thread.wait_to_finish()
		if epoch != _epoch:
			return
		if found != _way.firewall:
			_way.firewall = found
			_make_offer()
			_describe_way()
			introducer.send(_offer)
		if found not in ["unasked", "blocked"]:
			return


## Where friends can try to reach this host, the surest first.
func _candidates() -> Array:
	var out := []
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	if router.state == "open":
		var address: String = router.address if not router.address.is_empty() else outside.get("address", "")
		if not address.is_empty():
			out.append({"k": "map", "a": address, "p": router.port})
	if not outside.is_empty():
		if outside.port != _port:
			out.append({"k": "map", "a": outside.address, "p": _port})  # a rule the player made by hand
		out.append({"k": "wan", "a": outside.address, "p": outside.port})
	return out + AddressFinder.local_candidates(_port)


## Tells the host in plain words how friends can get in, and what to do if they can't.
func _describe_way() -> void:
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	var ways := _candidates()
	var long_code := ""
	if not ways.is_empty() and ways[0].k != "v6":
		long_code = "%s@%s:%d" % [_code.display(), ways[0].a, ways[0].p]
	var status := "manual"
	var text := ""
	if outside.is_empty() and router.get("address", "").is_empty() and not _way.introduced:
		status = "offline"
		text = "No internet connection was found. Friends on your home network can still join: send them the long code."
	elif _way.firewall == "blocked":
		text = "Windows Firewall is set to keep friends out of MegaStickMan. " + WindowsFirewall.FIX
	elif router.state == "open":
		status = "open"
		text = "Your router has opened port %d. Friends can join with the code." % _port
		if not outside.is_empty() and not router.address.is_empty() and router.address != outside.address:
			status = "manual"
			text = "Your router has opened port %d, but this computer reaches the internet by another way, as it does with a VPN. If friends can't join, turn the VPN off and host again." % _port
	elif router.state == "behind":
		text = ("Your router has no address of its own on the internet: there is a second router in front of it, or your provider shares one address between homes. "
			+ "Friends may still get through. If they can't, let someone else host. With a second router of your own, opening UDP port %d on both also works.") % _port
	elif router.state == "refused":
		text = ("Your router answered but would not open the port. Friends may still get through. If they can't, open UDP port %d to this "
			+ "computer in your router's settings, often called port forwarding, or let someone else host.") % _port
	else:
		text = ("Your router did not open the port by itself. Friends may still get through. If they can't, turn on UPnP in your router's settings and host again, "
			+ "or open UDP port %d to this computer there, often called port forwarding.") % _port
	if status != "offline" and not _way.introduced:
		status = "manual"
		var quiet := "The service that introduces friends isn't answering, so the short code won't work for now. " \
			+ ("Send friends the long code instead. " if not long_code.is_empty() else "") + "The game keeps trying."
		text = quiet if router.state == "open" and text.begins_with("Your router has opened port %d. " % _port) else quiet + "\n" + text
	if _way.firewall == "unasked":
		text += " If Windows asks whether MegaStickMan may use the network, choose Allow."
	_host_link["long_code"] = long_code
	_set_host_link(status, text)


func _name_of_host() -> String:
	for slot: Dictionary in lobby.get("slots", []):
		if slot.peer == 1:
			return slot.host_name
	return "The host"


func _set_host_link(status: String, text: String) -> void:
	_host_link = {"status": status, "text": text, "port": _port, "long_code": _host_link.get("long_code", "") if status != "checking" else ""}
	host_link_changed.emit(status, text)


func _make_offer() -> void:
	_offer = {"type": "offer", "v": PROTOCOL, "ver": _version(), "t": Time.get_unix_time_from_system(), "c": _candidates(),
		"way": "firewall" if _way.firewall == "blocked" else _way.router.state, "port": _port}
	_offer_age = 0.0


func _on_introduction(message: Dictionary) -> void:
	if not _hosting or message.get("type") != "knock" or not message.get("c") is Array:
		return
	var theirs := str(message.get("ver", "")).left(12)
	if not theirs.is_empty() and theirs != _version():
		notice.emit("A friend tried to join with version %s of the game. Yours is %s. Everyone needs the same one." % [clean_name(theirs), _version()])
		return
	var knocks := (message.c as Array).slice(0, 10)
	var home: String = _way.outside.get("address", "")
	var same_home := not home.is_empty() and knocks.any(func(c: Variant) -> bool: return c is Dictionary and c.get("a") == home)
	for candidate: Variant in knocks:
		if not candidate is Dictionary or not str(candidate.get("a", "")).is_valid_ip_address():
			continue
		var kind: String = str(candidate.get("k", ""))
		# Home addresses only mean something to a friend behind the same router.
		if kind in ["wan", "v6"] or kind == "lan" and same_home and AddressFinder.is_private(str(candidate.a)):
			_punches.append({"a": str(candidate.a), "p": clampi(int(candidate.get("p", 0)), 1, 65535), "left": 30.0})
	while _punches.size() > 16:
		_punches.pop_front()


func _unique_name(wanted: String) -> String:
	var taken := []
	for seat in _seats:
		taken.append(seat.name)
	var out := wanted
	var n := 2
	while out in taken:
		out = "%s %d" % [wanted, n]
		n += 1
	return out


func _seat_of(peer_id: int) -> Dictionary:
	for seat in _seats:
		if seat.peer_id == peer_id:
			return seat
	return {}


func _tend_links(delta: float) -> void:
	_punch_timer -= delta
	if _punch_timer <= 0.0 and not _punches.is_empty():
		_punch_timer = 0.3
		for i in range(_punches.size() - 1, -1, -1):
			var punch := _punches[i]
			punch.left -= 0.3
			_peer.host.socket_send(punch.a, punch.p, PackedByteArray([0]))
			if punch.left <= 0.0:
				_punches.remove_at(i)
	_keepalive -= delta
	if _keepalive <= 0.0:
		_keepalive = 15.0
		for target: Array in finder.stun_targets:  # keeps the router's path open while waiting for friends
			_peer.host.socket_send(target[0], target[1], AddressFinder.stun_request())
	_offer_age += delta
	if _offer_age > 10000.0 and not _offer.is_empty():  # the service forgets after twelve hours
		_make_offer()
		_introduce(_epoch)
	_way_age += delta
	if _way_age > RENEW_WAY_S:
		_find_way_again()
	_silence = 0.0 if introducer.is_reachable() else _silence + delta
	if _silence > SILENCE_S and _way.introduced:
		_way.introduced = false
		_describe_way()
	elif _way.introduced == false and _silence == 0.0 and _offer_age > 60.0:  # it listens but would not take the message
		_offer_age = 0.0
		_introduce(_epoch)
	_ping_timer -= delta
	if _ping_timer <= 0.0:
		_ping_timer = 1.0
		_measure_pings()


## Loading can freeze a computer for a while, so links are given more patience then.
func _set_patience(peer_id: int) -> void:
	if _peer == null:
		return
	var link := _peer.get_peer(peer_id)
	if link != null:
		link.set_timeout(32, 4000, 8000)


func _join(epoch: int, target: Dictionary) -> void:
	await get_tree().process_frame
	var result := ""
	if not target.address.is_empty():
		_progress("Calling the host")
		result = await _try_route(epoch, target.address, target.port, 0, 8.0)
	else:
		result = await _find_and_connect(epoch)
	if epoch != _epoch or result == "ok":
		return
	_fail(result if not result.is_empty() else "Nobody answered at that address. Check that the host has the game open. If they have, "
		+ "their router or Windows Firewall may be in the way: their lobby says what to do.")


## Returns "ok", or a sentence saying why it failed.
func _find_and_connect(epoch: int) -> String:
	_progress("Looking for the game")
	var inbox := {"offer": {}}
	var on_message := func(message: Dictionary) -> void:
		if message.get("type") in ["offer", "closed"] and message.get("t", 0.0) >= inbox.offer.get("t", 0.0):
			inbox.offer = message
	introducer.message_received.connect(on_message)
	introducer.open(_code, "12h")
	var waited := 0.0
	var heard := false
	while waited < 15.0 and inbox.offer.is_empty() and epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		heard = heard or introducer.is_reachable()
		if waited > 5.0 and not heard:
			_progress("The introduction service is slow to answer. Still trying")
	await get_tree().create_timer(0.5).timeout  # newer offers follow older ones
	var result := "Nobody is using that code. Check it with the host, and that their lobby is open."
	if not heard and inbox.offer.is_empty():
		result = "The service that introduces friends didn't answer. Check that this computer is online. If it is, ask the host to press " \
			+ "COPY LONG CODE in their lobby and send it to you. It works without the service."
	var probe := PacketPeerUDP.new()
	probe.bind(0)
	var port := probe.get_local_port()
	probe.close()
	for attempt in 3:
		if epoch != _epoch:
			break
		if inbox.offer.get("type", "") == "closed":
			result = "That game has ended. Ask the host for the new code."
			break
		if inbox.offer.is_empty():
			break
		if int(inbox.offer.get("v", 0)) != PROTOCOL or str(inbox.offer.get("ver", "")) != _version():
			result = _version_words(str(inbox.offer.get("ver", "")), _version())
			await introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": []})
			break
		_progress("Finding a way through" if attempt == 0 else "Trying again to find a way through, %d of 3" % (attempt + 1))
		var outside := await finder.look_up_public(port)
		if epoch != _epoch:
			break
		var mine := []
		if not outside.is_empty():
			mine.append({"k": "wan", "a": outside.address, "p": outside.port})
		for candidate: Dictionary in AddressFinder.local_candidates(port):
			mine.append(candidate)
		# The service takes a limited number of messages a day from each home, so a long wait for the host knocks sparingly.
		# Nobody waits for the knock to be taken: with an open port the host can be reached without it.
		var news: float = inbox.offer.get("t", 0.0)
		if _state != "reconnecting" or news != _knocked_for or Time.get_ticks_msec() - _knocked_at > KNOCK_AGAIN_MS:
			_knocked_at = Time.get_ticks_msec()
			_knocked_for = news
			introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": mine})
		_progress("Calling the host")
		for route: Dictionary in _order_routes(inbox.offer.get("c", []), outside):
			if epoch != _epoch:
				break
			var answer := await _try_route(epoch, route.a, int(route.p), port, 2.5 if route.k == "lan" else 6.0)
			if answer == "ok" or not answer.is_empty():
				result = answer
				break
		if result == "ok" or _auth_reply.has("no"):
			break
		result = _blocked_words(str(inbox.offer.get("way", "")), int(inbox.offer.get("port", DEFAULT_PORT)), not outside.is_empty())
	introducer.message_received.disconnect(on_message)
	if epoch == _epoch:
		introducer.close()
	return result


## Why a friend who found the game could not reach it, judged by what both ends know.
static func _blocked_words(way: String, port: int, i_can_send: bool) -> String:
	var start := "The game was found, but the connection was blocked. "
	if not i_can_send:
		return start + "This computer's own network seems to stop game traffic, as those at work, in schools and in hotels often do. " \
			+ "If you use a VPN, turn it off. Or try another network, such as your phone's hotspot."
	match way:
		"firewall":
			return start + "Windows Firewall on the host's computer is keeping friends out. The host's lobby says how to let you in."
		"open":
			return start + "The host's router is open, so the likely cause is Windows Firewall or another security program on the host's computer. " \
				+ WindowsFirewall.FIX + " If that is right already, try another network at your end, such as your phone's hotspot."
		"behind":
			return start + "The host's router has no address of its own on the internet. Press JOIN once more, and if that fails let someone else host."
	return start + "Press JOIN once more. If that fails, the host can turn on UPnP in their router's settings or open UDP port %d there, or someone else can host." % port


static func _version_words(host: String, friend: String) -> String:
	if host.is_empty():
		return "The host has an older version of the game than yours, %s. Everyone needs the same one, so the host should get the newer one." % friend
	if host == friend:
		return "You and the host have different versions of the game. Use the same zip."
	var newer := host if host.naturalnocasecmp_to(friend) > 0 else friend
	return "The host has version %s of the game and you have %s. Everyone needs the same one, so %s should get %s." \
		% [host, friend, "you" if newer == host else "the host", newer]


func _version() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pretend-version="):  # for tests
			return arg.get_slice("=", 1)
	return str(ProjectSettings.get_setting("application/config/version", ""))


static func _order_routes(candidates: Variant, outside: Dictionary) -> Array:
	var out := []
	if not candidates is Array:
		return out
	var same_home := false
	for c: Variant in candidates:
		if c is Dictionary and c.get("k") in ["wan", "map"] and c.get("a") == outside.get("address", "-"):
			same_home = true
	var order := ["lan", "wan", "map", "v6"] if same_home or outside.is_empty() else ["map", "wan", "v6", "lan"]
	for kind: String in order:
		for c: Variant in candidates:
			if c is Dictionary and c.get("k") == kind and str(c.get("a", "")).is_valid_ip_address() \
					and int(c.get("p", 0)) in range(1, 65536) and out.size() < 10:
				var twin := false
				for other: Dictionary in out:
					twin = twin or (other.a == c.a and int(other.p) == int(c.p))
				if not twin:
					out.append(c)
	return out


## Returns "ok", "" when nothing answered, or a sentence when the host refused.
func _try_route(epoch: int, address: String, port: int, local_port: int, wait_s: float) -> String:
	_shut_peer(false)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port, 0, 0, 0, local_port) != OK:
		return ""
	_peer = peer
	_connected = false
	_auth_reply = {}
	multiplayer.multiplayer_peer = peer
	var waited := 0.0
	while epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if epoch != _epoch:
			return ""
		if _connected:
			_last_route = {"address": address, "port": port}
			_set_patience(1)
			_ask_pads.rpc_id(1, _pads)
			return "ok"
		if _auth_reply.has("no"):
			var reason: String = _auth_reply.no
			_shut_peer(false)
			# A wrong key can mean a stranger's computer at the same home address, so keep looking.
			if reason == "key":
				_auth_reply = {}
				return ""
			return reason
		var status := peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			break
		if waited > (wait_s if status == MultiplayerPeer.CONNECTION_CONNECTING else wait_s + 10.0):
			break
	if epoch == _epoch:
		_shut_peer(false)
	return ""


func _on_server_lost() -> void:
	if _hosting or _state in ["offline", "joining", "reconnecting"]:
		return
	_epoch += 1
	_shut_peer(false)
	_progress_quiet = false
	_set_state("reconnecting")
	_reconnect(_epoch)


func _reconnect(epoch: int) -> void:
	var started := Time.get_ticks_msec()
	var host := _name_of_host()
	var pause := 0.5
	while epoch == _epoch and Time.get_ticks_msec() - started < REJOIN_LIMIT_S * 1000.0:
		var gone := Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		_progress("%s stopped answering. Still trying" % host if gone else "Connection lost. Calling the host again")
		var result := ""
		if not _last_route.is_empty():
			result = await _try_route(epoch, _last_route.address, _last_route.port, 0, 5.0)
		if epoch != _epoch or result == "ok":
			return
		if result.is_empty() and _code != null:
			result = await _find_and_connect(epoch)
			if epoch != _epoch or result == "ok":
				return
			if _auth_reply.has("no") or result.begins_with("That game has ended"):
				_fail(result)
				return
			_progress_quiet = Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		await get_tree().create_timer(pause).timeout
		pause = minf(pause * 1.6, 12.0)
	if epoch == _epoch:
		_fail("Lost the connection to %s and could not get it back." % host)



func _progress(text: String) -> void:
	if not _progress_quiet or _state != "reconnecting" or text.contains("stopped answering"):
		connection_progress.emit(text)


func _fail(reason: String) -> void:
	_epoch += 1
	_shut_peer(false)
	introducer.close()
	finder.close_router_port()
	_hosting = false
	_offer = {}
	_reset_session()
	_set_state("offline")
	join_failed.emit(reason)


func _on_peer_authenticating(id: int) -> void:
	if _hosting:
		_challenges[id] = Crypto.new().generate_random_bytes(16)
		(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"s": _challenges[id]}))


func _on_auth(id: int, data: PackedByteArray) -> void:
	if data.size() > 1024:
		return
	var message: Variant = bytes_to_var(data)
	if not message is Dictionary:
		return
	if _hosting:
		_judge(id, message)
	elif message.has("s") and message.s is PackedByteArray and _client_nonce.is_empty():
		_client_nonce = Crypto.new().generate_random_bytes(16)
		var who := {"v": PROTOCOL, "ver": _version(), "id": player_id, "name": clean_name(player_name), "c": _client_nonce, "open": _code == null}
		who["proof"] = RoomCode.hmac(_key(), "join".to_utf8_buffer() + message.s + _client_nonce + player_id.to_utf8_buffer())
		_auth_reply["s"] = message.s
		(multiplayer as SceneMultiplayer).send_auth(1, var_to_bytes(who))
	elif message.has("no"):
		_auth_reply["no"] = str(message.no).left(200)
	elif message.get("proof") is PackedByteArray and _auth_reply.has("s"):
		if RoomCode.same(message.proof, RoomCode.hmac(_key(), "host".to_utf8_buffer() + _client_nonce + _auth_reply.s)):
			(multiplayer as SceneMultiplayer).complete_auth(1)
		else:
			_auth_reply["no"] = "key"


func _key() -> PackedByteArray:
	return _code.auth_key if _code != null else "megastickman-home-network".to_utf8_buffer()


func _judge(id: int, who: Dictionary) -> void:
	if not _challenges.has(id):
		return
	var challenge: PackedByteArray = _challenges[id]
	_challenges.erase(id)
	var well_formed: bool = who.get("v") is int and who.get("id") is String and who.get("name") is String \
		and who.get("c") is PackedByteArray and who.get("proof") is PackedByteArray and who.id.length() == 64
	if not well_formed:
		_refuse(id, "key")
		return
	var theirs := clean_name(str(who.get("ver", "")).left(12)) if who.has("ver") else ""
	if who.v != PROTOCOL or theirs != _version():
		_refuse(id, _version_words(_version(), theirs) if not theirs.is_empty() else
			"The host has version %s of the game and yours is older. Everyone needs the same one, so you should get %s." % [_version(), _version()])
		return
	var key := _code.auth_key
	if who.get("open", false) == true:
		# Joining by bare address is only for the host's own home network.
		var link := _peer.get_peer(id)
		if link == null or not AddressFinder.is_private(link.get_remote_address()):
			_refuse(id, "Joining by address from outside the host's home needs the room code too, as CODE@address.")
			return
		key = "megastickman-home-network".to_utf8_buffer()
	if not RoomCode.same(who.proof, RoomCode.hmac(key, "join".to_utf8_buffer() + challenge + who.c + who.id.to_utf8_buffer())):
		_refuse(id, "key")
		return
	if _banned.has(who.id):
		_refuse(id, "The host removed you from this game.")
		return
	var seat := {}
	for candidate in _seats:
		if candidate.id == who.id:
			seat = candidate
	var now := Time.get_ticks_msec()
	if not seat.is_empty() and (seat.peer_id == 1 or (seat.connected and now - int(seat.heard) < 2500)):
		seat = {}  # a second copy of the game on the same computer, not someone returning
		who.id = (who.id + str(id)).sha256_text()
	if seat.is_empty():
		var aboard := 0
		for candidate in _seats:
			aboard += int(candidate.connected)
		if aboard >= MAX_PEERS:
			_refuse(id, "That game is already full.")
			return
	_let_in(id, who, key, challenge)


func _let_in(id: int, who: Dictionary, key: PackedByteArray, challenge: PackedByteArray) -> void:
	_challenges[-id] = {"id": who.id, "name": clean_name(who.name)}
	var api := multiplayer as SceneMultiplayer
	api.send_auth(id, var_to_bytes({"proof": RoomCode.hmac(key, "host".to_utf8_buffer() + who.c + challenge)}))
	api.complete_auth(id)


func _refuse(id: int, reason: String) -> void:
	(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"no": reason}))
	_disconnect_soon(id)


func _disconnect_soon(id: int) -> void:
	var peer := _peer
	await get_tree().create_timer(0.7).timeout
	if peer != null and peer == _peer:
		var link := peer.get_peer(id) if id in multiplayer.get_peers() \
			or id in (multiplayer as SceneMultiplayer).get_authenticating_peers() else null
		if link != null:
			link.peer_disconnect_later()


## The seat of whoever sent the current message, or empty if it should be ignored.
func _sender() -> Dictionary:
	if not _hosting:
		return {}
	var id := multiplayer.get_remote_sender_id()
	var seat := _seat_of(1 if id == 0 else id)
	if not seat.is_empty():
		seat.heard = Time.get_ticks_msec()
	return seat


## Chatter leaves some of the allowance for messages the game waits for.
func _spend(seat: Dictionary, chatter := false) -> bool:
	if seat.peer_id == 1:
		return true
	if _budget.get(seat.peer_id, 0.0) < (30.0 if chatter else 1.0):
		return false
	_budget[seat.peer_id] -= 1.0
	return true


func _shut_peer(gently: bool) -> void:
	_client_nonce = PackedByteArray()
	_connected = false
	var peer := _peer
	_peer = null
	if peer == null:
		return
	if gently and peer.host != null:
		multiplayer.poll()
		for link in peer.host.get_peers():
			link.peer_disconnect_later()
		# Give the last words a moment to leave, without holding up the game.
		for i in 3:
			peer.host.service()
			OS.delay_msec(15)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()


static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().left(14):
		if c.unicode_at(0) >= 32 and c not in "[]<>":
			out += c
	return out if not out.is_empty() else "Player"


## A random number kept on this computer, so the host can give a returning player their place back.
func _load_player_id() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-id="):
			return arg.get_slice("=", 1).sha256_text()
	var path := "user://player_id"
	var id := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if id.length() != 64 or not id.is_valid_hex_number():
		id = Crypto.new().generate_random_bytes(32).hex_encode()
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(id)
	return id
