// Atlas-safe soft selection glow (thin warm-gold rim + translucent outer halo) + per-instance hit flash.
shader_type canvas_item;
instance uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.84, 1.0);
instance uniform float edge_light : hint_range(0.0, 1.0) = 0.0;
uniform float atlas_cell_px = 256.0;
uniform float inner_rim_px = 2.8;
uniform float outer_halo_px = 7.5;

void fragment() {
	vec4 base = COLOR;
	if (edge_light > 0.001) {
		if (base.a < 0.98) {
			vec2 cell_uv = min(vec2(1.0), TEXTURE_PIXEL_SIZE * atlas_cell_px);
			vec2 cell_origin = floor(UV / cell_uv) * cell_uv;
			vec2 c_min = cell_origin + TEXTURE_PIXEL_SIZE * 0.5;
			vec2 c_max = cell_origin + cell_uv - TEXTURE_PIXEL_SIZE * 0.5;
			vec2 d_in = TEXTURE_PIXEL_SIZE * inner_rim_px;
			vec2 d_out = TEXTURE_PIXEL_SIZE * outer_halo_px;
			vec2 dirs[8] = vec2[8](
				vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
				vec2(0.70710678, 0.70710678), vec2(-0.70710678, 0.70710678),
				vec2(0.70710678, -0.70710678), vec2(-0.70710678, -0.70710678)
			);
			float sum_inner = 0.0;
			float sum_outer = 0.0;
			float max_tight = 0.0;
			for (int i = 0; i < 8; i++) {
				vec2 uv1 = UV + dirs[i] * d_in;
				if (uv1.x >= c_min.x && uv1.x <= c_max.x && uv1.y >= c_min.y && uv1.y <= c_max.y) {
					float a1 = texture(TEXTURE, uv1).a;
					sum_inner += a1;
					max_tight = max(max_tight, a1);
				}
				vec2 uv2 = UV + dirs[i] * d_out;
				if (uv2.x >= c_min.x && uv2.x <= c_max.x && uv2.y >= c_min.y && uv2.y <= c_max.y) {
					sum_outer += texture(TEXTURE, uv2).a;
				}
			}
			float soft_glow = clamp((sum_inner * 0.65 + sum_outer * 0.35) / 8.0, 0.0, 1.0);
			float thin_rim = max(0.0, max_tight - base.a) * 0.82;
			float outer_halo = pow(soft_glow, 0.80) * (1.0 - base.a) * 0.52;
			float combined = clamp((thin_rim + outer_halo) * edge_light, 0.0, 1.0);
			vec3 rim_col = mix(vec3(1.0, 0.68, 0.24), vec3(1.0, 0.93, 0.62), clamp(thin_rim * 1.1, 0.0, 1.0));
			base.rgb = mix(rim_col, base.rgb, base.a);
			base.a = clamp(base.a + combined, 0.0, 1.0);
		}
		if (base.a > 0.5) {
			base.rgb += vec3(0.05, 0.035, 0.01) * edge_light;
		}
	}
	COLOR = vec4(mix(base.rgb, flash_color.rgb, flash_amount), base.a);
}
