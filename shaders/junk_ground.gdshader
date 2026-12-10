shader_type spatial;
// Junkyard ground: packed rusty dirt, oil stains, scattered bolts glinting.
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = noise(wpos.xz * 0.35) * 0.6 + noise(wpos.xz * 1.7) * 0.4;
	vec3 dirt = mix(vec3(0.16, 0.08, 0.04), vec3(0.28, 0.14, 0.06), n);
	float oil = smoothstep(0.62, 0.7, noise(wpos.xz * 0.12 + 7.0));
	dirt = mix(dirt, vec3(0.02, 0.02, 0.025), oil);
	float bolt = step(0.995, hash(floor(wpos.xz * 3.0)));
	ALBEDO = dirt;
	ROUGHNESS = mix(0.9, 0.15, oil);
	METALLIC = oil * 0.6;
	EMISSION = vec3(1.0, 0.6, 0.25) * bolt * 0.6;
}
