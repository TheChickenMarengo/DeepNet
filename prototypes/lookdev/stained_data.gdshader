shader_type spatial;
// Stained glass made of data: coloured blocks in black leading, slowly re-sorting.
render_mode unshaded, cull_disabled;
uniform float energy = 2.2;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 g = UV * vec2(10.0, 16.0);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float t = floor(TIME * 0.7 + hash(cell) * 6.0);
	float h = hash(cell + t * 0.37);
	vec3 c = h < 0.3 ? vec3(1.0, 0.7, 0.2) : h < 0.55 ? vec3(0.2, 0.85, 1.0) : h < 0.75 ? vec3(1.0, 0.25, 0.6) : h < 0.9 ? vec3(0.45, 0.2, 1.0) : vec3(0.3, 1.0, 0.45);
	float lead = step(0.08, f.x) * step(f.x, 0.92) * step(0.06, f.y) * step(f.y, 0.94);
	float glyph = step(0.5, hash(floor(f * 4.0) + cell * 7.0 + t));
	float arch = step(length(vec2((UV.x - 0.5) * 1.6, max(UV.y - 0.25, 0.0) * 0.0)), 1.0);
	ALBEDO = c * lead * (0.65 + 0.35 * glyph) * energy;
}
