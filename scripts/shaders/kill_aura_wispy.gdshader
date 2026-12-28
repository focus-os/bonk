shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 wisp_color : source_color = vec3(0.5333, 0.8157, 1.0); // #88D0FF
uniform vec3 highlight_color : source_color = vec3(0.8471, 0.9529, 1.0); // #D8F3FF
uniform float pulse_boost = 0.0;
uniform float alpha_scale = 0.34;
uniform float scroll_speed = 1.65;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x wraps seamlessly around the cylinder circumference, UV.y = 0 (base) -> 1 (top).
	float u = UV.x;
	float v = UV.y;
	float t = TIME * scroll_speed;

	// Seam-free angular repetition via wrapped integer bands.
	float n1 = value_noise(vec2(sin(u * 6.2831853) * 3.0 + 4.0, v * 2.4 - t));
	float n2 = value_noise(vec2(cos(u * 6.2831853) * 4.5 + 9.0, v * 3.8 - t * 1.45));
	float flicker = 0.72 + 0.28 * sin(u * 6.2831853 * 6.0 - t * 2.1 + n1 * 3.2);

	float wisp = clamp((n1 * 0.62 + n2 * 0.38) * flicker, 0.0, 1.0);
	// Soft ground edge + airy upward fade with wispy flame tongues.
	float base_fade = smoothstep(0.0, 0.16, v);
	float tip_mask = 1.0 - smoothstep(0.22 + wisp * 0.62, 0.98, v);
	float rim_core = (1.0 - smoothstep(0.0, 0.30, v)) * 0.55;
	float density = clamp(base_fade * tip_mask * (0.45 + 0.95 * wisp) + rim_core, 0.0, 1.0);

	// Slight pixel-stepped quantization matches the retro 128x128 pixel ring.
	density = floor(density * 6.0 + 0.5) / 6.0;

	float boost = 1.0 + clamp(pulse_boost, 0.0, 1.0) * 0.85;
	vec3 col = mix(wisp_color, highlight_color, clamp(wisp * 0.55 + rim_core * 0.65 + pulse_boost * 0.35, 0.0, 1.0));
	ALBEDO = col * boost;
	ALPHA = density * alpha_scale * (1.0 + clamp(pulse_boost, 0.0, 1.0) * 0.55);
}
