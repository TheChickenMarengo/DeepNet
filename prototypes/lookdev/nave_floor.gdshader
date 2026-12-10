shader_type spatial;
// Polished black floor with gold inlay lines and worn patches.
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(wpos.xz / 3.5) - 0.5);
	float inlay = smoothstep(0.482, 0.495, max(g.x, g.y));
	float wear = noise(wpos.xz * 0.4);
	ALBEDO = vec3(0.02, 0.018, 0.025);
	ROUGHNESS = mix(0.06, 0.45, wear);
	METALLIC = 0.6;
	EMISSION = vec3(1.0, 0.7, 0.25) * inlay * (0.3 + 0.7 * wear) * 0.7;
}
