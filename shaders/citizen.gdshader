shader_type spatial;
// A citizen's suit: dark, with light in their own colour catching the edges
// and thin bands across it. Cheap enough for a crowd, web included.
uniform vec4 color : source_color = vec4(0.4, 0.9, 1.0, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	ALBEDO = vec3(0.05, 0.05, 0.07);
	ROUGHNESS = 0.4;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float band = step(0.94, fract(lp.y * 3.4)) * 0.4;
	EMISSION = color.rgb * (0.06 + rim * 1.8 + band);
}
