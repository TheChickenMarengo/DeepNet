shader_type spatial;
// Light beams, highway tubes and search cones: additive, fading toward the far end.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float energy = 1.0;
uniform float fade_axis = 1.0;   // 1: fade along UV.y, 0: no fade
void fragment() {
	float f = mix(1.0, 1.0 - UV.y, fade_axis);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = color.rgb * energy * f * (0.35 + edge);
}
