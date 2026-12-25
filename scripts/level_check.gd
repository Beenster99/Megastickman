class_name LevelCheck
extends RefCounted
## Decides from the data alone whether a level can be played: nothing overlaps,
## heads have room, and every platform can be reached, whichever way the
## switches are set.

## Kept a little below what a double jump really does.
const JUMP_UP := 4.3
const JUMP_ACROSS := 6.0
const HEADROOM := 2.6
## Tops from here up count as the sky, where walls end.
const SKY := 17.0


## Everywhere a platform can ever be, as a box. "y" goes up.
static func sweep(p: Array) -> Rect2:
	var o: Dictionary = p[5] if p.size() > 5 else {}
	var r := Rect2(p[0] - p[2] * 0.5, p[1] - p[3], p[2], p[3])
	match p[4]:
		"move": r = r.grow_individual(absf(o.dx), absf(o.dy), absf(o.dx), absf(o.dy))
		"orbit": r = r.grow(o.r)
		"swing":
			var a := deg_to_rad(o.angle)
			var dx: float = sin(a) * o.length
			r = r.grow_individual(dx, 0.0, dx, (1.0 - cos(a)) * o.length)
	if o.has("by"):
		r = r.merge(Rect2(r.position + Vector2(o.to[0], o.to[1]), r.size))
	return r


## Whether a weight on a chain can swing without going through a platform.
static func arc_is_clear(platforms: Array, b: Dictionary) -> bool:
	for i in 13:
		var a := deg_to_rad(b.angle) * (i - 6) / 6.0
		var dir := Vector2(sin(a), -cos(a))
		for k in 25:
			var d: float = b.length * k / 24.0
			var at := Vector2(b.x, b.y) + dir * d
			var room: float = b.r + 0.35 if k == 24 else 0.3
			for p: Array in platforms:
				if sweep(p).grow(room).has_point(at):
					return false
	return true


static func problems(d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	_overlaps(d, out)
	_spawns(d, out)
	for k: float in [0.0, 1.0]:
		_reach(d, k, out)
	return out


static func _overlaps(d: Dictionary, out: Array[String]) -> void:
	var list: Array = d.platforms
	for i in list.size():
		var a := sweep(list[i])
		if list[i][3] < 1.0 and (a.position.x < -18.6 or a.end.x > 18.6):
			out.append("platform %d sticks out" % i)
		for j in range(i + 1, list.size()):
			var p: Array = list[i]
			var q: Array = list[j]
			var b := sweep(q)
			if a.position.x > b.end.x - 0.05 or b.position.x > a.end.x - 0.05:
				continue
			if p[4] == "orbit" and q[4] == "orbit" or _nested(p, q) or _nested(q, p):
				continue
			if p[3] > 1.0 and q[3] > 1.0:
				continue  # blocks may stand on the ground and beside each other
			if _pair(p, q):
				continue
			var gap := maxf(a.position.y - b.end.y, b.position.y - a.end.y)
			if gap < HEADROOM:
				out.append("platforms %d and %d are too close (%.1f)" % [i, j, gap])
	if d.has("bridge"):
		for p: Array in list.slice(2):
			var r := sweep(p)
			if r.position.x < 9.1 and r.end.x > -9.1 and r.position.y < 2.8:
				out.append("something is in the way of the bridge")


## Two halves of one floor that slide apart never touch each other.
static func _pair(p: Array, q: Array) -> bool:
	return p[1] == q[1] and p[5].has("by") and q[5].has("by") and signf(p[5].to[0]) == signf(p[0] - q[0]) and signf(q[5].to[0]) == signf(q[0] - p[0]) \
		and absf(p[0] - q[0]) >= (p[2] + q[2]) * 0.5 - 0.11


## A floor that slides out from under another one.
static func _nested(p: Array, q: Array) -> bool:
	return p[5].has("tucked") and absf(p[1] - q[1]) < 0.1 and absf(p[0] - q[0]) < q[2] * 0.5


static func _spawns(d: Dictionary, out: Array[String]) -> void:
	var room := 0.0
	var high := 0.0
	for p: Array in d.platforms:
		if p[1] < SKY:
			high = maxf(high, p[1])
			if p[4] in ["solid", "thin", "ice", "belt"] and not p[5].has("by"):
				room += p[2]
	if room < 26.0:
		out.append("too little solid floor")
	if high < 11.0:
		out.append("not tall enough")
	if d.get("ropes", []).is_empty():
		out.append("nowhere to hang a rope")


## Walks the level platform by platform, the way the bots do.
static func _reach(d: Dictionary, k: float, out: Array[String]) -> void:
	var spots := []
	for p: Array in d.platforms:
		var o: Dictionary = p[5]
		var x: float = p[0]
		var y: float = p[1]
		if o.has("tucked") and k < 0.5:
			continue
		if o.has("by"):
			x += o.to[0] * k
			y += o.to[1] * k
		if y > SKY or y < d.bounds[2] + 2.0:
			continue
		if d.has("lava") and y < d.lava + 0.5:
			continue
		var dx := 0.0
		var dy := 0.0
		if p[4] == "move":
			dx = absf(o.dx)
			dy = absf(o.dy)
		elif p[4] == "orbit":
			dx = o.r
			dy = o.r
		spots.append({"x": x, "half": p[2] * 0.5 + dx * 0.7, "low": y - dy, "high": y + dy, "p": p})
	if d.has("bridge"):
		spots.append({"x": 0.0, "half": 9.1, "low": -0.1, "high": -0.1, "p": []})
	for forward: bool in [true, false]:
		var seen := [0]
		var queue := [0]
		while not queue.is_empty():
			var a: Dictionary = spots[queue.pop_front()]
			for i in spots.size():
				if not i in seen and (_can_go(a, spots[i]) if forward else _can_go(spots[i], a)):
					seen.append(i)
					queue.append(i)
		if seen.size() < spots.size():
			out.append("%d platforms cannot be %s with switches at %d" % [spots.size() - seen.size(), "reached" if forward else "left", k])
			return


static func _can_go(a: Dictionary, b: Dictionary) -> bool:
	var rise: float = b.low - a.high
	var gap: float = absf(a.x - b.x) - a.half - b.half
	return rise <= JUMP_UP and gap <= JUMP_ACROSS - maxf(0.0, rise) * 0.6
