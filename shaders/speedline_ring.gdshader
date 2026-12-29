shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 u_rect_size = vec2(1280.0, 800.0);

varying vec2 v_ndc;

void vertex() {
	v_ndc = (VERTEX / max(u_rect_size, vec2(1.0))) * 2.0 - 1.0;
}

void fragment() {
	vec2 p = v_ndc;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float t_step = floor(TIME * 18.0);
	float sector_pos = (ang + 3.14159265) / (6.28318530 / 48.0);
	float sector = floor(sector_pos);
	float sector_f = fract(sector_pos);
	float h = fract(sin(sector * 12.9898 + t_step * 78.233) * 43758.5453);
	float h2 = fract(sin(sector * 39.3468 + t_step * 11.135) * 24634.6345);
	float wedge = step(0.64 - intensity * 0.34, h);
	float gap = step(0.18, sector_f) * step(sector_f, 0.82);
	float inner_start = 0.80 + (1.0 - intensity) * 0.14 + h2 * 0.12;
	float radial = smoothstep(inner_start, inner_start + 0.11, r);
	float a = radial * wedge * gap * intensity * 0.78;
	vec3 col = mix(vec3(0.45, 0.94, 1.0), vec3(1.0, 0.96, 0.80), step(0.76, h));
	COLOR = vec4(col, a);
}
