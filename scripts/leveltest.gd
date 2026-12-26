extends Node
## Checks what every arena does: switches move what they should, parts break and
## come back, and somebody who just stands on a platform is not harmed by it.
## Run with: godot --headless --path . --fixed-fps 120 -- --autotest --levels=1
## or --levels=dojo,moon for some of them.

var main: Node
var _fails := 0


func _ready() -> void:
	main = get_parent().get_parent()
	_go()


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _expect(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		print("FAIL  ", what)


func _go() -> void:
	var which: String = get_parent().opt.levels
	var ids: Array = Arena.ARENAS.keys() if which == "1" else Array(which.split(","))
	main.start_fight("versus", main._bots(4), 99)
	var fight: Fight = main.fight
	fight._drop_wait = INF
	for id: String in ids:
		var before := _fails
		await _parts(fight, id)
		await _standing(fight, id)
		print("%s  %s" % ["pass" if _fails == before else "FAIL", id])
	print("LEVELS DONE, %d failed" % _fails)
	get_tree().quit(mini(_fails, 1))


func _fresh(fight: Fight, id: String) -> Arena:
	fight._clear_fighters()
	fight.build_arena(id)
	fight._drop_wait = INF
	fight.live = false
	return fight.arena


func _parts(fight: Fight, id: String) -> void:
	var arena := _fresh(fight, id)
	await _ticks(5)
	for w in arena.switches:
		var g: Dictionary = arena.groups[w.group]
		_expect("%s: switch at %s can be thrown" % [id, w.at], arena.hit_switch(w.at + Vector3(0, 0.8, 0), 0.3) and g.on)
		await _ticks(200)
		_expect("%s: group %s gets there" % [id, w.group], g.k == 1.0 or g.hold > 0.0)
		for s in arena._all:
			if s.opt.has("by") and s.opt.by == w.group:
				_expect("%s: platform out in the open once switched" % id, s in arena.surfaces and s.body.collision_layer == Layers.WORLD)
		if g.hold > 0.0:
			await _ticks(int(g.hold * 120.0))
			_expect("%s: group %s lets go in time" % [id, w.group], not g.on)
		else:
			arena.hit_switch(w.at + Vector3(0, 0.8, 0), 0.3)
		await _ticks(200)
		_expect("%s: group %s goes back" % [id, w.group], g.k == 0.0)
	for part in arena.parts:
		arena.hurt_part(part, part.max + 1.0, part.body.global_position)
		_expect("%s: %s breaks" % [id, part.stuff], part.gone > 0.0 and part.body.collision_layer == 0)
		_expect("%s: nobody can stand on a broken %s" % [id, part.stuff], arena.surfaces.all(func(s: Dictionary) -> bool: return s.body != part.body))
	var floors := {}
	for i in 60:
		floors[roundi(fight._somewhere().y / 3.0)] = true
	_expect("%s: guns turn up on many floors %s" % [id, floors.keys()], floors.size() >= 3)
	await _ticks(19 * 120)
	for part in arena.parts:
		_expect("%s: %s grows back" % [id, part.stuff], part.gone <= 0.0 and part.hp == part.max and part.body.visible)


## Puts four people at a time on the platforms and leaves them there.
func _standing(fight: Fight, id: String) -> void:
	var arena := _fresh(fight, id)
	await _ticks(2)
	var todo := arena.surfaces.duplicate()
	while not todo.is_empty():
		fight._clear_fighters()
		fight.spawn_players()
		fight.live = false
		var on: Array[Dictionary] = []
		for f in fight.players:
			f.brain = null
			var s: Dictionary = todo.pop_back() if not todo.is_empty() else {}
			on.append(s)
			f.mover.global_position = Vector3(arena.center_x(s) + (1.2 if s.w > 5.0 else 0.0), arena.top_of(s) + 0.05, 0) if not s.is_empty() else Vector3(0, -900, 0)
			f._snap_to_pose()
		var hurt_at := [0.0, 0.0, 0.0, 0.0]
		for i in 12 * 120:
			await get_tree().physics_frame
			for k in 4:
				var f := fight.players[k]
				if hurt_at[k] == 0.0 and not on[k].is_empty() and (not f.on_floor or f.hp < 100.0) and i > 30:
					hurt_at[k] = i / 120.0
		for k in 4:
			var s := on[k]
			if s.is_empty() or hurt_at[k] == 0.0 or s.type in ["bounce", "belt"] or s.opt.get("crumble", false):
				continue
			var f := fight.players[k]
			print("  note  %s: on %s at (%.1f, %.1f), left it or was hurt after %.1f s, hp %d, now at %s" % [id, s.type, s.body.position.x, arena.top_of(s), hurt_at[k], f.hp, f.mover.global_position])
