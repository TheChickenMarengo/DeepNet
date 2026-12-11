shader_type canvas_item;
// The "90s screen": low resolution, ordered dither, scanlines, colour fringe,
// grain, vignette and a slight CRT curve. A full-screen ColorRect on top.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float pixel_size = 2.5;
uniform float levels = 28.0;
uniform float scan = 0.28;
uniform float aberration = 1.2;
uniform float grain = 0.05;
uniform float curve = 0.06;
uniform float desaturate = 0.0;
uniform float impact = 0.0;   // impact frame: inverts the picture for a frame or two
// "Filmed on a phone": moiré bands that drift, a fine slanted line pattern
// and the screen's RGB subpixels showing through.
uniform float moire = 0.07;
uniform float subpixel = 0.1;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0;
}

void fragment() {
	vec2 c = SCREEN_UV * 2.0 - 1.0;
	c *= 1.0 + curve * dot(c, c) * strength;
	vec2 uv = c * 0.5 + 0.5;
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float ps = mix(1.0, pixel_size, strength);
	vec2 cell = floor(uv * res / ps);
	vec2 puv = (cell + 0.5) * ps / res;
	float a = aberration * strength * ps / res.x;
	vec3 col = vec3(texture(screen_tex, puv + vec2(a, 0.0)).r,
					texture(screen_tex, puv).g,
					texture(screen_tex, puv - vec2(a, 0.0)).b);
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(lum) * vec3(0.9, 0.95, 1.05), desaturate);
	col = mix(col, vec3(1.0) - vec3(lum) * vec3(1.0, 0.96, 0.9), impact);
	float d = bayer4(cell) - 0.5;
	vec3 q = floor(col * levels + 0.5 + d) / levels;
	col = mix(col, q, strength);
	vec2 fc = uv * res;
	float beat = sin(dot(fc, vec2(0.031, 0.042)) + TIME * 0.35) * sin(dot(fc, vec2(-0.017, 0.029)) - TIME * 0.2);
	float fine = 0.5 + 0.5 * sin(dot(fc, vec2(0.55, 1.62)));
	col *= 1.0 - moire * strength * (0.6 * (0.5 + 0.5 * beat) + 0.4 * fine);
	float sub = mod(fc.x, 3.0);
	vec3 mask = sub < 1.0 ? vec3(1.0, 0.75, 0.75) : (sub < 2.0 ? vec3(0.75, 1.0, 0.75) : vec3(0.75, 0.75, 1.0));
	col *= mix(vec3(1.0), mask, subpixel * strength);
	float sl = 0.5 + 0.5 * cos(uv.y * res.y * 3.14159 / ps);
	col *= 1.0 - scan * strength * (1.0 - sl);
	float n = fract(sin(dot(cell + floor(TIME * 24.0) * 7.0, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain * strength;
	col *= 1.0 - 0.45 * strength * smoothstep(0.4, 1.6, dot(c, c));
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { col = vec3(0.0); }
	COLOR = vec4(col, 1.0);
}
