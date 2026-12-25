shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// Every kind of ground in the game, worked out from the position on the block.

uniform int kind = 0;
uniform vec3 base : source_color = vec3(0.4);
uniform vec3 dark : source_color = vec3(0.2);
uniform vec3 top : source_color = vec3(0.7);
uniform vec3 lamp : source_color = vec3(1.0, 0.8, 0.4);
uniform vec2 size = vec2(4.0, 1.0);
uniform float cap = 0.25;
uniform float hurt = 0.0;
uniform float roll = 0.0;
uniform float seed = 0.0;

varying vec3 at;
varying vec3 norm;

void vertex() {
	at = VERTEX;
	norm = NORMAL;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed * 0.137);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.15;
}

// Distance to the nearest edge between cells, and which cell this is.
vec3 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(hash(i + g), hash(i + g + 31.7)) - f);
			if (d < a) { b = a; a = d; id = i + g; }
			else if (d < b) { b = d; }
		}
	}
	return vec3(b - a, id);
}

void fragment() {
	bool lid = norm.y > 0.5;
	bool side = abs(norm.x) > 0.5;
	vec2 p = lid || norm.y < -0.5 ? at.xz : (side ? at.zy : at.xy);
	float down = size.y * 0.5 - at.y;
	vec3 c = base;
	vec3 e = vec3(0.0);
	float grain = fbm(p * 1.7);
	if (kind == 0) {
		// A tower block with some of its lights on.
		c = mix(base, dark, 0.25 * grain);
		vec2 q = vec2(p.x / 1.25, (down - 1.1) / 1.7);
		vec2 f = fract(q);
		vec2 i = floor(q);
		if (down > 1.1 && f.x > 0.2 && f.x < 0.8 && f.y > 0.18 && f.y < 0.8) {
			float on = step(0.62, hash(i));
			vec3 pane = mix(dark * 0.8, lamp, on);
			pane *= 0.8 + 0.4 * f.y;
			if (abs(f.x - 0.5) < 0.03 || abs(f.y - 0.45) < 0.025) { pane = dark; on = 0.0; }
			c = pane;
			e = lamp * on * 0.55;
		} else if (down > 1.1 && f.y >= 0.8 && f.y < 0.86) {
			c = base * 1.35;
		}
		if (down > 0.62 && down < 0.78) c = dark;
	} else if (kind == 1) {
		// Brick.
		float row = floor(p.y / 0.34);
		vec2 q = vec2(p.x / 0.8 + 0.5 * mod(row, 2.0), p.y / 0.34);
		vec2 f = fract(q);
		c = base * (0.8 + 0.4 * hash(floor(q)));
		if (f.x < 0.06 || f.y < 0.12) c = dark;
	} else if (kind == 2) {
		// Steel plates with rivets.
		vec2 q = p / vec2(1.6, max(0.8, min(size.y, 1.6)));
		vec2 f = fract(q);
		c = base * (0.88 + 0.2 * hash(floor(q)) + 0.12 * noise(vec2(p.x * 9.0, p.y * 0.7)));
		vec2 m = abs(f - 0.5);
		if (max(m.x, m.y) > 0.475) c = dark;
		vec2 r = (vec2(0.42) - m) * vec2(1.6, max(0.8, min(size.y, 1.6)));
		if (length(r) < 0.05) c = base * 1.5;
	} else if (kind == 3) {
		// Boards.
		float n = floor(p.x / 0.62);
		vec2 q = lid || size.y > 1.0 ? vec2(p.y, p.x) : p;
		if (size.y > 1.0 || lid) {
			c = base * (0.78 + 0.4 * hash(vec2(n, 3.0)));
			c *= 0.85 + 0.25 * noise(vec2(p.x * 9.0, p.y * 1.3 + n * 5.0));
			if (fract(p.x / 0.62) < 0.07) c = dark;
		} else {
			float k = floor(p.x / 2.1);
			c = base * (0.82 + 0.3 * hash(vec2(k, 9.0))) * (0.85 + 0.25 * noise(vec2(p.x * 1.2, p.y * 22.0)));
			float f = fract(p.x / 2.1) * 2.1;
			if (f < 0.05) c = dark;
			if (length(vec2(abs(f - 1.05) - 0.88, p.y)) < 0.05) c = dark;
		}
	} else if (kind == 4 || kind == 11) {
		// Rock. The hot kind glows in the cracks, the other lies in layers.
		vec3 v = cells(p * vec2(0.75, 1.0) + grain * 0.35);
		c = mix(dark, base, 0.55 + 0.6 * (hash(v.yz) - 0.3)) * (0.75 + 0.5 * grain);
		if (kind == 4) {
			float seam = smoothstep(0.09, 0.0, v.x) * smoothstep(0.5, 2.4, down);
			e = lamp * seam * (1.0 + 0.4 * sin(TIME * 1.8 + p.x)) * 1.3;
			c = mix(c, dark * 0.6, smoothstep(0.1, 0.02, v.x));
		} else {
			float layer = fract(p.y * 0.55 + fbm(vec2(p.x * 0.4, p.y)) * 0.6);
			c *= mix(0.78, 1.18, smoothstep(0.2, 0.6, layer));
			c = mix(c, dark, smoothstep(0.04, 0.0, v.x) * 0.6);
		}
	} else if (kind == 5) {
		// Ice: clear streaks and pale facets.
		vec3 v = cells(p * 0.6 + vec2(p.y * 0.4, 0.0));
		c = mix(base, top, 0.35 * hash(v.yz) + 0.25 * smoothstep(0.55, 0.75, noise(vec2(p.x * 1.5 - p.y * 1.2, p.y * 0.3))));
		c = mix(c, top, smoothstep(0.05, 0.0, v.x) * 0.55);
		c = mix(c, dark, clamp(down * 0.09, 0.0, 0.6));
	} else if (kind == 6) {
		// Puffy stripes, like something you could bounce on.
		float s = p.x / 1.5;
		float f = fract(s) - 0.5;
		c = mod(floor(s), 2.0) < 0.5 ? base : dark;
		c *= 0.72 + 0.5 * sqrt(max(0.0, 1.0 - f * f * 3.6));
		if (f < -0.2 && f > -0.28) c = mix(c, vec3(1.0), 0.35);
	} else if (kind == 7) {
		// Moon dust and little craters.
		c = mix(dark, base, 0.5 + 0.6 * grain);
		vec2 i = floor(p * 0.8);
		vec2 f = fract(p * 0.8) - 0.5 - 0.35 * (vec2(hash(i), hash(i + 5.0)) - 0.5);
		float r = 0.12 + 0.2 * hash(i + 9.0);
		float d = length(f);
		if (d < r) c *= 0.72 + 0.25 * smoothstep(-r, r, f.y * -1.0);
		else if (d < r * 1.25) c *= 1.18;
	} else if (kind == 9) {
		// A conveyor belt: ribs that run, over rollers that turn.
		if (lid || down < 0.3) {
			float f = fract((p.x - roll) / 0.7);
			c = f < 0.16 ? base * 1.7 : base * 0.75;
		} else {
			float x = fract(p.x / 1.5) - 0.5;
			vec2 q = vec2(x * 1.5, down - 0.72);
			c = dark;
			float d = length(q);
			if (d < 0.34) c = base * 1.4;
			if (d < 0.34 && d > 0.26) c = base * 0.6;
			float a = atan(q.y, q.x) - roll * 3.0;
			if (d < 0.27 && abs(sin(a * 1.5)) < 0.22) c = dark;
			if (down > 1.25) {
				vec2 s = p / vec2(2.0, 1.4);
				vec2 g = abs(fract(s) - 0.5);
				c = mix(dark, base, 0.55) * (0.85 + 0.25 * noise(vec2(p.x * 8.0, p.y)));
				if (max(g.x, g.y) > 0.475) c = dark * 0.7;
			}
			if (down > 1.12 && down < 1.32) c = fract((p.x + p.y) * 0.9) < 0.5 ? top : dark * 0.5;
		}
	} else if (kind == 12) {
		// Warning stripes on steel.
		c = fract((p.x + p.y) * 0.8) < 0.5 ? top : dark;
		c *= 0.9 + 0.2 * noise(p * 6.0);
	}
	if (kind == 13) {
		// Gingerbread, with sweets pressed into it.
		c = base * (0.86 + 0.3 * grain);
		vec2 f = vec2(fract(p.x / 0.7) - 0.5, (down - 0.27) / 0.7);
		float n = floor(p.x / 0.7);
		if (length(f) < 0.13) c = 0.55 + 0.45 * cos(6.283 * (hash(vec2(n, 2.0)) + vec3(0.0, 0.33, 0.67)));
	}
	if (kind != 9 && kind != 12) {
		// Whatever lies on top: snow, grass, tar, dust. It hangs over unevenly.
		float edge = cap * (0.65 + 0.7 * noise(vec2(p.x * 1.9, 1.0)));
		if (kind == 0 || kind == 2 || kind == 3 || kind == 6 || side) edge = cap;
		if (lid || down < edge) {
			c = top * (0.9 + 0.2 * noise(p * 3.0));
			e *= 0.0;
		} else if (down < edge + 0.09) {
			c *= 0.6;
		}
	}
	if (lid) c *= 0.74;
	if (!lid && size.y > 1.5) c *= 1.0 - 0.45 * smoothstep(0.5, size.y, down);
	if (hurt > 0.02) {
		vec3 v = cells(p * 1.5 + noise(p * 3.0) * 0.5);
		float w = hurt * 0.16;
		float crack = smoothstep(w, w * 0.5, v.x) * step(hash(v.yz), 0.35 + hurt);
		c = mix(c, vec3(0.05, 0.04, 0.06), crack * 0.85);
		c *= 1.0 - hurt * 0.2;
	}
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = 0.9;
}
