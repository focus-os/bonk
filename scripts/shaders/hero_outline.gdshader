shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_opaque;
stencil_mode read, compare_not_equal, 1;

uniform vec3 outline_color : source_color = vec3(0.02, 0.02, 0.02);
uniform float outline_thickness = 0.020;

void vertex() {
	// Uses position-averaged smooth normals on the dedicated skinned outline mesh so hard
	// armor seams never split while Skeleton3D bone skinning transforms normals natively.
	vec3 n = NORMAL;
	float nlen = length(n);
	if (nlen > 0.0001) {
		n /= nlen;
	}
	VERTEX += n * outline_thickness;
}

void fragment() {
	ALBEDO = outline_color;
}
