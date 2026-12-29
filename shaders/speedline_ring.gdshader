shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float radial = smoothstep(0.81, 1.18, r);
	float ang = atan(p.y, p.x);
	float t_step = floor(TIME * 18.0);
	float sector = floor((ang + 3.14159265) / (6.28318530 / 48.0));
	float h = fract(sin(sector * 12.9898 + t_step * 78.233) * 43758.5453);
	float wedge = step(0.58 - intensity * 0.20, h);
	float tip = smoothstep(0.81, 1.08 + h * 0.22, r);
	float a = radial * tip * wedge * intensity * 0.52;
	vec3 col = mix(vec3(0.42, 0.92, 1.0), vec3(1.0, 0.95, 0.82), step(0.82, h));
	COLOR = vec4(col, a);
}
