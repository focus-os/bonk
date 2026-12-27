shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform float hip_y = 0.56;
uniform float shoulder_x = 0.24;
uniform float arm_top_y = 1.24;

varying float v_flash;
varying vec3 v_color;

void vertex() {
	float flash = INSTANCE_CUSTOM.r;
	float phase = INSTANCE_CUSTOM.g;
	float speed_amp = INSTANCE_CUSTOM.b;

	v_flash = flash;
	v_color = COLOR.rgb;

	float q_time = floor(TIME * 12.0) / 12.0;
	float swing = sin(q_time * 11.5 + phase) * speed_amp;

	if (VERTEX.y < hip_y) {
		float leg_w = clamp((hip_y - VERTEX.y) / max(hip_y, 0.01), 0.0, 1.0);
		VERTEX.z += swing * sign(VERTEX.x) * leg_w * 0.28;
	} else if (VERTEX.y < arm_top_y && abs(VERTEX.x) > shoulder_x) {
		float arm_w = clamp((abs(VERTEX.x) - shoulder_x) / 0.20, 0.0, 1.0);
		VERTEX.z -= swing * sign(VERTEX.x) * arm_w * 0.22;
	}

	// Forward chase lean (+Z is forward).
	VERTEX.z += max(0.0, VERTEX.y - hip_y) * 0.14;
	// Subtle vertical sprint bounce synced to stride phase.
	VERTEX.y += abs(swing) * 0.06;
}

void fragment() {
	float ndv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = (ndv * ndv * ndv) * 0.20;
	ALBEDO = mix(v_color, vec3(1.0), v_flash);
	EMISSION = v_color * rim + vec3(0.9) * v_flash;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
