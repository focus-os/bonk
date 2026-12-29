shader_type canvas_item;

uniform sampler2D u_map_tex : filter_nearest, repeat_disable;
uniform vec2 u_player_uv = vec2(0.5, 0.5);
uniform float u_uv_span = 0.337;
uniform float u_rot_rad = 0.0;
uniform float u_corner_r = 0.14;
uniform vec4 u_border_col = vec4(0.08, 0.10, 0.09, 0.95);

void fragment() {
	vec2 p = UV - vec2(0.5);
	float c = cos(u_rot_rad);
	float s = sin(u_rot_rad);
	vec2 rp = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 map_uv = u_player_uv + rp * u_uv_span;

	vec2 half_box = vec2(0.5 - u_corner_r);
	vec2 q = abs(p) - half_box;
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - u_corner_r;
	float outer_alpha = 1.0 - smoothstep(-0.008, 0.004, sd);
	float border_mask = smoothstep(-0.032, -0.020, sd);

	float in_bounds = step(0.0, map_uv.x) * step(map_uv.x, 1.0) * step(0.0, map_uv.y) * step(map_uv.y, 1.0);
	vec3 map_col = mix(vec3(0.06, 0.09, 0.07), texture(u_map_tex, clamp(map_uv, vec2(0.0), vec2(1.0))).rgb, in_bounds);
	vec3 rgb = mix(map_col, u_border_col.rgb, border_mask);
	float a = mix(outer_alpha * 0.94, outer_alpha * u_border_col.a, border_mask);
	COLOR = vec4(rgb, a);
}
