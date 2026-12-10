shader_type spatial;
// Wet, dirty grid floor: faint cyan lines that die into the fog, puddles that shine.
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(wpos.xz / 10.0) - 0.5);
	float line = smoothstep(0.468, 0.494, max(g.x, g.y));
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float dirt = noise(wpos.xz * 0.08) * 0.6 + noise(wpos.xz * 0.5) * 0.4;
	float puddle = smoothstep(0.58, 0.68, noise(wpos.xz * 0.03 + 7.0));
	ALBEDO = vec3(0.025, 0.022, 0.03) * (0.6 + dirt);
	ROUGHNESS = mix(0.75, 0.04, puddle);
	METALLIC = 0.5 * puddle;
	SPECULAR = mix(0.3, 0.9, puddle);
	EMISSION = vec3(0.1, 0.75, 1.0) * line * (0.3 + 0.7 * dirt) * 2.0 * exp(-dist * 0.004);
}
