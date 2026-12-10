shader_type canvas_item;
// Full-screen psychedelic flood. Everything scales with `intensity` (0..1).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float hue_speed = 0.25;
uniform bool tint_only = false;

vec3 hue_shift(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h);
	return c * ca + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME;
	vec3 flood = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + uv.x * 0.6 + uv.y * 0.4 + t * hue_speed));
	if (tint_only) {
		vec3 base = texture(screen_tex, uv).rgb;
		COLOR = vec4(mix(base, base * 0.6 + flood * 0.6, intensity * 0.5), 1.0);
	} else {
		vec2 c = uv - 0.5;
		float edge = smoothstep(0.15, 0.75, length(c));
		vec2 warp = vec2(sin(uv.y * 18.0 + t * 1.7), cos(uv.x * 14.0 - t * 1.3)) * 0.012 * intensity * edge;
		float split = 0.006 * intensity;
		vec3 col;
		col.r = texture(screen_tex, uv + warp + vec2(split, 0.0)).r;
		col.g = texture(screen_tex, uv + warp).g;
		col.b = texture(screen_tex, uv + warp - vec2(split, 0.0)).b;
		col = hue_shift(col, intensity * 1.2 * sin(t * hue_speed * 2.0));
		col = mix(col, col * 0.55 + flood * 0.7, intensity * (0.25 + 0.45 * edge));
		COLOR = vec4(col, 1.0);
	}
}
