shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_opaque;

uniform vec3 outline_color : source_color = vec3(0.02, 0.02, 0.02);
uniform float outline_thickness = 0.016;

void vertex() {
	VERTEX += NORMAL * outline_thickness;
}

void fragment() {
	ALBEDO = outline_color;
}
