class_name Replica
extends RefCounted
## Turns a fight into small pictures of itself, and pictures back into a fight.
##
## The host packs one about sixty times a second. A picture stands on its own,
## so a lost one does not matter. A friend's computer keeps the last few and
## shows the moment a little before the newest, sliding from one to the next.

const KINDS := ["heal", "mega", "pistol", "uzi", "shotgun", "minigun", "rocket", "rail", "glove", "chicken", "banana",
	"blackhole", "saw", "bat", "pan", "fish", "loot", "revolver", "rifle", "sniper"]
const SHOTS := ["bullet", "rocket", "glove", "chicken", "banana", "blackhole", "saw"]
const SHOT_0 := 40
const PEEL := 60
const HOLE := 61
const LIMB_SCALE := 1.6 / 127.0
const TURN := TAU / 256.0

# Host
var _next_thing := 0

# Friend
var arenas := {}   # epoch -> arena id
var people := {}   # fighter id -> what describe() says
var _pictures: Array[Dictionary] = []
var _fx: Array = []
var _things := {}  # id -> node
var _bodies := {}  # fighter id -> Fighter
var _clock := -1.0
var _pace := 1.0
var _cushion := 0.03
var _jitter := 0.004
var _heard := 0
var _newest := -1.0
var _roster_dirty := false


# ---- packing, on the host --------------------------------------------------

func describe(f: Fighter) -> Dictionary:
	var fight: Fight = f.match_node
	return {"title": f.title, "color": f.color, "team": f.team, "index": f.index, "size": f.size, "max_hp": f.max_hp,
		"accessory": f.accessory, "player": fight.players.has(f) or f.has_meta("player")}


func hud(fight: Fight) -> Dictionary:
	var roster := []
	for r: Dictionary in fight.roster:
		roster.append({"device": r.device, "name": r.name, "peer": r.get("peer", 1), "pad": r.get("pad")})
	return {"roster": roster, "wins": fight.wins, "wave": fight.wave, "score": fight.score, "left": fight.hud_left, "tip": fight.hud_tip,
		"bosses": fight.bosses.map(func(b: Fighter) -> int: return b.net_id), "guest": fight.guest.net_id if fight.guest else 0,
		"roped": fight.roped, "live": fight.live, "count": fight.count, "banner": [fight.banner, fight.banner_color, fight.banner_no], "track": Sound.track}


static func _xy(b: StreamPeerBuffer, at: Vector3) -> void:
	b.put_16(clampi(roundi(at.x * 256.0), -32767, 32767))
	b.put_16(clampi(roundi(at.y * 256.0), -32767, 32767))


static func _turn(a: float) -> int:
	return roundi(fposmod(a, TAU) / TURN) & 255


func pack(fight: Fight, match_no: int, clock: float) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(match_no)
	b.put_u8(clampi(roundi(Engine.time_scale * 100.0), 1, 255))
	b.put_u16(fight.epoch & 0xffff)
	b.put_float(clock)
	b.put_float(fight.arena.time)
	b.put_float(maxf(fight.arena.lava_y, -1000.0))
	var parts := fight.arena.pack_parts()
	b.put_u8(parts.size())
	b.put_data(parts)
	b.put_u8(fight.fighters.size())
	for f in fight.fighters:
		b.put_u16(f.net_id)
		b.put_u8(f.state)
		b.put_u8(int(f.face > 0.0) | int(f.blocking) << 1 | int(f.blinking) << 2 | int(f.on_floor) << 3)
		b.put_u8(ceili(clampf(f.hp / f.max_hp, 0, 1) * 255.0))
		b.put_u8(clampi(roundi(f.size * 50.0), 1, 255))
		b.put_u8(KINDS.find(f.weapon) + 1)
		b.put_u8(mini(f.ammo, 255))
		b.put_u8(_turn(f._aim.angle()))
		b.put_u8(roundi(fight.revive_progress(f) * 255.0))
		var root := f.limbs[0].global_position
		_xy(b, root)
		b.put_u8(_turn(f.limbs[0].global_rotation.z))
		var unit := LIMB_SCALE * f.size
		for i in range(1, 10):
			var d := (f.limbs[i].global_position - root) / unit
			b.put_8(clampi(roundi(d.x), -127, 127))
			b.put_8(clampi(roundi(d.y), -127, 127))
			b.put_u8(_turn(f.limbs[i].global_rotation.z))
	var loose := fight.arena.loose
	b.put_u8(loose.size())
	for body in loose:
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			_xy(b, body.global_position)
			b.put_u8(_turn(body.global_rotation.z))
		else:
			_xy(b, Vector3(0, -100, 0))
			b.put_u8(0)
	var things := _loose_things(fight)
	b.put_u8(things.size())
	for t: Array in things:
		var n: Node3D = t[0]
		if not n.has_meta("net_id"):
			_next_thing = (_next_thing + 1) & 0xffff
			n.set_meta("net_id", _next_thing)
		b.put_u16(n.get_meta("net_id"))
		b.put_u8(t[1])
		_xy(b, n.global_position)
		b.put_u8(_turn(t[2]))
		b.put_u8(t[3])
	return b.data_array


