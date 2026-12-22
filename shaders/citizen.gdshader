shader_type spatial;
// A citizen's suit: dark, with light in their own colour catching the edges
// and thin bands across it. Unlit (the suit is nearly black, so the city's
// lights would cost a pass each for nothing you'd see): cheap enough for a
// crowd, web included.
render_mode unshaded;
uniform vec4 color : source_color = vec4(0.4, 0.9, 1.0, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float band = step(0.94, fract(lp.y * 3.4)) * 0.4;
	ALBEDO = vec3(0.012, 0.012, 0.018) + color.rgb * (0.06 + rim * 1.8 + band);
}
