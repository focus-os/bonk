shader_type spatial;
render_mode cull_back, diffuse_lambert;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);

	// Dark mottled mossy-forest grass palette (sRGB values matching gl_compatibility pipeline).
	vec3 grass_base = vec3(0.145, 0.290, 0.153);   // #254A27
	vec3 grass_moss = vec3(0.196, 0.380, 0.188);   // #326130
	vec3 grass_deep = vec3(0.114, 0.231, 0.129);   // #1D3B21
	vec3 grass_earth = vec3(0.235, 0.322, 0.169);  // #3C522B

	float n_macro = value_noise(v_world_pos.xz * 0.065);
	float n_mid = value_noise(v_world_pos.xz * 0.23 + vec2(17.3, -9.1));
	float n_patch = smoothstep(0.54, 0.78, value_noise(v_world_pos.xz * 0.11 + vec2(-23.4, 31.7)));

	vec3 grass_col = mix(grass_deep, grass_base, smoothstep(0.22, 0.62, n_macro));
	grass_col = mix(grass_col, grass_moss, smoothstep(0.42, 0.78, n_mid) * 0.72);
	grass_col = mix(grass_col, grass_earth, n_patch * 0.45);

	// Subtle crisp retro texel grain blending 0.5m and 0.22m world cells.
	float texel_macro = hash21(floor(v_world_pos.xz * 2.0)) * 2.0 - 1.0;
	float texel_micro = hash21(floor(v_world_pos.xz * 4.5)) * 2.0 - 1.0;
	grass_col *= 1.0 + texel_macro * 0.032 + texel_micro * 0.018;

	// Chunky stratified rocky brown cliff faces.
	vec3 cliff_mid = vec3(0.361, 0.259, 0.188);    // #5C4230
	vec3 cliff_ledge = vec3(0.447, 0.329, 0.239);  // #72543D
	vec3 cliff_dark = vec3(0.239, 0.169, 0.122);   // #3D2B1F

	float warp = value_noise(v_world_pos.xz * 0.14) * 1.15;
	float strata_pos = v_world_pos.y * 1.6 + warp;
	float band = sin(strata_pos * 3.14159265) * 0.5 + 0.5;
	float fine_band = value_noise(vec2(v_world_pos.y * 2.4 + warp * 0.6, (v_world_pos.x + v_world_pos.z) * 0.12));

	vec3 cliff_col = mix(cliff_dark, cliff_mid, smoothstep(0.18, 0.60, band));
	cliff_col = mix(cliff_col, cliff_ledge, smoothstep(0.68, 0.92, band) * (0.45 + 0.55 * fine_band));

	// Darkened horizontal crevices between rock strata blocks.
	float crevice = 1.0 - smoothstep(0.0, 0.16, abs(fract(strata_pos * 0.5) - 0.5));
	cliff_col = mix(cliff_col, cliff_dark * 0.82, crevice * 0.55);

	float rock_grain = hash21(floor(vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y * 1.8) * 1.35)) * 2.0 - 1.0;
	cliff_col *= 1.0 + rock_grain * 0.055;

	// Sharp slope blend between sheer cliff rock and flat mossy plateau grass with subtle lip wobble.
	float ny_lip = wn.y + (n_mid - 0.5) * 0.055;
	float slope_t = smoothstep(0.68, 0.80, ny_lip);
	vec3 albedo = mix(cliff_col, grass_col, slope_t);

	// Crisp mossy rim band right along cliff lips (0.74 < normal.y < 0.82).
	float lip_mask = smoothstep(0.73, 0.77, ny_lip) * (1.0 - smoothstep(0.79, 0.83, ny_lip));
	float under_lip = smoothstep(0.66, 0.71, ny_lip) * (1.0 - smoothstep(0.72, 0.76, ny_lip));
	albedo = mix(albedo, cliff_dark * 0.78, under_lip * 0.45);
	albedo = mix(albedo, grass_moss * 1.06, lip_mask * 0.72);

	ALBEDO = clamp(albedo, vec3(0.0), vec3(1.0));
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
