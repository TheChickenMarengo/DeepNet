shader_type spatial;
// Sterile hospital tiles: pale grey-green squares, darker grout, scuffs and
// the odd cracked tile. Walls get a coloured stripe at hand height.
varying vec3 wpos;
varying vec3 wnrm;
uniform vec3 stripe = vec3(1.0, 0.3, 0.6);
uniform float tile = 0.6;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = abs(wnrm.y) > 0.5 ? wpos.xz : (abs(wnrm.x) > 0.5 ? wpos.zy : wpos.xy);
	vec2 cell = floor(p / tile);
	vec2 g = abs(fract(p / tile) - 0.5);
	float grout = smoothstep(0.46, 0.49, max(g.x, g.y));
	float h = hash(cell);
	vec3 base = mix(vec3(0.78, 0.83, 0.82), vec3(0.62, 0.68, 0.67), h * 0.5);
	base *= 1.0 - 0.25 * step(0.97, h);
	base = mix(base, vec3(0.25, 0.28, 0.28), grout);
	float wall = 1.0 - step(0.5, abs(wnrm.y));
	float band = wall * step(abs(mod(wpos.y, 8.0) - 1.1), 0.08);   // a stripe 1.1 m up (floors sit on 8 m steps)
	ALBEDO = mix(base, stripe, band);
	ROUGHNESS = mix(0.15, 0.6, h);
	EMISSION = stripe * band * 0.8;
}
