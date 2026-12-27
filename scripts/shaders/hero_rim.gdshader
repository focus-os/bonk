shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap;
uniform float use_normal_map = 0.0;
uniform float normal_depth = 0.65;
uniform float albedo_pivot = 0.24;
uniform float albedo_contrast = 1.0;
uniform float albedo_lift = 0.0;
uniform float silhouette_darken = 0.0;
uniform vec3 rim_color : source_color = vec3(0.02, 0.02, 0.02);
uniform float rim_power = 2.65;
uniform float rim_strength = 0.96;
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
		(tex - vec3(albedo_pivot)) * albedo_contrast + vec3(albedo_pivot)
		+ vec3(albedo_lift * smoothstep(0.32, 0.78, lum)),
		0.0,
		1.0
	);
	float ndv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Crisp dark ink-black Fresnel rim confined to grazing silhouette edges so interior steel stays bright.
	float rim = clamp(smoothstep(0.32, 0.68, pow(ndv, rim_power) * 1.45) * rim_strength, 0.0, 1.0);
	float edge_dark = smoothstep(0.36, 0.62, ndv) * (1.0 - smoothstep(0.62, 0.86, ndv)) * silhouette_darken;
	contrasted *= (1.0 - edge_dark);
	contrasted = mix(contrasted, vec3(0.02), rim);
	float flash = clamp(hit_flash, 0.0, 1.0);

	vec3 base_col = mix(contrasted, flash_color, flash);
	ALBEDO = base_col;
	EMISSION = flash_emission * (flash * 1.15);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}
