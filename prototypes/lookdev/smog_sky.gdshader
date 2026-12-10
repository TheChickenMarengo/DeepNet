shader_type sky;
// Smog-lit night: dark top, sodium-orange haze at the horizon, a striped hazy moon.
uniform vec3 top_color = vec3(0.008, 0.006, 0.02);
uniform vec3 horizon_color = vec3(0.3, 0.1, 0.06);
uniform vec3 smog_color = vec3(0.14, 0.05, 0.1);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(horizon_color, top_color, smoothstep(-0.05, 0.4, y));
	float band = smoothstep(0.0, 0.06, y) * (1.0 - smoothstep(0.06, 0.28, y));
	float n = noise(vec2(atan(EYEDIR.x, EYEDIR.z) * 6.0 + TIME * 0.01, y * 30.0));
	c = mix(c, smog_color, band * (0.4 + 0.5 * n));
	vec3 md = normalize(vec3(0.35, 0.16, -1.0));
	float d = dot(EYEDIR, md);
	float disk = smoothstep(0.9955, 0.9965, d);
	float stripes = step(0.45, fract((EYEDIR.y - md.y) * 160.0));
	c += vec3(1.0, 0.5, 0.25) * disk * mix(0.35, 1.2, stripes);
	c += vec3(1.0, 0.4, 0.18) * pow(max(d, 0.0), 80.0) * 0.35;
	COLOR = c;
}
