shader_type spatial;
render_mode cull_front, unshaded;
// Lightweight inverted-hull ink outline for billiard balls in stylized pixel mode.

uniform vec4 outline_color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
uniform float outline_thickness : hint_range(0.0005, 0.008) = 0.0018;

void vertex() {
	VERTEX += NORMAL * outline_thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
