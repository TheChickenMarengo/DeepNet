shader_type spatial;
// The megacity beyond Meridian: distant tower silhouettes with lit windows,
// drawn through the fog (it would hide them) but blended toward the haze so
// they read as far away. Instance colour tints each tower's light.
render_mode unshaded, fog_disabled, cull_back;

uniform vec4 haze : source_color = vec4(0.12, 0.05, 0.12, 1.0);
uniform float haze_amount = 0.55;
uniform float window_density = 0.22;

varying vec3 wpos;
varying vec4 tint;
varying vec3 lpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR;
	lpos = VERTEX;     // the unit box, before the instance's scale
}

void fragment() {
	vec3 col = vec3(0.012, 0.012, 0.022);
	// Windows: a grid on the facade; some lit, some flicker.
	vec2 g = vec2(wpos.x + wpos.z, wpos.y) / vec2(7.0, 6.0);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float on = step(1.0 - window_density, hash(cell + tint.a * 91.0));
	float flick = step(0.985, hash(cell + floor(TIME * 0.5)));
	float pane = step(0.2, f.x) * step(f.x, 0.8) * step(0.25, f.y) * step(f.y, 0.7);
	col += pane * max(on, flick) * mix(vec3(1.0, 0.85, 0.6), tint.rgb, 0.6) * 0.9;
	// Light strips up the corners.
	float edge = step(0.46, abs(lpos.x)) * step(0.46, abs(lpos.z));
	col += edge * tint.rgb * 1.4;
	// Far things sink into the haze; the tops stay a little clearer.
	float sink = haze_amount * (1.0 - 0.4 * smoothstep(0.0, 700.0, wpos.y));
	ALBEDO = mix(col, haze.rgb, sink);
}
