shader_type spatial;
// Street ghost: dark matte bodysuit with flowing circuit traces and a cold rim.
uniform vec4 trace_color : source_color = vec4(0.2, 0.95, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.25, 0.7, 1.0);
uniform vec4 base_color : source_color = vec4(0.06, 0.065, 0.09, 1.0);
uniform float energy = 5.0;
uniform float density = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

void fragment() {
	vec2 g = UV * vec2(12.0, 24.0) * density;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float h = hash(cell);
	// Each cell draws a horizontal or vertical trace, or nothing.
	float line = 0.0;
	if (h < 0.35) { line = 1.0 - smoothstep(0.05, 0.13, abs(f.y - 0.5)); }
	else if (h < 0.6) { line = 1.0 - smoothstep(0.05, 0.13, abs(f.x - 0.5)); }
	float node = (h > 0.92) ? 1.0 - smoothstep(0.12, 0.2, length(f - 0.5)) : 0.0;
	float flow = 0.55 + 0.45 * sin(TIME * 3.0 - UV.y * 40.0 + h * 6.0);
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.55;
	METALLIC = 0.25;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = trace_color.rgb * max(line, node) * energy * flow + rim_color.rgb * rim * 1.6;
}
