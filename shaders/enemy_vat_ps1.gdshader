shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D vat_tex : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec3 bbox_min = vec3(-1.0);
uniform vec3 bbox_size = vec3(2.0);
uniform vec4 palette_lut[16];
uniform vec4 elite_rim_lut[8];

varying flat int v_tint_id;
varying flat int v_elite_mod;
varying flat int v_status_vis;
varying float v_flash;
varying float v_rim_amt;

void vertex() {
	ivec2 vat_dim = textureSize(vat_tex, 0);
	int row = clamp(int(floor(INSTANCE_CUSTOM.r + 0.5)), 0, vat_dim.y - 1);
	int vid = clamp(int(floor(UV2.x * float(vat_dim.x))), 0, vat_dim.x - 1);
	vec3 enc = texelFetch(vat_tex, ivec2(vid, row), 0).rgb;
	VERTEX = bbox_min + enc * bbox_size;

	// All packed integers stay strictly <= 767 (< 2048) for GLES3 FP16 parity.
	v_flash = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
	int packed_id = clamp(int(floor(INSTANCE_CUSTOM.b + 0.5)), 0, 767);
	v_status_vis = packed_id / 128;
	int rem = packed_id - v_status_vis * 128;
	v_elite_mod = rem / 16;
	v_tint_id = rem - v_elite_mod * 16;
	v_rim_amt = clamp(INSTANCE_CUSTOM.a, 0.0, 1.0);
}

void fragment() {
	vec3 base_tex = texture(albedo_tex, UV).rgb;
	vec3 tint = palette_lut[clamp(v_tint_id, 0, 15)].rgb;
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);
	float edge_dark = mix(0.68, 1.04, smoothstep(0.14, 0.48, ndotv));
	vec3 col = base_tex * tint * edge_dark;

	vec3 status_emit = vec3(0.0);
	if (v_status_vis == 1) {
		// Poison: toxic neon lime
		vec3 p_col = vec3(0.32, 1.0, 0.18);
		col = mix(col, p_col, 0.34);
		status_emit = p_col * (0.18 + 0.48 * fresnel);
	} else if (v_status_vis == 2) {
		// Burn: hot ember orange
		vec3 b_col = vec3(1.0, 0.42, 0.08);
		float flick = 0.85 + 0.15 * sin(TIME * 18.0);
		col = mix(col, b_col, 0.36);
		status_emit = b_col * (0.24 + 0.58 * fresnel) * flick;
	} else if (v_status_vis == 3) {
		// Freeze: icy cyan glow
		vec3 f_col = vec3(0.30, 0.94, 1.0);
		col = mix(col, vec3(0.65, 0.97, 1.0), 0.52);
		status_emit = f_col * (0.34 + 0.66 * fresnel);
	} else if (v_status_vis == 4) {
		// Stun: electric gold rim
		vec3 s_col = vec3(1.0, 0.88, 0.18);
		float zap = 0.80 + 0.20 * sin(TIME * 26.0);
		col = mix(col, s_col, 0.22);
		status_emit = s_col * (0.14 + 0.78 * fresnel) * zap;
	} else if (v_status_vis == 5) {
		// Bloodmark: pulsing crimson rim
		vec3 m_col = vec3(1.0, 0.12, 0.24);
		float pulse = 0.68 + 0.32 * sin(TIME * 10.0);
		col = mix(col, m_col, 0.24);
		status_emit = m_col * (0.16 + 0.82 * fresnel) * pulse;
	}

	// Subtle always-on silhouette contrast rim so every mob pops cleanly off grass.
	vec3 pop_rim = mix(tint, vec3(1.0), 0.32) * fresnel * 0.20;
	vec3 rim_col = elite_rim_lut[clamp(v_elite_mod, 0, 7)].rgb;
	ALBEDO = mix(col, vec3(1.0), v_flash * 0.85);
	EMISSION = pop_rim + rim_col * pow(1.0 - ndotv, 2.3) * v_rim_amt + status_emit + vec3(v_flash * 1.15);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
	float stepped = mix(wrap, floor(wrap * 3.0 + 0.5) / 3.0, 0.28);
	// Match Pass 1A cool-shadow / warm-sun separation.
	vec3 sep = mix(vec3(0.76, 0.84, 1.06), vec3(1.08, 1.02, 0.92), stepped);
	DIFFUSE_LIGHT += stepped * sep * ATTENUATION * LIGHT_COLOR / PI;
}

