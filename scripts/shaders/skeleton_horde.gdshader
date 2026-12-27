shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float hip_y = 0.42;
uniform float shoulder_x = 0.30;
uniform float arm_top_y = 1.02;

varying float v_flash;
varying float v_is_eye;

void vertex() {
	float flash = INSTANCE_CUSTOM.r;
	float phase = INSTANCE_CUSTOM.g;
	float speed_amp = INSTANCE_CUSTOM.b;

	v_flash = flash;
	v_is_eye = 1.0 - step(0.5, COLOR.r);

	float swing = sin(TIME * 11.5 + phase) * speed_amp;

	if (VERTEX.y < hip_y) {
		VERTEX.z += swing * sign(VERTEX.x) * (hip_y - VERTEX.y) * 0.55;
	} else if (VERTEX.y < arm_top_y && abs(VERTEX.x) > shoulder_x) {
		float arm_factor = clamp((abs(VERTEX.x) - shoulder_x) * 1.4, 0.0, 1.0);
		VERTEX.z -= swing * sign(VERTEX.x) * arm_factor * 0.36;
	}

	// Forward chase lean (+Z is forward on KayKit Skeleton_Minion).
	VERTEX.z += max(0.0, VERTEX.y - hip_y) * 0.12;
	// Subtle vertical sprint bounce synced to stride phase.
	VERTEX.y += abs(swing) * 0.065;
}

void fragment() {
	vec3 tex_col = texture(albedo_tex, UV).rgb;
	vec3 eye_col = vec3(1.0, 0.88, 0.18);
	vec3 base_col = mix(tex_col, eye_col, v_is_eye);

	ALBEDO = mix(base_col, vec3(1.0), v_flash);
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	EMISSION = eye_col * (v_is_eye * 1.15) + vec3(0.85) * v_flash;
}
