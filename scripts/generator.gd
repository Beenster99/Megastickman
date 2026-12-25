class_name Generator
extends RefCounted
## Invents levels. The same seed always gives the same level, on every computer,
## so an online game only has to share the number. The result is the same kind of
## data as the handmade arenas in Levels, and Arena builds both.
##
## A draft is: some ground, three or four storeys above it, then moving parts,
## a switch or two, hazards, ropes and loose things. LevelCheck throws out drafts
## that nobody could play, and the next one is tried.

const COUNT := 100
const THEMES := ["sunset", "forest", "ice", "day", "candy", "lava", "night", "canyon", "factory", "space"]
const ROPE_TOP := 20.5
const TRIES := 80

const BREAKS := {"sunset": ["glass", "metal"], "canyon": ["wood", "stone"], "lava": ["stone"], "ice": ["ice"], "forest": ["wood"],
	"candy": ["candy"], "night": ["wood"], "day": ["wood", "glass", "metal"], "factory": ["metal"], "space": ["glass"]}
const PANES := {"sunset": "glass", "canyon": "stone", "lava": "stone", "ice": "ice", "forest": "stone", "candy": "candy",
	"night": "paper", "day": "glass", "factory": "glass", "space": "stone"}
const PANE_HP := {"glass": 18, "ice": 24, "candy": 30, "stone": 34, "paper": 6}
const ROPES := {"sunset": ["hook"], "canyon": ["vine"], "lava": ["chain"], "ice": ["rope"], "forest": ["rope", "vine"],
	"candy": ["rope"], "night": ["rope"], "day": ["hook", "rope"], "factory": ["hook", "chain"], "space": ["chain"]}
const BALLS := {"forest": "log", "canyon": "log", "night": "bell"}
const ECHO := {"sunset": 0.03, "canyon": 0.1, "lava": 0.12, "ice": 0.08, "forest": 0.05, "candy": 0.04, "night": 0.09,
	"day": 0.05, "factory": 0.13, "space": 0.0}
## Kinds of ground: [weight, how far through the hundred it first shows up].
const GROUNDS := {"flat": [3, 0.0], "steps": [3, 0.0], "blocks": [3, 0.0], "split": [3, 0.05], "bounce": [2, 0.08], "islands": [3, 0.12],
	"walls": [2, 0.1], "bridge": [2, 0.15], "belts": [2, 0.2], "column": [2, 0.25], "stones": [2, 0.4]}

var rng := RandomNumberGenerator.new()
var theme := ""
## 0 for the first level, 1 for the hundredth.
var hard := 0.5
var even := true  # the left mirrors the right
var platforms: Array = []
var def := {}
## Things already standing on a platform: index -> [[x, half width], ...].
var _taken := {}
var _switched := {}


## Level 1 to 100.
static func numbered(n: int) -> Dictionary:
	var i := clampi(n, 1, COUNT) - 1
	return make(LevelSeeds.SEEDS[i], i / 99.0, theme_of(n))


static func theme_of(n: int) -> String:
	# Every ten levels go through all ten places, in a different order.
	var i := n - 1
	return THEMES[(i * ([1, 3, 7, 9][i / 10 % 4]) + i / 10) % 10]


