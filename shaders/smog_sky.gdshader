shader_type sky;
// The DeepNet's night: a dark top, a hazy horizon tinted by the district
// you're in, a field of data "stars" (packets) drifting and twinkling, slow
// ribbons of data streaming across the sky, the striped hazy moon, and the
// High Stack's gold glow lighting the smog above the Core.
uniform vec3 top_color = vec3(0.008, 0.006, 0.02);
uniform vec3 horizon_color = vec3(0.3, 0.1, 0.06);
uniform vec3 smog_color = vec3(0.14, 0.05, 0.1);
uniform vec3 tint = vec3(0.3, 0.1, 0.06);           // the district's haze colour
uniform vec3 stack_dir = vec3(0.0, 0.6, -0.8);       // towards the High Stack
uniform float stack_glow = 1.0;
uniform float stars = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	float y = EYEDIR.y;
	vec3 hz = mix(horizon_color, tint, 0.6);
	vec3 c = mix(hz, top_color, smoothstep(-0.05, 0.4, y));
	float az = atan(EYEDIR.x, EYEDIR.z);
	float band = smoothstep(0.0, 0.06, y) * (1.0 - smoothstep(0.06, 0.28, y));
	float n = noise(vec2(az * 6.0 + TIME * 0.01, y * 30.0));
	c = mix(c, mix(smog_color, tint, 0.4), band * (0.4 + 0.5 * n));
	// Data stars: tiny square packets on a grid, drifting slowly, twinkling.
	vec2 sp = vec2(az * 60.0 + TIME * 0.05, y * 60.0);
	vec2 cell = floor(sp);
	float h = hash(cell);
	vec2 f = fract(sp) - 0.5;
	float star = step(0.965, h) * step(max(abs(f.x), abs(f.y)), 0.06 + 0.04 * h);
	float twinkle = 0.5 + 0.5 * sin(TIME * (1.0 + h * 4.0) + h * 30.0);
	c += vec3(0.5, 0.9, 1.0) * star * twinkle * smoothstep(0.05, 0.3, y) * stars * 0.9;
	// Ribbons of data streaming across the sky.
	float rib = sin(az * 3.0 + y * 9.0 + TIME * 0.06) * 0.5 + 0.5;
	float streak = smoothstep(0.985, 1.0, rib) * smoothstep(0.15, 0.4, y) * (1.0 - smoothstep(0.6, 0.9, y));
	float flow = 0.5 + 0.5 * sin(az * 40.0 - TIME * 1.5);
	c += vec3(0.3, 1.0, 0.6) * streak * flow * 0.12 * stars;
	// The moon.
	vec3 md = normalize(vec3(0.35, 0.16, -1.0));
	float d = dot(EYEDIR, md);
	float disk = smoothstep(0.9955, 0.9965, d);
	float stripes = step(0.45, fract((EYEDIR.y - md.y) * 160.0));
	c += vec3(1.0, 0.5, 0.25) * disk * mix(0.35, 1.2, stripes);
	c += vec3(1.0, 0.4, 0.18) * pow(max(d, 0.0), 80.0) * 0.35;
	// The High Stack lights the smog gold from below.
	float s = max(dot(EYEDIR, normalize(stack_dir)), 0.0);
	c += vec3(1.0, 0.75, 0.3) * (pow(s, 12.0) * 0.25 + pow(s, 60.0) * 0.35) * stack_glow;
	COLOR = c;
}
