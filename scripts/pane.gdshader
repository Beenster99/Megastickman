shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
// Glass and ice that can be seen through, with cracks that spread.

uniform vec3 tint : source_color = vec3(0.6, 0.9, 1.0);
uniform float body = 0.3;
uniform float hurt = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = abs(NORMAL.y) > 0.6 ? at.xz : vec2(at.x + at.z * 0.6, at.y);
	float shine = smoothstep(0.04, 0.0, abs(fract((p.x + p.y * 0.8) * 0.35) - 0.4) - 0.07);
	float a = body + shine * 0.22;
	vec3 c = mix(tint, vec3(1.0), shine * 0.6);
	if (hurt > 0.02) {
		vec2 i = floor(p * 1.6);
		vec2 f = fract(p * 1.6);
		float d1 = 9.0;
		float d2 = 9.0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(hash(i + g), hash(i + g + 31.7)) - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
		float crack = smoothstep(0.02 + hurt * 0.09, 0.0, d2 - d1);
		c = mix(c, vec3(1.0), crack);
		a = max(a, crack * 0.95);
	}
	ALBEDO = c;
	ALPHA = a;
}
