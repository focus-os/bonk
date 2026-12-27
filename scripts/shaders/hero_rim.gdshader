shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 rim_color : source_color = vec3(0.25, 0.92, 1.0);
uniform float rim_power = 2.5;
uniform float rim_strength = 1.0;
uniform float hit_flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.22, 0.22);
uniform vec3 flash_emission : source_color = vec3(0.95, 0.10, 0.08);

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	float ndv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(ndv, rim_power) * rim_strength;

	vec3 base_col = mix(tex, flash_color, clamp(hit_flash, 0.0, 1.0));
	ALBEDO = base_col;
	EMISSION = rim_color * rim * (1.0 - clamp(hit_flash, 0.0, 1.0) * 0.5) + flash_emission * (hit_flash * 1.15);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
