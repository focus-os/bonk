shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 u_rect_size = vec2(1280.0, 800.0);

varying vec2 v_ndc;

const float PI_VAL = 3.14159265;
const float TAU_VAL = 6.28318530;
const float PIXEL_STEP_CPX = 3.0;
const float ANIM_HZ = 16.0;
const float CLUSTER_COUNT = 20.0;
const float RAY_COUNT = 220.0;

float hash11(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453123);
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453123);
}

float sample_streak(vec2 p, float aspect, float px_dir, float t_step, float inten) {
	float r = length(p);
	vec2 dir = vec2(p.x * aspect, p.y);
	float r_sq = length(dir);
	if (r_sq < 0.001) {
		return 0.0;
	}

	float ang_u = (atan(dir.y, dir.x) + PI_VAL) / TAU_VAL;

	// 20 uneven clusters wrapping continuously around all 360°.
	float c_phase = ang_u * CLUSTER_COUNT;
	float c_idx = mod(floor(c_phase), CLUSTER_COUNT);
	float c_f = fract(c_phase);
	float c_center = 0.5 + (hash11(c_idx + 3.17) - 0.5) * 0.28;
	float c_half = mix(0.26, 0.36, hash11(c_idx * 1.73 + 9.21)) * mix(0.86, 1.06, inten);
	float c_dist = abs(c_f - c_center) / max(c_half, 0.05);
	float in_cluster = step(c_dist, 1.0);
	float c_arch = 1.0 - c_dist * c_dist * 0.55;

	// ~220 fine converging rays packed inside each cluster with uniform pixel thickness.
	float ray_phase = ang_u * RAY_COUNT;
	float ray_idx = mod(floor(ray_phase), RAY_COUNT);
	float ray_f = fract(ray_phase);
	float h_ray = hash12(vec2(ray_idx, t_step));
	float h_len = hash12(vec2(ray_idx + 41.7, t_step * 1.37));
	float h_cl = hash12(vec2(c_idx + 11.4, t_step * 0.73));

	float arc_dist = abs(ray_f - 0.5) * (TAU_VAL / RAY_COUNT) * r_sq;
	float half_w = mix(0.48, 0.80, step(0.74, h_ray)) * px_dir;
	float ray_on = step(arc_dist, half_w) * step(0.18 - inten * 0.10, h_ray);

	// Cluster reach jitters inward with intensity; stays >= 0.845 so 1-px outline clears the 16-seg chord.
	float reach_pull = inten * (0.095 + 0.065 * c_arch);
	float inner_start = max(0.845, 1.005 - reach_pull + h_len * 0.095 + (h_cl - 0.5) * 0.032);
	float radial_mask = step(inner_start, r);

	// Trailing pixel-art stipple dots near inward tips.
	float tip_t = clamp((r - inner_start) / 0.070, 0.0, 1.0);
	float r_cell = floor(r / max(px_dir * 0.72, 0.002));
	float dot_h = hash12(vec2(ray_idx * 3.1 + r_cell * 1.7, t_step + 5.3));
	float tip_stipple = step(1.0 - tip_t * 1.20, dot_h * 0.82 + 0.18);

	return in_cluster * ray_on * radial_mask * tip_stipple;
}

void vertex() {
	v_ndc = (VERTEX / max(u_rect_size, vec2(1.0))) * 2.0 - 1.0;
}

void fragment() {
	vec2 rect = max(u_rect_size, vec2(1.0));
	float aspect = rect.x / rect.y;
	vec2 px_ndc = (2.0 * PIXEL_STEP_CPX) / rect;
	float px_dir = (2.0 * PIXEL_STEP_CPX) / rect.y;

	// Snap fragment to crisp ~3 cpx retro grid.
	vec2 uv01 = v_ndc * 0.5 + 0.5;
	vec2 p_cell = floor(uv01 * rect / PIXEL_STEP_CPX) + 0.5;
	vec2 p = (p_cell * PIXEL_STEP_CPX / rect) * 2.0 - 1.0;

	float r = length(p);
	float t_step = floor(TIME * ANIM_HZ);
	float edge_fade = smoothstep(0.832, 0.866, r);
	float alpha_env = smoothstep(0.0, 0.25, intensity);

	float core = sample_streak(p, aspect, px_dir, t_step, intensity);
	float n_r = sample_streak(p + vec2(px_ndc.x, 0.0), aspect, px_dir, t_step, intensity);
	float n_l = sample_streak(p - vec2(px_ndc.x, 0.0), aspect, px_dir, t_step, intensity);
	float n_u = sample_streak(p + vec2(0.0, px_ndc.y), aspect, px_dir, t_step, intensity);
	float n_d = sample_streak(p - vec2(0.0, px_ndc.y), aspect, px_dir, t_step, intensity);
	float outline = max(max(n_r, n_l), max(n_u, n_d)) * (1.0 - core);

	vec3 out_col = mix(vec3(0.08, 0.10, 0.14), vec3(1.0), core);
	float out_a = (core + outline * 0.78) * edge_fade * alpha_env;
	COLOR = vec4(out_col, out_a);
}
