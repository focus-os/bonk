shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_disabled;

uniform sampler2D atlas_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform float quantize_steps : hint_range(0.0, 64.0) = 0.0;

const float CELL_UV = 0.125;      // 128 / 1024
const float INNER_UV = 0.0625;    // 64 / 1024
const float PAD_OFFSET = 0.03125; // 32 / 1024
const float MAX_GRAD = 0.03125;   // caps mip level at 5 so 32px border stays pure

varying vec2 v_tile_uv;
varying flat vec2 v_cell_min;
varying vec3 v_color;

void vertex() {
	v_tile_uv = UV;
	v_cell_min = floor(UV2 + vec2(0.5)) * CELL_UV + vec2(PAD_OFFSET);
	v_color = COLOR.rgb;
}

void fragment() {
	vec2 dx = dFdx(v_tile_uv) * INNER_UV;
	vec2 dy = dFdy(v_tile_uv) * INNER_UV;

	float dx_len = length(dx);
	if (dx_len > MAX_GRAD) {
		dx *= MAX_GRAD / dx_len;
	}
	float dy_len = length(dy);
	if (dy_len > MAX_GRAD) {
		dy *= MAX_GRAD / dy_len;
	}

	vec2 wrapped = clamp(fract(v_tile_uv), 0.0001, 0.9999);
	vec2 atlas_uv = v_cell_min + wrapped * INNER_UV;
	vec3 col = textureGrad(atlas_tex, atlas_uv, dx, dy).rgb * v_color;

	if (quantize_steps > 0.0) {
		float steps = max(quantize_steps, 28.0);
		col = floor(col * steps + vec3(0.5)) / steps;
	}

	ALBEDO = col;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
	float stepped = mix(wrap, floor(wrap * 3.0 + 0.5) / 3.0, 0.28);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