## A level nobody has seen before.
static func wild(seed_no: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = _mix(seed_no, 999)
	return make(seed_no, r.randf_range(0.25, 1.0), THEMES[r.randi() % THEMES.size()])


static func make(seed_no: int, how_hard: float, where: String) -> Dictionary:
	for i in TRIES:
		var g := Generator.new()
		g.rng.seed = _mix(seed_no, i)
		g.hard = how_hard
		g.theme = where
		var d := g._draft()
		if LevelCheck.problems(d).is_empty():
			return d
	push_warning("No playable level in seed %d" % seed_no)
	return Levels.ARENAS.rooftop


static func _mix(a: int, b: int) -> int:
	return (a * 1000003 + b * 7919 + 12345) & 0x7fffffffffff


# ---- dice ------------------------------------------------------------------

func _chance(p: float) -> bool:
	return rng.randf() < p


## A length to the nearest tenth, which keeps the numbers readable.
func _len(a: float, b: float) -> float:
	return snappedf(rng.randf_range(a, b), 0.1)


func _any(list: Array) -> Variant:
	return list[rng.randi() % list.size()]


func _side() -> float:
	return 1.0 if _chance(0.5) else -1.0


# ---- drafting --------------------------------------------------------------

func _draft() -> Dictionary:
	even = _chance(0.55)
	def = {"name": "", "theme": theme, "bounds": [-19, 19, -7, 18], "echo": ECHO[theme], "generated": true}
	if theme == "space":
		def.gravity = 0.55
	platforms = []
	_ground()
	_storeys()
	def.platforms = platforms
	_lift()
	_break_some()
	_gimmicks()
	_hazards()
	_levers()
	_panes()
	_ropes()
	_props()
	return def


func _add(x: float, top: float, w: float, h: float, type: String, opt := {}) -> int:
	platforms.append([snappedf(x, 0.05), snappedf(top, 0.05), snappedf(w, 0.1), h, type, opt])
	return platforms.size() - 1


func _ground() -> void:
	var bag := []
	for kind: String in GROUNDS:
		if hard >= GROUNDS[kind][1]:
			for i in GROUNDS[kind][0]:
				bag.append(kind)
	if theme == "lava":
		bag = bag.filter(func(k: String) -> bool: return k in ["split", "islands", "bounce", "bridge", "stones"])
		bag.append_array(["split", "islands"])
	elif theme == "factory":
		bag.append_array(["belts", "belts", "belts"])
	elif theme == "candy":
		bag.append_array(["bounce", "bounce"])
	elif theme == "canyon":
		bag.append_array(["bridge", "bridge"])
	var kind: String = _any(bag)
	def.ground = kind
	var solid := "ice" if theme == "ice" else "solid"
	match kind:
		"flat":
			_add(0, 0, _len(26, 34), 6, solid)
			def.wide = true
		"steps":
			var mid := _len(13, 19)
			var w := _len(5.6, 7.4)
			var up := _len(1.4, 2.6) * (1.0 if _chance(0.7) else -1.0)
			_add(0, 0, mid, 7, solid)
			for side: float in [-1.0, 1.0]:
				if not even:
					up = _len(1.2, 2.6)
				_add(side * (mid + w) * 0.5, up, w, 8, solid)
			def.wide = true
		"blocks":
			var wide := _len(29, 34)
			var h := _len(2.4, 3.6)
			var w := _len(3.0, 5.0)
			var x := _len(5.0, 11.0)
			var list := [[-x, w, h]]
			if even:
				list.append([x, w, h])
			elif _chance(0.7):
				list.append([_len(4.0, 11.0), _len(3.0, 5.0), _len(1.6, 3.6)])
			_ground_around(list, wide, solid)
			def.wide = true
		"walls":
			_add(0, 0, 37, 6, solid)
			_add(-17.6, 18, 1.8, 18, "solid")
			_add(17.6, 18, 1.8, 18, "solid")
			def.bounds = [-17, 17, -3, 18]
			def.wide = true
		"belts":
			var way := _side() * _len(2.2, 3.2)
			_add(-8.6, 0, 17.2, 5, "belt", {"speed": way, "flip": "b"})
			_add(8.6, 0, 17.2, 5, "belt", {"speed": -way if even else way, "flip": "b"})
			_switched.b = 0
			def.wide = true
		"column":
			var wide := _len(30, 34)
			_ground_around([[0.0 if even else _len(-4.0, 4.0), _len(3.4, 5.2), 7.3]], wide, solid)
		"split":
			var gap := _len(4.6, 8.0)
			var w := _len(9.0, 12.5)
			var shift := 0.0 if even else _len(-2.0, 2.0)
			for side: float in [-1.0, 1.0]:
				_add(shift + side * (gap + w) * 0.5, 0.0 if even or side < 0 else _len(-0.8, 1.2), w, 7, solid)
			if _chance(0.35):
				_add(shift, -0.6, 2.8, 0.4, "move", {"dx": snappedf((gap - 2.8) * 0.5 - 0.3, 0.1), "dy": 0, "period": _len(4.5, 6.5)})
		"bounce":
			var gap := _len(6.0, 14.0)
			var w := minf(10.0, 17.5 - gap * 0.5)
			for side: float in [-1.0, 1.0]:
				_add(side * (gap + w) * 0.5, 0, w, 5, solid)
			_add(0, -1.2, gap, 1.4, "bounce")
		"islands":
			var gap := _len(3.0, 4.4)
			var mid := _len(5.6, 8.4)
			var w := _len(6.6, 8.6)
			var high := _len(-0.8, 1.4)
			_add(0, high, mid, 5, solid)
			for side: float in [-1.0, 1.0]:
				_add(side * (mid * 0.5 + gap + w * 0.5), 0.0 if even or side < 0 else _len(-0.8, 1.4), w, 5, solid)
		"bridge":
			_add(-13.6, 0, 9, 7, solid)
			_add(13.6, 0, 9, 7, solid)
			def.bridge = [-9.1, 9.1, -0.1]
		"stones":
			# Stepping stones.
			var w := _len(4.8, 5.8)
			var gap := _len(2.6, 3.4)
			for i in 4:
				var side := -1.0 if i < 2 else 1.0
				var out := gap * 0.5 + w * 0.5 + (gap + w if i in [0, 3] else 0.0)
				_add(side * out, _len(-0.8, 1.2), w, 5, solid)
	var pits: bool = kind in ["split", "islands", "bridge", "stones"]
	if theme == "lava" or pits and theme in ["factory", "canyon"] and _chance(hard * 0.35):
		def.lava = -3.2


## Ground with blocks standing in it. The stretches between them are separate
## pieces, so that the bots know they have to climb over.
func _ground_around(blocks: Array, wide: float, solid: String) -> void:
	var x := -wide * 0.5
	for b: Array in blocks + [[wide * 0.5, 0.0, 0.0]]:
		var end: float = b[0] - b[1] * 0.5
		_add((x + end) * 0.5, 0, end - x, 6, solid)
		if b[1] > 0.0:
			_add(b[0], b[2], b[1], 6.0 + b[2], solid)
		x = b[0] + b[1] * 0.5


## Rows of platforms, each arranged differently from the one below.
func _storeys() -> void:
	var count := 4 if _chance(0.78) else 3
	var step := 3.72 if count == 4 else _len(3.8, 4.1)
	var last := ""
	var kinds := ["wings", "centre", "trio", "inner", "long", "stagger", "decks", "crumbs"]
	for i in count:
		var y := (i + 1) * step + _len(-0.15, 0.1 if i < count - 1 else 0.0)
		var pool := kinds.filter(func(k: String) -> bool: return k != last and (i < count - 1 or k in ["wings", "centre", "inner", "trio", "crumbs"]))
		var kind: String = _any(pool)
		last = kind
		for p: Array in _row(kind):
			_floor(p[0], y + (p[2] if p.size() > 2 else 0.0), p[1])


## Where the platforms of one storey go: [x, width, height above the row].
func _row(kind: String) -> Array:
	var out := []
	match kind:
		"wings":
			var x := _len(8.6, 12.4)
			var w := _len(5.4, 8.6)
			out = [[-x, w], [x, w] if even else [_len(8.6, 12.4), _len(5.4, 8.6)]]
		"centre":
			out = [[0.0 if even else _len(-3.0, 3.0), _len(6.5, 11.0)]]
		"trio":
			var w := _len(4.2, 6.0)
			out = [[0.0, _len(4.6, 6.6)], [-_len(11.6, 13.8), w], [_len(11.6, 13.8), w]]
			if even:
				out[2][0] = -out[1][0]
		"inner":
			var x := _len(5.4, 7.6)
			var w := _len(5.0, 6.6)
			out = [[-x, w], [x, w] if even else [_len(5.0, 8.0), _len(4.6, 7.0)]]
		"long":
			var side := _side()
			out = [[side * _len(5.0, 7.0), _len(11.0, 14.0)], [-side * _len(9.5, 12.0), _len(4.4, 6.0)]]
		"stagger":
			var side := _side()
			out = [[-side * _len(10.0, 12.5), _len(4.6, 6.4), -0.4], [0.0, _len(4.6, 6.2), 0.0], [side * _len(10.0, 12.5), _len(4.6, 6.4), 0.4]]
		"decks":
			# A whole floor with one hole in it.
			var hole := 0.0 if even else _len(-6.0, 6.0)
			var gap := _len(3.6, 5.4)
			var edge := _len(14.0, 16.4)
			for side: float in [-1.0, 1.0]:
				var w := snappedf(edge - side * hole - gap * 0.5, 0.1)
				out.append([side * (edge - w * 0.5), w])
		"crumbs":
			var gap := _len(3.0, 4.0)
			var up := _len(-0.4, 0.4)
			for i in 4:
				var w := _len(3.2, 4.4) if not even or i < 2 else out[3 - i][1] as float
				var x := (i - 1.5) * (gap + 4.0)
				out.append([x, w, up if i in [1, 2] else -up])
	for p: Array in out:
		var limit := 16.4 if def.get("ground") == "walls" else 17.6
		p[0] = clampf(p[0], -limit + p[1] * 0.5, limit - p[1] * 0.5)
	return out


## One platform of a storey, which may turn out to move.
func _floor(x: float, y: float, w: float) -> void:
	# Blocks on the ground may be in the way: move over, or do without.
	var ok := false
	for k in 9:
		var by: float = [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0][k]
		if absf(x + by) + w * 0.5 < 17.6 and _free(x + by - w * 0.5, x + by + w * 0.5, y - 3.1, y + 2.0):
			x += by
			ok = true
			break
	if not ok:
		return
	var plain := "ice" if theme == "ice" and _chance(0.6) else "thin"
	var roll := rng.randf()
	var lively := 0.06 + hard * 0.26
	if roll < lively and w < 7.0:
		var dx := _len(1.0, 2.4)
		_add(x, y, minf(w, 4.6), 0.4, "move", {"dx": dx * _side(), "dy": 0.0, "period": _len(4.6, 7.5)})
	elif roll < lively * 1.4 and w < 7.5:
		var length := snappedf(26.0 - y, 0.1)
		_add(x, y, minf(w, 5.6), 0.45, "swing", {"length": length, "angle": _len(4.0, 7.0), "period": _len(4.2, 5.6)})
	elif roll < lively * 1.4 + (0.2 if theme == "factory" else 0.04):
		var opt := {"speed": _side() * _len(1.8, 3.0)}
		if _chance(0.5):
			opt.flip = "b"
			_switched.b = 0
		_add(x, y, w, 0.35, "belt", opt)
	else:
		_add(x, y, w, 0.35, plain)


func _is_floor(i: int) -> bool:
	var p: Array = platforms[i]
	return p[3] <= 0.42 and p[4] in ["thin", "ice"]


func _is_plain(i: int) -> bool:
	return platforms[i][5].is_empty() and platforms[i][4] in ["thin", "ice", "solid"] and platforms[i][2] > 2.0


## Whether nothing stands in this box, except perhaps one platform.
func _free(x0: float, x1: float, y0: float, y1: float, but := -1) -> bool:
	for i in platforms.size():
		if i == but:
			continue
		var r := LevelCheck.sweep(platforms[i])
		if r.position.x < x1 and r.end.x > x0 and r.position.y < y1 and r.end.y > y0:
			return false
	if def.has("bridge") and y0 < 1.0 and x0 < 9.1 and x1 > -9.1:
		return false
	return true


## A platform that goes up and down between two storeys, or a big wheel.
func _lift() -> void:
	if theme in ["candy", "sunset", "day", "space"] and _chance(0.12 + hard * 0.2):
		var y := _len(8.6, 10.0)
		var r := _len(3.2, 4.0)
		# The wheel takes the place of whatever was in the middle.
		var room := func(p: Array) -> bool:
			var s := LevelCheck.sweep(p)
			return p[3] > 0.6 or s.end.x < -r - 2.2 or s.position.x > r + 2.2 or s.end.y < y - r - 2.8 or s.position.y > y + r + 2.8
		if platforms.filter(func(p: Array) -> bool: return p[3] <= 0.6 and not room.call(p)).size() <= 3:
			platforms.assign(platforms.filter(room))
			var period := _len(16.0, 22.0) * _side()
			for i in 4:
				_add(0, y, 3.0, 0.35, "orbit", {"r": r, "period": period, "phase": i * 0.25})
			return
	if not _chance(0.3 + hard * 0.25):
		return
	for i in 12:
		var x := 0.0 if i == 0 else _len(-15.0, 15.0)
		var w := _len(2.8, 3.6)
		var dy := _len(1.8, 3.4)
		var y := _len(3.4, 11.0)
		if _free(x - w * 0.5 - 0.35, x + w * 0.5 + 0.35, y - dy - 2.9, y + dy + 2.6):
			_add(x, y, w, 0.4, "move", {"dx": 0.0, "dy": dy, "period": _len(6.0, 9.0), "lift": true})
			return


func _break_some() -> void:
	var share := 0.14 + hard * 0.26
	for i in platforms.size():
		if _is_floor(i) and _is_plain(i) and _chance(share):
			var stuff: String = _any(BREAKS[theme])
			var opt := {"hp": rng.randi_range(5, 9) * 10, "stuff": stuff, "back": rng.randi_range(11, 16)}
			if stuff in ["stone", "ice", "wood"] and _chance(0.35):
				opt.crumble = true
			platforms[i][5] = opt


# ---- switches --------------------------------------------------------------

## What the switches do. Group "a" changes the building, group "b" the machines.
func _gimmicks() -> void:
	if not _chance(0.35 + hard * 0.55):
		return
	var ways := ["slide", "slide", "split", "split", "raise"]
	if def.has("lava"):
		ways.append_array(["lava", "lava"])
	if def.ground in ["split", "islands"]:
		ways.append("rise")
	if theme == "space":
		ways.append_array(["gravity", "gravity"])
	for i in 4:
		if _gimmick(_any(ways)):
			return


func _gimmick(way: String) -> bool:
	match way:
		"slide":
			# A second floor slides out from under the first.
			var some := []
			for i in platforms.size():
				if _is_floor(i) and _is_plain(i) and platforms[i][2] >= 5.0 and absf(platforms[i][0]) > 5.0:
					some.append(i)
			if some.is_empty():
				return false
			var first: Array = platforms[_any(some)]
			var far := _len(4.4, 6.4)
			var done := false
			for i: int in some:
				var p: Array = platforms[i]
				if p != first and not (even and p[1] == first[1]):
					continue
				var dir := -signf(p[0])
				var w: float = minf(p[2] - 0.6, 6.2)
				var to := minf(far, p[2])
				_add(p[0] + dir * (p[2] - w) * 0.4, p[1] - 0.03, w, 0.3, "thin", {"by": "a", "to": [dir * to, 0], "tucked": true})
				platforms[-1][1] = p[1] - 0.03
				done = true
			if done:
				_switched.a = 0
			return done
		"split":
			# A floor that opens in the middle.
			for i in platforms.size():
				var p: Array = platforms[i]
				if _is_floor(i) and _is_plain(i) and p[2] >= 8.0:
					var w: float = p[2] * 0.5
					var gap := _len(1.8, 3.0)
					var x: float = p[0]
					platforms[i] = [snappedf(x - w * 0.5, 0.05), p[1], w, p[3], p[4], {"by": "a", "to": [-gap, 0]}]
					platforms.append([snappedf(x + w * 0.5, 0.05), p[1], w, p[3], p[4], {"by": "a", "to": [gap, 0]}])
					_switched.a = 0
					return true
			return false
		"raise":
			# Part of the ground is a lift.
			if not def.ground in ["steps", "split", "islands"]:
				return false
			var up := _len(1.6, 2.5)
			for i in platforms.size():
				var p: Array = platforms[i]
				if p[4] in ["solid", "ice"] and p[3] > 4.0 and absf(p[0]) > 5.0 and p[1] < 1.6:
					p[5] = {"by": "a", "to": [0, up]}
			_switched.a = 0
			return true
		"rise":
			var x := 0.0
			var w := 0.0
			var lefts := platforms.filter(func(p: Array) -> bool: return p[3] > 4.0)
			lefts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
			if platforms.any(func(p: Array) -> bool: return p[4] == "move" and p[1] < 1.0):
				return false
			for i in lefts.size() - 1:
				var a: float = lefts[i][0] + lefts[i][2] * 0.5
				var b: float = lefts[i + 1][0] - lefts[i + 1][2] * 0.5
				x = (a + b) * 0.5
				w = b - a - 0.3
				_add(x, -10.0, w, 0.4, "thin", {"by": "a", "to": [0, 9.7], "chains": true, "tucked": true})
			_switched.a = 0
			return true
		"lava":
			def.lava_by = ["a", _len(3.8, 4.8)]
			_switched.a = 8
			return true
		"gravity":
			def.gravity_by = ["a", 1.35]
			_switched.a = 12
			return true
	return false


## Two levers for each group, on different storeys and sides if possible.
func _levers() -> void:
	var list := []
	for group: String in _switched:
		var spots := []
		for i in platforms.size():
			var p: Array = platforms[i]
			if not _is_plain(i) and not (p[4] == "belt" and p[3] < 1.0) or p[1] > 17.0:
				continue
			for side: float in [-1.0, 1.0]:
				var x: float = p[0] + side * (p[2] * 0.5 - (1.0 if p[2] < 12.0 else 2.4))
				if absf(x) < 16.6 and _clear(i, x, 0.9) and _free(x - 0.4, x + 0.4, p[1] + 0.05, p[1] + 2.0):
					spots.append([x, p[1], i])
		var first: Array = []
		for k in 2:
			var far := spots.filter(func(s: Array) -> bool: return first.is_empty() or s[2] != first[2] and s[0] * first[0] <= 0.0)
			if far.is_empty():
				far = spots.filter(func(s: Array) -> bool: return first.is_empty() or s[2] != first[2])
			if far.is_empty():
				break
			var s: Array = _any(far)
			first = s
			_take(s[2], s[0], 0.9)
			spots.erase(s)
			list.append([snappedf(s[0], 0.05), s[1], group, _switched[group]])
	if not list.is_empty():
		def.switches = list


func _clear(i: int, x: float, half: float) -> bool:
	for t: Array in _taken.get(i, []):
		if absf(t[0] - x) < t[1] + half:
			return false
	return true


func _take(i: int, x: float, half: float) -> void:
	if not _taken.has(i):
		_taken[i] = []
	_taken[i].append([x, half])


# ---- dangers ---------------------------------------------------------------

func _hazards() -> void:
	var left := 0
	if hard > 0.05:
		left = rng.randi_range(0, 1) + int(hard * 1.7)
	var order := ["saw", "ball", "press"]
	if theme == "factory":
		order = ["press", "saw", "ball"]
	elif _chance(0.5):
		order = ["ball", "press", "saw"]
	for kind: String in order:
		if left > 0 and _hazard(kind):
			left -= 1


func _hazard(kind: String) -> bool:
	match kind:
		"saw":
			for k in 8:
				var i := rng.randi() % platforms.size()
				var p: Array = platforms[i]
				if not _is_plain(i) or p[2] < 9.0 or p[1] > 12.0:
					continue
				var dx := minf(_len(2.6, 6.5), p[2] * 0.5 - 2.4)
				var r := 0.9 if p[3] > 1.0 else 0.65
				var lie: float = p[2] * 0.5 - dx - 2.2
				var x: float = p[0] + (0.0 if even else _len(-lie, lie))
				if not _clear(i, x, dx + r) or not _free(x - dx - r, x + dx + r, p[1] + 0.05, p[1] + 2.6):
					continue
				_take(i, x, dx + r + 0.3)
				var s := {"x": snappedf(x, 0.05), "y": p[1], "dx": dx, "dy": 0, "period": snappedf(3.4 + dx * 0.55, 0.1), "r": r}
				if _chance(0.6):
					s.off = "b"
					_switched.b = 0
				def.saws = [s]
				return true
		"ball":
			var what: String = BALLS.get(theme, "iron")
			for k in 14:
				var x := 0.0 if k < 4 else _len(-12.0, 12.0)
				var b := {"x": x, "y": 24.0, "length": _len(9.0, 16.5), "angle": _len(14.0, 30.0), "period": _len(4.4, 6.4),
					"r": _len(0.75, 1.05), "kind": what}
				if LevelCheck.arc_is_clear(platforms, b):
					def.balls = [b]
					return true
		"press":
			for k in 8:
				var i := rng.randi() % platforms.size()
				var p: Array = platforms[i]
				if p[4] not in ["solid", "belt", "ice"] or p[3] < 4.0 or p[2] < 7.5 or p[5].has("by"):
					continue
				var x: float = p[0] + _len(-p[2] * 0.5 + 2.4, p[2] * 0.5 - 2.4)
				var list := [x]
				if even and absf(x) > 3.0 and platforms.any(func(q: Array) -> bool: return q[1] == p[1] and q[3] >= 4.0 and absf(-x - q[0]) < q[2] * 0.5 - 2.0):
					list.append(-x)
				if list.any(func(at: float) -> bool: return not _free(at - 1.4, at + 1.4, p[1] + 0.05, p[1] + 6.2) or not _clear(i, at, 1.6)):
					continue
				def.presses = []
				var period := _len(3.8, 5.0)
				for at: float in list:
					for j in platforms.size():
						if platforms[j][1] == p[1]:
							_take(j, at, 1.7)
					def.presses.append({"x": snappedf(at, 0.05), "y": p[1], "height": 4.4, "w": 1.9, "period": period,
						"phase": 0.5 * def.presses.size(), "off": "b"})
				_switched.b = 0
				return true
	return false


# ---- things to use ---------------------------------------------------------

func _panes() -> void:
	var stuff: String = PANES[theme]
	var list := []
	var want := rng.randi_range(0, 3) + (2 if theme == "night" else 0)
	for k in want * 4:
		if list.size() >= want:
			break
		var i := rng.randi() % platforms.size()
		var p: Array = platforms[i]
		if not _is_plain(i) or p[2] < 6.0 or p[1] > 12.5:
			continue
		var x: float = p[0] + _len(-p[2] * 0.5 + 2.2, p[2] * 0.5 - 2.2)
		var both := [[x, i]]
		if even and absf(x) > 2.0:
			for j in platforms.size():
				if platforms[j][1] == p[1] and _is_plain(j) and absf(-x - platforms[j][0]) < platforms[j][2] * 0.5 - 1.5:
					both.append([-x, j])
					break
		for b: Array in both:
			if _clear(b[1], b[0], 0.7) and _free(b[0] - 0.4, b[0] + 0.4, p[1] + 0.05, p[1] + 3.0):
				_take(b[1], b[0], 0.7)
				list.append([snappedf(b[0], 0.05), p[1], 2.6, stuff, PANE_HP[stuff]])
	if not list.is_empty():
		def.panes = list


## Ropes hang in the gaps, down to where a jump can reach them.
func _ropes() -> void:
	var some := []
	for i in 65:
		var x := -16.0 + i * 0.5
		var end := -1.5
		for p: Array in platforms:
			var r := LevelCheck.sweep(p)
			if r.position.x - 0.5 < x and r.end.x + 0.5 > x and r.end.y < ROPE_TOP:
				end = maxf(end, r.end.y)
		if def.has("balls") and absf(x - def.balls[0].x) < 2.0:
			continue
		var length := minf(ROPE_TOP - end - 2.7, 15.5)
		if length > 6.4:
			some.append([x, snappedf(length + _len(-0.4, 0.2), 0.1)])
	var kind: String = _any(ROPES[theme])
	var list := []
	var want := rng.randi_range(2, 4)
	for k in 30:
		if some.is_empty() or list.size() >= want:
			break
		var r: Array = _any(some)
		some.erase(r)
		var pair := [r]
		if even and absf(r[0]) > 2.4:
			for o: Array in some:
				if o[0] == -r[0]:
					pair.append([o[0], r[1]])
		if list.any(func(l: Array) -> bool: return pair.any(func(q: Array) -> bool: return absf(l[0] - q[0]) < 4.6)):
			continue
		for q: Array in pair:
			list.append([q[0], ROPE_TOP, q[1], kind])
	if not list.is_empty():
		def.ropes = list


func _props() -> void:
	var crates := []
	var barrels := []
	var boxes := rng.randi_range(2, 4)
	var booms := rng.randi_range(0, 1) + int(hard * 1.6 + rng.randf() * 0.7)
	for k in 40:
		if boxes + booms <= 0:
			break
		var i := rng.randi() % platforms.size()
		var p: Array = platforms[i]
		if not _is_plain(i) or p[2] < 4.0 or p[1] > 17.0:
			continue
		var x: float = p[0] + _len(-p[2] * 0.5 + 0.9, p[2] * 0.5 - 0.9)
		if absf(x) > 16.4 or not _clear(i, x, 0.7) or not _free(x - 0.6, x + 0.6, p[1] + 0.05, p[1] + 2.4):
			continue
		_take(i, x, 0.7)
		x = snappedf(x, 0.05)
		if booms > 0 and _chance(0.4):
			booms -= 1
			barrels.append([x, p[1]])
		elif boxes > 0:
			boxes -= 1
			crates.append([x, p[1]])
			if boxes > 0 and _chance(0.3):
				boxes -= 1
				crates.append([x, p[1] + 1.0])
	if not crates.is_empty():
		def.crates = crates
	if not barrels.is_empty():
		def.barrels = barrels
