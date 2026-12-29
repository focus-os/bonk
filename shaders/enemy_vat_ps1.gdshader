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
varying float v_flash;
varying float v_rim_amt;

void vertex() {
	ivec2 vat_dim = textureSize(vat_tex, 0);
	int row = clamp(int(floor(INSTANCE_CUSTOM.r + 0.5)), 0, vat_dim.y - 1);
	int vid = clamp(int(floor(UV2.x * float(vat_dim.x))), 0, vat_dim.x - 1);
	vec3 enc = texelFetch(vat_tex, ivec2(vid, row), 0).rgb;
	VERTEX = bbox_min + enc * bbox_size;

	// All packed integers stay strictly <= 2047 for GLES3 FP16 parity.
	v_flash = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
	int packed_id = clamp(int(floor(INSTANCE_CUSTOM.b + 0.5)), 0, 127);
	v_tint_id = packed_id % 16;
	v_elite_mod = packed_id / 16;
	v_rim_amt = clamp(INSTANCE_CUSTOM.a, 0.0, 1.0);
}

void fragment() {
	vec3 base_tex = texture(albedo_tex, UV).rgb;
	vec3 tint = palette_lut[clamp(v_tint_id, 0, 15)].rgb;
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge_dark = mix(0.70, 1.0, smoothstep(0.15, 0.45, ndotv));
	ALBEDO = base_tex * tint * edge_dark;
	vec3 rim_col = elite_rim_lut[clamp(v_elite_mod, 0, 7)].rgb;
	EMISSION = rim_col * pow(1.0 - ndotv, 2.5) * v_rim_amt + vec3(v_flash * 0.85);
}
