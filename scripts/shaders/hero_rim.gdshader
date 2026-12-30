shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap;
uniform float use_normal_map = 0.0;
uniform float normal_depth = 0.55;
uniform float albedo_pivot = 0.22;
uniform float albedo_contrast = 1.32;
uniform float albedo_lift = 0.18;
uniform float hit_flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.22, 0.22);
uniform vec3 flash_emission : source_color = vec3(0.95, 0.10, 0.08);

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	if (use_normal_map > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	vec3 contrasted = clamp(
		((tex - vec3(albedo_pivot)) * albedo_contrast + vec3(albedo_pivot)
		+ vec3(albedo_lift * smoothstep(0.32, 0.78, lum))) * 1.08 + vec3(0.03),
		0.0,
		1.0
	);
	float flash = clamp(hit_flash, 0.0, 1.0);
	vec3 rim_emit = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4) * vec3(0.45, 0.72, 1.0) * 0.42;
	ALBEDO = mix(contrasted, flash_color, flash);
	EMISSION = mix(rim_emit, flash_emission * 1.15, flash);
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
	SPECULAR = 0.16;
}
