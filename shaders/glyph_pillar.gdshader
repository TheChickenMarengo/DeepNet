shader_type spatial;
// Stone pillar with a scrolling band of gold hex glyphs.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 g = vec2(UV.x * 24.0, UV.y * 60.0 + TIME * 3.0);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float on = step(0.45, hash(cell)) * step(0.15, f.x) * step(f.x, 0.85) * step(0.2, f.y) * step(f.y, 0.8);
	float bit = step(0.5, hash(floor(f * 3.0) + cell * 3.3));
	float band = step(0.3, UV.y) * step(UV.y, 0.85);
	float grime = hash(floor(UV * vec2(40.0, 120.0)));
	ALBEDO = vec3(0.05, 0.045, 0.06) * (0.7 + 0.5 * grime);
	ROUGHNESS = 0.7;
	EMISSION = vec3(1.0, 0.72, 0.28) * on * bit * band * 2.2;
}