func _loose_things(fight: Fight) -> Array:
	var out := []
	for n in fight.get_children():
		if n.is_queued_for_deletion() or out.size() >= 110:
			continue
		if n is Pickup:
			out.append([n, KINDS.find(n.item), n.global_rotation.z, int(n.falling())])
		elif n is Shot:
			out.append([n, SHOT_0 + SHOTS.find(n.kind), n._model.rotation.z, int(n.vel.x < 0.0)])
		elif n is Peel:
			out.append([n, PEEL, 0.0, 0])
		elif n is BlackHole:
			out.append([n, HOLE, 0.0, clampi(int(n.scale.x * 100.0), 1, 200)])
	return out


# ---- unpacking, on a friend's computer -------------------------------------

func receive(data: PackedByteArray) -> void:
	var p := _read(data)
	if p.is_empty() or p.clock <= _newest - 0.5:
		return
	var now := Time.get_ticks_msec()
	if p.clock > _newest and _newest >= 0.0:
		var late := absf((now - _heard) / 1000.0 - (p.clock - _newest) / maxf(0.05, p.pace))
		_jitter = lerpf(_jitter, minf(late, 0.2), 0.05)
	_heard = now
	_newest = maxf(_newest, p.clock)
	_pace = p.pace
	var i := _pictures.size()
	while i > 0 and _pictures[i - 1].clock > p.clock:
		i -= 1
	_pictures.insert(i, p)
	if _pictures.size() > 60:
		_pictures.pop_front()


func receive_fx(clock: float, list: Variant) -> void:
	if list is Array and _fx.size() < 400:
		for e: Variant in list:
			if e is Array and not e.is_empty():
				_fx.append([clock, e])


func _read(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.get_u8()
	var p := {"pace": b.get_u8() / 100.0, "epoch": b.get_u16(), "clock": b.get_float(), "time": b.get_float(), "lava": b.get_float()}
	p.parts = b.get_data(b.get_u8())[1]
	var fighters := {}
	for n in b.get_u8():
		if b.get_available_bytes() < 42:
			return {}
		var id := b.get_u16()
		var f := {"state": b.get_u8(), "bits": b.get_u8(), "hp": b.get_u8() / 255.0, "size": b.get_u8() / 50.0, "weapon": b.get_u8(), "ammo": b.get_u8(),
			"aim": b.get_u8() * TURN, "revive": b.get_u8() / 255.0}
		var pos := PackedVector2Array()
		var rot := PackedFloat32Array()
		pos.append(Vector2(b.get_16(), b.get_16()) / 256.0)
		rot.append(b.get_u8() * TURN)
		var unit: float = LIMB_SCALE * f.size
		for i in 9:
			pos.append(pos[0] + Vector2(b.get_8(), b.get_8()) * unit)
			rot.append(b.get_u8() * TURN)
		f.pos = pos
		f.rot = rot
		fighters[id] = f
	p.fighters = fighters
	var loose := PackedVector3Array()
	for n in b.get_u8():
		loose.append(Vector3(b.get_16() / 256.0, b.get_16() / 256.0, b.get_u8() * TURN))
	p.loose = loose
	var things := {}
	for n in b.get_u8():
		var id := b.get_u16()
		things[id] = [b.get_u8(), Vector2(b.get_16(), b.get_16()) / 256.0, b.get_u8() * TURN, b.get_u8()]
	p.things = things
	return p


func take_hud(fight: Fight, h: Dictionary) -> void:
	fight.roster = h.roster
	fight.wins.assign(h.wins)
	fight.wave = h.wave
	fight.score = h.score
	fight.hud_left = h.left
	fight.hud_tip = h.tip
	fight.roped = h.roped
	fight.live = h.live
	fight.count = h.count
	if h.banner[2] != fight.banner_no:
		fight.say(h.banner[0], h.banner[1])
		fight.banner_no = h.banner[2]
	if h.track != "":
		Sound.music(h.track)
	fight.set_meta("boss_ids", h.bosses)
	fight.set_meta("guest_id", h.guest)
	_roster_dirty = true


## How long ago the host was last heard, in seconds.
func silence() -> float:
	return (Time.get_ticks_msec() - _heard) / 1000.0


## Moves the shown moment on by "dt" real seconds.
func show(fight: Fight, dt: float) -> void:
	if _pictures.is_empty():
		return
	_cushion = lerpf(_cushion, clampf(0.02 + _jitter * 2.5, 0.025, 0.14), 0.02)
	var want := _newest - _cushion
	if _clock < 0.0 or absf(want - _clock) > 0.4:
		_clock = want
	_clock += dt * clampf(_pace + (want - _clock) * 7.0, 0.0, 2.0)
	_clock = minf(_clock, _newest)
	while _pictures.size() > 2 and _pictures[1].clock <= _clock:
		_pictures.pop_front()
	var a := _pictures[0]
	var b: Dictionary = _pictures[1] if _pictures.size() > 1 else a
	var k := clampf((_clock - a.clock) / maxf(0.001, b.clock - a.clock), 0.0, 1.0)
	if a.epoch != b.epoch:
		b = a
	if fight.epoch != a.epoch or not fight.arena:
		if not arenas.has(a.epoch):
			return
		_clear(fight)
		fight.build_arena(arenas[a.epoch])
		fight.epoch = a.epoch
	fight.arena.show_parts(a.parts, b.parts, k)
	fight.arena.show_moment(lerpf(a.time, b.time, k), lerpf(a.lava, b.lava, k))
	fight.arena.move_loose(a.loose, b.loose, k)
	_show_fighters(fight, a, b, k)
	_show_things(fight, a, b, k)
	while not _fx.is_empty() and _fx[0][0] <= _clock + 0.004:
		_play(_fx.pop_front()[1])


func _clear(fight: Fight) -> void:
	for id: int in _bodies:
		fight.drop_out(_bodies[id])
	_bodies.clear()
	fight.players.clear()
	fight.guest = null
	for id: int in _things:
		_things[id].queue_free()
	_things.clear()


func _show_fighters(fight: Fight, a: Dictionary, b: Dictionary, k: float) -> void:
	for id: int in _bodies.keys():
		if not a.fighters.has(id):
			var gone: Fighter = _bodies[id]
			_bodies.erase(id)
			fight.players.erase(gone)
			if fight.guest == gone:
				fight.guest = null
			fight.drop_out(gone)
	for id: int in a.fighters:
		if not _bodies.has(id):
			if not people.has(id):
				continue
			_bodies[id] = _make_fighter(fight, id, a.fighters[id])
			_roster_dirty = true
		var from: Dictionary = a.fighters[id]
		var to: Dictionary = b.fighters.get(id, from)
		_bodies[id].show_moment(from, to, k if from.pos[0].distance_to(to.pos[0]) < 3.0 else 0.0)
		fight._reviving[_bodies[id]] = from.revive
	if _roster_dirty:
		_roster_dirty = false
		fight.players.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.index < y.index)
		fight.bosses.clear()
		for id: int in fight.get_meta("boss_ids", []):
			if _bodies.has(id):
				fight.bosses.append(_bodies[id])
		fight.guest = _bodies.get(fight.get_meta("guest_id", 0))


