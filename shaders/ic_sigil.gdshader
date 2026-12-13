shader_type spatial;
// A rotating rune circle drawn on a flat quad: concentric rings, tick marks,
// a band of glyph blocks turning the other way, a star of chords and a hot
// centre. Cheap detail for halos, crowns and the floor beneath an IC.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.75, 0.3, 1.0);
uniform float energy = 2.0;
uniform float spin = 0.25;
uniform float spokes = 12.0;
uniform float points = 7.0;
uniform float seed = 0.0;
uniform float flare = 0.0;

float hash1(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

float line(float d, float w) {
	return 1.0 - smoothstep(0.0, w, abs(d));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float a1 = a + TIME * spin;
	float a2 = a - TIME * spin * 1.6;
	float c = 0.0;
	// Rings.
	c += line(r - 0.97, 0.012) + line(r - 0.9, 0.006) + line(r - 0.62, 0.008) + line(r - 0.44, 0.006) + line(r - 0.2, 0.01);
	// Tick marks between the outer rings.
	float tick = step(0.86, fract(a1 / 6.28318 * spokes * 4.0)) * step(0.9, r) * step(r, 0.97);
	c += tick * 0.9;
	// Glyph blocks, counter-rotating.
	float seg = floor(a2 / 6.28318 * 40.0);
	float on = step(0.45, hash1(seg));
	float band = step(0.66, r) * step(r, 0.84);
	float inner = step(0.2, fract(a2 / 6.28318 * 40.0)) * step(fract(a2 / 6.28318 * 40.0), 0.8);
	float rows = step(0.3, fract(r * 22.0));
	c += on * band * inner * rows * 0.8;
	// A star of chords inside.
	float k = 3.14159 / points;
	float sa = mod(a1 + k, 2.0 * k) - k;
	float star = cos(k) / cos(sa) * 0.62;
	c += line(r - star, 0.01) * step(r, 0.62);
	// Spokes.
	float sp = abs(fract(a1 / 6.28318 * spokes) - 0.5);
	c += line(sp, 0.012) * step(0.2, r) * step(r, 0.44) * 0.8;
	// Hot centre.
	c += smoothstep(0.18, 0.0, r) * 1.5;
	float pulse = 0.8 + 0.2 * sin(TIME * 3.0 + seed);
	ALBEDO = color.rgb * c * energy * pulse * (1.0 + flare);
}
