shader_type spatial;
// Vector punk: faceted dark body, glowing edges, glitch scan bands.
uniform vec4 edge_color : source_color = vec4(0.36, 1.0, 0.45, 1.0);
uniform vec4 band_color : source_color = vec4(1.0, 0.18, 0.35, 1.0);
uniform float energy = 2.5;
uniform float bands = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));   // flat facets
	float facet = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 2.0);
	float band = smoothstep(0.92, 1.0, fract(wpos.y * 2.5 - TIME * 0.8));
	ALBEDO = vec3(0.02, 0.04, 0.03);
	NORMAL = n;
	ROUGHNESS = 0.35;
	EMISSION = edge_color.rgb * facet * energy + band_color.rgb * band * bands * energy * 0.8;
}
