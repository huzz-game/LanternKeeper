shader_type canvas_item;
render_mode unshaded;

// 贴图驱动 + Shader 赋活的暗影瘴气池（基于手绘非对称墨迹贴图 dark_hazard_pool.png）：
// - 每处毒池按 seed_offset 随机旋转，避免重复感；
// - 轻微有机蠕动 UV 扭曲，让漆黑墨触手如活物般缓缓蔓延；
// - 提取贴图内血红裂纹脉络做低频呼吸脉冲，外缘带微弱猩红危险轮廓。
uniform vec4 rim_glow : source_color = vec4(0.94, 0.14, 0.20, 0.96);
uniform float alpha_fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed_offset = 0.0;

vec2 rotate_uv(vec2 uv, float ang) {
	vec2 d = uv - 0.5;
	float c = cos(ang);
	float s = sin(ang);
	return vec2(d.x * c - d.y * s, d.x * s + d.y * c) + 0.5;
}

float in_unit_box(vec2 uv) {
	return step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

void fragment() {
	float t = TIME * 1.15 + seed_offset * 1.7;
	vec2 base_uv = rotate_uv(UV, seed_offset * 1.25);

	// 有机缓慢蠕动偏移（触手微微呼吸摇曳）
	vec2 wobble = vec2(
		sin(base_uv.y * 9.0 + t) * 0.012,
		cos(base_uv.x * 9.0 - t * 0.85) * 0.012
	);
	vec2 sample_uv = base_uv + wobble;
	vec4 tex = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0))) * in_unit_box(sample_uv);

	// 4 向膨胀采样边缘微光
	float px = 0.012;
	vec2 uv_r = sample_uv + vec2(px, 0.0);
	vec2 uv_l = sample_uv - vec2(px, 0.0);
	vec2 uv_d = sample_uv + vec2(0.0, px);
	vec2 uv_u = sample_uv - vec2(0.0, px);
	float dilate_a = max(
		max(texture(TEXTURE, clamp(uv_r, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_r),
			texture(TEXTURE, clamp(uv_l, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_l)),
		max(texture(TEXTURE, clamp(uv_d, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_d),
			texture(TEXTURE, clamp(uv_u, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_u))
	);
	float rim = clamp(dilate_a - tex.a * 0.8, 0.0, 1.0);
	if (tex.a < 0.02 && rim < 0.02) {
		discard;
	}

	// 提取贴图内的血红脉络裂纹，让毒池内部缓慢呼吸发光
	float vein_mask = clamp((tex.r - tex.b) * 4.5, 0.0, 1.0) * tex.a;
	float breathe = 0.72 + 0.35 * sin(TIME * 2.6 + seed_offset + length(UV - 0.5) * 6.0);

	vec3 ink_col = mix(tex.rgb * 0.85, rim_glow.rgb * (1.25 * breathe), clamp(vein_mask * 1.15, 0.0, 1.0));
	vec3 final_col = mix(rim_glow.rgb * 0.92, ink_col, clamp(tex.a * 1.2, 0.0, 1.0));
	float final_a = clamp(max(tex.a * 0.92, rim * 0.62 * breathe) * alpha_fade * COLOR.a, 0.0, 0.95);
	COLOR = vec4(final_col, final_a);
}
