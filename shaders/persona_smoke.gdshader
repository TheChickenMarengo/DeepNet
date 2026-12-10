shader_type spatial;
// Drifting smoke: procedural noise (no textures), soft edges.
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.25, 0.95, 1.0, 1.0);
uniform float energy = 2.5;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;   // object space, so the smoke doesn't swim as the camera moves
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
				   mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				   mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 p = local_pos * 6.0 + vec3(0.0, -TIME * 0.8, TIME * 0.3);
	float n = noise(p) * 0.6 + noise(p * 2.3) * 0.4;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color.rgb * energy * 0.4 * (0.6 + n);
	ALPHA = clamp(n * 0.8 + rim * 0.3, 0.0, 0.9);
}