func _make_fighter(fight: Fight, id: int, first: Dictionary) -> Fighter:
	var about: Dictionary = people[id]
	var f := Fighter.new()
	f.puppet = true
	for key: String in ["title", "color", "team", "index", "size", "max_hp", "accessory"]:
		f.set(key, about[key])
	f.base_size = f.size
	fight.add_fighter(f, Vector3(first.pos[0].x, first.pos[0].y, 0))
	f.net_id = id
	if about.player:
		fight.players.append(f)
	return f


func _show_things(fight: Fight, a: Dictionary, b: Dictionary, k: float) -> void:
	for id: int in _things.keys():
		if not a.things.has(id):
			_things[id].queue_free()
			_things.erase(id)
	for id: int in a.things:
		var from: Array = a.things[id]
		if not _things.has(id):
			_things[id] = _make_thing(fight, from)
		var n: Node3D = _things[id]
		var to: Array = b.things.get(id, from)
		var at: Vector2 = from[1].lerp(to[1], k)
		n.position = Vector3(at.x, at.y, 0)
		if n is Shot:
			n._model.rotation.z = lerp_angle(from[2], to[2], k)
		elif n is Pickup:
			n.rotation.z = lerp_angle(from[2], to[2], k)
			if from[3] == 0:
				n.fold()
		elif n is BlackHole:
			n.scale = Vector3.ONE * from[3] / 100.0
			n.spin(fight.get_process_delta_time())


func _make_thing(fight: Fight, t: Array) -> Node3D:
	var n: Node3D
	if t[0] == PEEL:
		n = Peel.new()
	elif t[0] == HOLE:
		n = BlackHole.new()
	elif t[0] >= SHOT_0:
		var s := Shot.new()
		s.kind = SHOTS[mini(t[0] - SHOT_0, SHOTS.size() - 1)]
		s.vel = Vector3(-1 if t[3] else 1, 0, 0)
		n = s
	else:
		var p := Pickup.make(KINDS[mini(t[0], KINDS.size() - 1)], -1, t[3] != 0)
		p.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
		n = p
	n.process_mode = Node.PROCESS_MODE_DISABLED
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fight.add_child(n)
	return n


func _play(e: Array) -> void:
	match e[0]:
		"burst": Fx.burst.callv(e.slice(1))
		"flash": Fx.flash.callv(e.slice(1))
		"muzzle": Fx.muzzle.callv(e.slice(1))
		"shell": Fx.shell.callv(e.slice(1))
		"spark": Fx.spark.callv(e.slice(1))
		"blood": Fx.blood.callv(e.slice(1))
		"arrive": Fx.arrive.callv(e.slice(1))
		"final": Fx.final_kill.callv(e.slice(1))
		"debris": Fx.debris.callv(e.slice(1))
		"shake": Fx.add_shake(e[1])
		"impact": Fx.impact(e[1], e[2], e[3])
		"beam": Fx.beam(e[1], e[2])
		"play": Sound.play.callv(e.slice(1))
		"say": Sound.say(e[1])
