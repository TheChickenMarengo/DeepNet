shader_type spatial;
// IC skin: dark glassy armour with light catching the edges and veins of
// light crawling over it. Bodies can breathe (a slow lumpy swell) and limbs
// can sway (UV.y runs root 0 -> tip 1 along a tube). `flare` brightens it
// when the IC notices you; `flash_color` whites it out when hit.

uniform vec4 body : source_color = vec4(0.03, 0.03, 0.045, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.3, 0.3, 1.0);
uniform vec4 vein : source_color = vec4(1.0, 0.3, 0.3, 1.0);
uniform float rim_power = 2.6;
uniform float rim_energy = 2.0;
uniform float vein_amount = 0.6;
uniform float vein_scale = 5.0;
uniform float breathe = 0.0;
uniform float sway = 0.0;
uniform float sway_freq = 1.5;
uniform float seed = 0.0;
uniform float flare = 0.0;
uniform vec4 flash_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float metal = 0.7;
uniform float rough = 0.22;

varying vec3 lp;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				   mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				   mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	float t = UV.y;
	VERTEX.x += sin(TIME * sway_freq + t * 4.0 + seed) * sway * t * t;
	VERTEX.z += cos(TIME * sway_freq * 0.8 + t * 3.3 + seed * 1.7) * sway * t * t;
	float n = noise(VERTEX * 3.0 + vec3(0.0, TIME * 0.6, seed));
	VERTEX += NORMAL * (n - 0.5) * breathe;
	lp = VERTEX;
}

void fragment() {
	ALBEDO = body.rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	// Veins: thin ridges of noise that drift and pulse.
	float n = noise(lp * vein_scale + vec3(0.0, TIME * 0.35, seed));
	float v = pow(1.0 - abs(n * 2.0 - 1.0), 10.0);
	float n2 = noise(lp * vein_scale * 2.3 - vec3(TIME * 0.2, 0.0, seed));
	v += 0.5 * pow(1.0 - abs(n2 * 2.0 - 1.0), 14.0);
	v *= vein_amount * (0.65 + 0.35 * sin(TIME * 2.2 + seed + lp.y * 3.0));
	float boost = 1.0 + flare;
	EMISSION = rim.rgb * fr * rim_energy * boost + vein.rgb * v * 3.0 * boost + flash_color.rgb * flash_color.a * 4.0;
}
