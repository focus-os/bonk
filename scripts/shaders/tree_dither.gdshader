shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform vec3 player_pos = vec3(0.0, 1.36, 0.0);
uniform float cutout_radius = 1.55;
uniform float fade_width = 0.65;
uniform float player_pad = 0.35;
uniform float cam_fade_radius = 6.0;
uniform float cam_fade_inner = 2.6;

varying vec3 v_world_pos;
varying vec3 v_color;

float bayer2(vec2 p) {
	p = floor(mod(p, 2.0));
	float v = p.x * 2.0 + p.y * 3.0;
	return v - floor(v * 0.25) * 4.0;
}

float bayer4x4(vec2 frag_xy) {
	float b0 = bayer2(frag_xy);
	float b1 = bayer2(floor(frag_xy * 0.5));
	return (b0 * 4.0 + b1 + 0.5) / 16.0;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_color = COLOR.rgb;
}

void fragment() {
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	vec3 to_frag = v_world_pos - cam_pos;
	float keep_prob = 1.0;

	// 1) Camera-proximity fade (~6.0m) so trunks and canopies near the lens vanish cleanly.
	float cam_dist = length(to_frag);
	if (cam_dist < cam_fade_radius) {
		float cam_t = smoothstep(cam_fade_inner, cam_fade_radius, cam_dist);
		keep_prob = min(keep_prob, mix(0.04, 1.0, cam_t));
	}

	// 2) Sightline corridor fade (~1.5m radius) between camera and Gladius's torso.
	vec3 to_player = player_pos - cam_pos;
	float seg_len = length(to_player);
	if (seg_len > 0.001) {
		vec3 seg_dir = to_player / seg_len;
		float proj = dot(to_frag, seg_dir);
		if (proj > 0.0 && proj < seg_len - player_pad) {
			vec3 closest = cam_pos + seg_dir * proj;
			float dist_to_ray = length(v_world_pos - closest);
			if (dist_to_ray < cutout_radius) {
				float edge_t = smoothstep(cutout_radius - fade_width, cutout_radius, dist_to_ray);
				keep_prob = min(keep_prob, mix(0.06, 1.0, edge_t));
			}
		}
	}

	if (keep_prob < 1.0 && keep_prob <= bayer4x4(FRAGCOORD.xy)) {
		discard;
	}

	ALBEDO = v_color;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
