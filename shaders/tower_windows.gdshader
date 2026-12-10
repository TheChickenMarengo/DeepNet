shader_type spatial;
// Arcology towers: grimy dark faces with grids of lit windows, a few flickering.
varying vec3 wpos;
varying vec3 wnrm;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = abs(wnrm.x) > 0.5 ? wpos.zy : wpos.xy;
	vec2 cs = vec2(1.8, 2.6);
	vec2 cell = floor(p / cs);
	vec2 f = fract(p / cs);
	float win = step(0.18, f.x) * step(f.x, 0.78) * step(0.28, f.y) * step(f.y, 0.72);
	float h = hash(cell + floor(wpos.xz / 50.0) * 3.1);
	float lit = step(0.74, h);
	float flick = step(0.03, fract(h * 37.0 + TIME * (0.2 + h)));
	vec3 wc = mix(vec3(1.0, 0.58, 0.22), vec3(0.35, 0.9, 1.0), step(0.88, hash(cell * 1.7)));
	wc = mix(wc, vec3(0.6, 1.0, 0.4), step(0.96, hash(cell * 2.3)));
	float side = 1.0 - step(0.5, wnrm.y);
	ALBEDO = vec3(0.03, 0.028, 0.035) * (0.7 + 0.6 * hash(cell * 0.37));
	ROUGHNESS = 0.6;
	EMISSION = wc * win * lit * flick * side * 1.8;
}
