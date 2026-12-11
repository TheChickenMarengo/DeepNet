shader_type canvas_item;
// Distance blur and colour bleed over the 3D world (under the UI): far
// things go soft and their colours run sideways, like a screen filmed on a
// phone. How far each part of the screen is comes from `depth_map`, a small
// texture DistanceFX fills from rays every frame (works in every renderer,
// and keeps glows and signs, which a depth buffer would miss).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_map : filter_linear;
uniform float focus_near = 28.0;
uniform float focus_far = 220.0;
uniform float max_blur = 2.8;
uniform float bleed = 0.007;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float dist = texture(depth_map, SCREEN_UV).r;
	float k = smoothstep(focus_near, focus_far, dist) * strength;
	float lod = k * max_blur;
	vec3 col = textureLod(screen_tex, SCREEN_UV, lod).rgb;
	// A soft cross of samples so the blur isn't blocky at low mip levels.
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + lod * 1.5);
	col += textureLod(screen_tex, SCREEN_UV + vec2(px.x, 0.0), lod).rgb;
	col += textureLod(screen_tex, SCREEN_UV - vec2(px.x, 0.0), lod).rgb;
	col += textureLod(screen_tex, SCREEN_UV + vec2(0.0, px.y), lod).rgb;
	col += textureLod(screen_tex, SCREEN_UV - vec2(0.0, px.y), lod).rgb;
	col /= 5.0;
	// Bleed: colours run to the right, red furthest; brights smear more.
	float b = bleed * (0.35 + k);
	vec3 smear = vec3(textureLod(screen_tex, SCREEN_UV - vec2(b * 1.8, 0.0), lod + 0.6).r,
		textureLod(screen_tex, SCREEN_UV - vec2(b * 1.0, 0.0), lod + 0.6).g,
		textureLod(screen_tex, SCREEN_UV - vec2(b * 0.4, 0.0), lod + 0.6).b);
	float bright = dot(smear, vec3(0.3, 0.59, 0.11));
	col = mix(col, max(col, smear), clamp((0.25 + k * 0.5) * strength * (0.5 + bright), 0.0, 0.85));
	COLOR = vec4(col, 1.0);
}
