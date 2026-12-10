shader_type spatial;
// Neon lattice: glowing grid lines over the part, open between them.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 color : source_color = vec4(0.25, 0.95, 1.0, 1.0);
uniform float energy = 2.5;
uniform float lines = 8.0;
uniform float width = 0.08;

void fragment() {
	vec2 g = abs(fract(UV * lines) - 0.5);
	float line = 1.0 - smoothstep(0.5 - width, 0.5, max(g.x, g.y));
	ALBEDO = color.rgb * energy * 0.5;
	ALPHA = clamp(line, 0.0, 1.0);
}
