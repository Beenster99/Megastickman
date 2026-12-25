class_name Sketch
extends RefCounted
## Paints flat scenery out of coloured triangles and turns it into one mesh, so
## a whole skyline costs a single draw call.

static var _paint: StandardMaterial3D

var _verts := PackedVector3Array()
var _cols := PackedColorArray()
var _z := 0.0


## Whatever is painted next goes in front of what is there already.
func up() -> Sketch:
	_z += 0.04
	return self


func tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	_verts.append_array([Vector3(a.x, a.y, _z), Vector3(b.x, b.y, _z), Vector3(c.x, c.y, _z)])
	_cols.append_array([ca, cb, cc])


## A box from its bottom left corner, shaded from top to bottom.
func rect(x: float, y: float, w: float, h: float, top: Color, bottom := Color(0, 0, 0, 0)) -> void:
	var low := bottom if bottom.a > 0.0 or top.a == 0.0 else top
	tri(Vector2(x, y), Vector2(x, y + h), Vector2(x + w, y + h), low, top, top)
	tri(Vector2(x, y), Vector2(x + w, y + h), Vector2(x + w, y), low, top, low)


## A filled outline. It must not have dents seen from its first point.
func poly(points: Array, top: Color, bottom := Color(0, 0, 0, 0)) -> void:
	var low := bottom if bottom.a > 0.0 else top
	var lo := INF
	var hi := -INF
	for p: Vector2 in points:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var tint := func(p: Vector2) -> Color: return low.lerp(top, (p.y - lo) / maxf(0.001, hi - lo))
	for i in range(1, points.size() - 1):
		tri(points[0], points[i], points[i + 1], tint.call(points[0]), tint.call(points[i]), tint.call(points[i + 1]))


func disc(at: Vector2, r: float, tint: Color, rim := Color(0, 0, 0, 0), sides := 24, squash := 1.0) -> void:
	var edge := rim if rim != Color(0, 0, 0, 0) else tint
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides) * r * Vector2(1, squash)
		var b := Vector2.from_angle(TAU * (i + 1) / sides) * r * Vector2(1, squash)
		tri(at, at + a, at + b, tint, edge, edge)


func line(a: Vector2, b: Vector2, width: float, tint: Color, end := -1.0) -> void:
	var n := (b - a).normalized().orthogonal() * width * 0.5
	var m := n if end < 0.0 else n / width * end
	tri(a - n, a + n, b + m, tint, tint, tint)
	tri(a - n, b + m, b - m, tint, tint, tint)


func lattice(a: Vector2, b: Vector2, width: float, bar: float, tint: Color) -> void:
	var along := (b - a).normalized()
	var n := along.orthogonal() * width * 0.5
	line(a - n, b - n, bar, tint)
	line(a + n, b + n, bar, tint)
	var steps := maxi(1, int(a.distance_to(b) / width))
	var side := 1.0
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		line(p + n * side, q - n * side, bar * 0.7, tint)
		side = -side


func cloud(at: Vector2, size: float, tint: Color, rng: RandomNumberGenerator) -> void:
	var clear := Color(tint, 0.0)
	for i in 7:
		var x := (i - 3) * size * 0.32
		disc(at + Vector2(x, rng.randf_range(-0.05, 0.12) * size), size * (0.5 - absf(i - 3) * 0.09), tint, clear, 18, 0.55)


func mesh() -> MeshInstance3D:
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.disable_fog = true
	var m := MeshInstance3D.new()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	var a := ArrayMesh.new()
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	a.surface_set_material(0, _paint)
	m.mesh = a
	return m
