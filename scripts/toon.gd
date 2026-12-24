class_name Toon
## Cached cartoon materials: soft two-tone shading .

static var _cache := {}


static func make(color: Color, _outline := 0.03, glow := 0.0) -> StandardMaterial3D:
	var key := "%s/%.2f" % [color.to_html(), glow]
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
	_cache[key] = m
	return m

