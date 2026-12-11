shader_type spatial;
// A volumetric-looking light shaft: brightest at the source, fading along
// its length and towards its edges, with slow drifting streaks through it
// like dust caught in the light.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float energy = 0.35;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);                  // 0 at the source (top of the cone)
	float fade = pow(1.0 - along, 1.6);
	float facing = pow(abs(dot(NORMAL, VIEW)), 1.4);     // thicker through the middle of the shaft
	float drift = 0.75 + 0.25 * sin(local.y * 0.35 - TIME * 1.2 + sin(local.x * 0.5 + TIME * 0.4) * 2.0);
	ALBEDO = color.rgb * energy * fade * facing * drift;
}
