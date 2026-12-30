shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

varying flat int v_mode;
varying float v_fade;
varying float v_ndotv;

void vertex() {
	v_mode = clamp(int(floor(INSTANCE_CUSTOM.r + 0.5)), 0, 2);
	v_fade = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
}

void fragment() {
	float c_alpha = clamp(v_fade * COLOR.a, 0.0, 1.0);
	float core_mask = 0.0;
	float shape_alpha = 1.0;

	if (v_mode == 0) {
		// Tapered crescent slash ribbon: UV.x = 0..1 along arc, UV.y = 0 inner trail -> 1 leading edge.
		float arc_taper = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
		float trail = pow(clamp(UV.y, 0.0, 1.0), 1.25);
		float leading_core = smoothstep(0.62, 0.96, UV.y);
		core_mask = leading_core * smoothstep(0.10, 0.55, arc_taper);
		shape_alpha = trail * smoothstep(0.0, 0.18, arc_taper);
	} else if (v_mode == 1) {
		// Pulsing radial energy ring: UV centered at (0.5, 0.5), r = 0 center -> 1 outer edge.
		float r = length((UV - vec2(0.5)) * 2.0);
		float outer_fade = 1.0 - smoothstep(0.90, 1.0, r);
		float ring_band = smoothstep(0.30, 0.78, r) * outer_fade;
		float ridge_dist = (r - 0.80) * 8.5;
		float ridge = exp(-ridge_dist * ridge_dist);
		float inner_fill = (1.0 - smoothstep(0.0, 0.90, r)) * 0.22 * (0.85 + 0.15 * sin(TIME * 10.0 - r * 8.0));
		core_mask = clamp(ridge * 0.95, 0.0, 1.0);
		shape_alpha = clamp(ring_band * 0.96 + inner_fill, 0.0, 1.0);
	} else {
		// Hot beam / bolt core: silhouette-soft edges with white-hot center axis.
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float flick = 0.86 + 0.14 * sin(TIME * 32.0 + UV.y * 18.0);
		core_mask = smoothstep(0.54, 0.92, ndotv);
		shape_alpha = smoothstep(0.04, 0.72, ndotv) * flick;
	}

	vec3 base_rgb = COLOR.rgb * 1.18;
	vec3 final_rgb = mix(base_rgb, vec3(1.0), core_mask);
	ALBEDO = final_rgb;
	ALPHA = clamp(shape_alpha * c_alpha, 0.0, 1.0);
}
