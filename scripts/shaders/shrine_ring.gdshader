shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;
uniform vec4 ring_color : source_color = vec4(0.28, 0.94, 1.0, 0.78);
uniform vec4 fill_color : source_color = vec4(0.32, 0.96, 1.0, 0.34);
uniform vec4 done_color : source_color = vec4(0.35, 0.95, 0.55, 0.0);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0 || r < 0.05) {
		discard;
	}

	float pulse = 0.86 + 0.14 * sin(pulse_time * 3.8);
	// Crisp outer boundary ring around the ~3.2m shrine capture zone.
	float outer_border = smoothstep(0.91, 0.94, r) * (1.0 - smoothstep(0.98, 1.0, r));
	// Progress arc band just inside the outer border.
	float prog_band = smoothstep(0.76, 0.80, r) * (1.0 - smoothstep(0.89, 0.91, r));

	// Angle clockwise from -Z / top (0..1).
	float ang = atan(uv.x, -uv.y);
	float norm_ang = fract((ang + 3.14159265) / 6.2831853);
	// Shift so progress starts at straight forward (0 -> 1).
	norm_ang = fract(norm_ang + 0.5);

	float arc_mask = step(norm_ang, progress) * step(0.001, progress);
	float inner_disc = smoothstep(0.76, 0.12, r) * 0.18 * (0.35 + progress * 0.65);

	float base_alpha = outer_border * (0.58 * pulse);
	float arc_alpha = prog_band * arc_mask * 0.92;
	float disc_alpha = inner_disc * (0.25 + progress * 0.75);
	float bg_track = prog_band * (1.0 - arc_mask) * 0.14;

	vec3 col = mix(ring_color.rgb, vec3(1.0, 0.98, 0.82), arc_mask * prog_band * 0.48);
	col = mix(col, fill_color.rgb, clamp(disc_alpha, 0.0, 1.0));
	float alpha = clamp(base_alpha + arc_alpha + disc_alpha + bg_track, 0.0, 0.95);

	ALBEDO = col;
	ALPHA = alpha;
}
