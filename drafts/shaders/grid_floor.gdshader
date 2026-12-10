shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Infinite neon wireframe floor that fades with distance.
uniform vec4 line_color : source_color = vec4(0.12, 0.85, 1.0, 1.0);
uniform float cell = 4.0;
uniform float line_width = 0.04;
uniform float fade_distance = 140.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = abs(fract(world_pos.xz / cell - 0.5) - 0.5) / fwidth(world_pos.xz / cell);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float dist = length(world_pos.xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(fade_distance * 0.3, fade_distance, dist);
	ALBEDO = line_color.rgb;
	ALPHA = line * fade * line_color.a;
}
