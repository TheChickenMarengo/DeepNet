shader_type spatial;
// Inverted-hull outline: drawn as a second pass, pushed out along normals.
render_mode unshaded, cull_front;
uniform vec4 color : source_color = vec4(0.36, 1.0, 0.45, 1.0);
uniform float width = 0.012;
uniform float energy = 2.0;
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = color.rgb * energy; }
