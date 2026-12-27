shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap;
uniform float use_normal_map = 0.0;
uniform float normal_depth = 0.65;
uniform vec3 rim_color : source_color = vec3(0.25, 0.92, 1.0);
uniform float rim_power = 3.2;
uniform float rim_strength = 0.72;
uniform float hit_flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.22, 0.22);
uniform vec3 flash_emission : source_color = vec3(0.95, 0.10, 0.08);

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	if (use_normal_map > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	float ndv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(ndv, rim_power) * rim_strength;
	float flash = clamp(hit_flash, 0.0, 1.0);

	vec3 base_col = mix(tex, flash_color, flash);
	ALBEDO = base_col;
	EMISSION = rim_color * rim * (1.0 - flash * 0.55) + flash_emission * (flash * 1.15);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}
