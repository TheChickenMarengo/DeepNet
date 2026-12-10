shader_type spatial;
// Container data blocks: the instance colour, corrugated, with a faint glow
// and the odd blinking status light.
varying vec3 wpos;
varying vec3 lpos;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}
void fragment() {
	float ridge = 0.75 + 0.25 * step(0.5, fract(lpos.x * 2.0));
	ALBEDO = COLOR.rgb * ridge;
	ROUGHNESS = 0.55;
	METALLIC = 0.4;
	vec3 cell = floor(wpos / vec3(12.0, 2.6, 2.6));
	float blink = step(0.85, hash(cell)) * step(0.5, fract(TIME * 0.7 + hash(cell * 2.0)));
	float lamp = step(length(lpos.yz - vec2(0.9, 1.31)), 0.18);
	EMISSION = COLOR.rgb * 0.3 + vec3(0.3, 1.0, 0.8) * lamp * blink * 4.0;
}
