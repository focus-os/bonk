shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

varying float v_fill;
varying float v_pulse;
varying vec4 v_col;

void vertex() {
	v_fill = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);
	v_pulse = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
	v_col = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	float outer_fade = 1.0 - smoothstep(0.95, 1.0, r);
	float border = smoothstep(0.80, 0.92, r) * outer_fade;
	float inner_disc = (1.0 - smoothstep(max(v_fill - 0.04, 0.0), v_fill + 0.02, r)) * outer_fade;
	float base_disc = (1.0 - smoothstep(0.76, 0.84, r)) * 0.14;
	float fill_alpha = inner_disc * (0.28 + 0.42 * v_fill);
	float alpha = clamp((border * 0.92 + fill_alpha + base_disc) * v_col.a, 0.0, 1.0);
	float boost = 1.0 + v_pulse * 0.5;
	ALBEDO = v_col.rgb * boost;
	EMISSION = v_col.rgb * (0.35 + v_pulse * 0.5);
	ALPHA = alpha;
}
