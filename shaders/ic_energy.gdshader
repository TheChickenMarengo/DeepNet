shader_type spatial;
// IC energy: tendrils, blade edges and auras made of light. Additive, bright
// at the edges, with bands that flow along the length (UV.y root 0 -> tip 1)
// and the same sway as the skin so limbs of light ripple.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.3, 1.0);
uniform float energy = 2.0;
uniform float flow = 1.0;
uniform float sway = 0.0;
uniform float sway_freq = 1.5;
uniform float seed = 0.0;
uniform float flare = 0.0;
uniform float tip_fade = 0.6;

void vertex() {
	float t = UV.y;
	VERTEX.x += sin(TIME * sway_freq + t * 4.0 + seed) * sway * t * t;
	VERTEX.z += cos(TIME * sway_freq * 0.8 + t * 3.3 + seed * 1.7) * sway * t * t;
}

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.4);
	float bands = 0.5 + 0.5 * sin(UV.y * 28.0 - TIME * 6.0 * flow + seed * 3.0);
	float fade = 1.0 - tip_fade * UV.y;
	ALBEDO = color.rgb * energy * (0.25 + edge) * (0.45 + 0.55 * bands) * fade * (1.0 + flare);
}
