class_name Toon
## Cached cartoon materials: soft two-tone shading plus an ink outline.

static var _cache := {}
static var _ink := {}

const INK := Color(0.07, 0.05, 0.12)


static func make(color: Color, outline := 0.03, glow := 0.0) -> StandardMaterial3D:
	var key := "%s/%.3f/%.2f" % [color.to_html(), outline, glow]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if outline > 0.0:
		m.next_pass = ink(outline)
	_cache[key] = m
	return m


static func ink(width: float) -> StandardMaterial3D:
	if not _ink.has(width):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = INK
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = width
		_ink[width] = o
	return _ink[width]
