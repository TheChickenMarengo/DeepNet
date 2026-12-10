shader_type spatial;
// Sprawl blocks: grimy walls, irregular lit windows (warm, pink, cyan),
// and glowing shopfronts along the street.
varying vec3 wpos;
varying vec3 wnrm;
uniform vec3 accent = vec3(1.0, 0.31, 0.7);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float side = 1.0 - step(0.5, abs(wnrm.y));
	vec2 p = abs(wnrm.x) > 0.5 ? wpos.zy : wpos.xy;
	vec2 cs = vec2(2.6, 3.0);
	vec2 cell = floor(p / cs);
	vec2 f = fract(p / cs);
	float h = hash(cell + floor(wpos.xz / 30.0) * 7.3);
	float win = step(0.15, f.x) * step(f.x, 0.85 - 0.3 * hash(cell * 3.1)) * step(0.3, f.y) * step(f.y, 0.75);
	float lit = step(0.5, h) * step(3.2, wpos.y);
	float flick = step(0.04, fract(h * 53.0 + TIME * (0.15 + h * 0.5)));
	vec3 wc = mix(vec3(1.0, 0.55, 0.2), accent, step(0.7, hash(cell * 1.3)));
	wc = mix(wc, vec3(0.3, 0.9, 1.0), step(0.9, hash(cell * 2.9)));
	// Shopfronts: a lit band at street level, broken into stalls.
	float stall = floor(p.x / 4.0);
	float shop = step(0.4, wpos.y) * step(wpos.y, 2.8) * step(0.2, fract(p.x / 4.0)) * step(0.35, hash(vec2(stall, floor(wpos.z / 40.0) + floor(wpos.x / 40.0))));
	vec3 sc = mix(vec3(1.0, 0.75, 0.4), accent, hash(vec2(stall, 3.0)));
	float grime = 0.6 + 0.6 * hash(floor(wpos.xy * 0.7) + floor(wpos.zy * 0.7));
	ALBEDO = vec3(0.045, 0.035, 0.045) * grime;
	ROUGHNESS = 0.8;
	EMISSION = side * (wc * win * lit * flick * 1.6 + sc * shop * 1.4);
}
