shader_type canvas_item;
render_mode unshaded;

// 贴图驱动 + Shader 赋活的敌方/首领诅咒荆棘法阵预警（彻底杜绝素圆圈/裸几何）：
// - 外层：手绘漆黑荆棘法阵缓慢旋转，沿锯齿荆棘边缘燃起猩红危光描边，四枚绯红眼纹呼吸闪烁；
// - 内层：同源手绘荆棘法阵随 progress 反向旋转向外扩张，直至与外圈尖刺咬合引爆；
// - 底衬：有机噪点侵蚀的吞光暗斑，支持圆形与扇形劈砍模式。
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform vec4 tint_color : source_color = vec4(0.96, 0.14, 0.20, 0.96);
// 0 = full circular AoE telegraph, 1 = directional cleave cone
uniform int telegraph_mode = 0;
uniform float cone_angle = 0.0;
uniform float cone_half_span = 0.95;

float angle_diff(float a, float b) {
	float d = mod(a - b + 3.14159265, 6.2831853) - 3.14159265;
	return abs(d);
}

vec2 rotate_uv(vec2 uv, float ang) {
	vec2 d = uv - 0.5;
	float c = cos(ang);
	float s = sin(ang);
	return vec2(d.x * c - d.y * s, d.x * s + d.y * c) + 0.5;
}

float in_unit_box(vec2 uv) {
	return step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.13);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.02) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float p_clamped = clamp(progress, 0.0, 1.0);

	float mask = 1.0;
	if (telegraph_mode == 1) {
		float ad = angle_diff(ang, cone_angle);
		mask = 1.0 - smoothstep(cone_half_span - 0.08, cone_half_span + 0.02, ad);
		if (mask <= 0.001) {
			discard;
		}
	}

	float urgency = smoothstep(0.74, 1.0, p_clamped);
	float pulse = 0.88 + 0.24 * sin(TIME * 22.0) * urgency;

	// 1. 外圈：缓慢顺时针旋转的手绘漆黑荆棘法阵 + 4 向采样猩红轮廓危光
	vec2 outer_uv = rotate_uv(UV, TIME * 0.28);
	vec4 outer_tex = texture(TEXTURE, clamp(outer_uv, vec2(0.0), vec2(1.0))) * in_unit_box(outer_uv);
	float px = 0.011;
	vec2 uv_r = outer_uv + vec2(px, 0.0);
	vec2 uv_l = outer_uv - vec2(px, 0.0);
	vec2 uv_d = outer_uv + vec2(0.0, px);
	vec2 uv_u = outer_uv - vec2(0.0, px);
	float dilate_a = max(
		max(texture(TEXTURE, clamp(uv_r, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_r),
			texture(TEXTURE, clamp(uv_l, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_l)),
		max(texture(TEXTURE, clamp(uv_d, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_d),
			texture(TEXTURE, clamp(uv_u, vec2(0.0), vec2(1.0))).a * in_unit_box(uv_u))
	);
	float edge_glow = clamp(dilate_a - outer_tex.a * 0.72, 0.0, 1.0);
	// 提取贴图内手绘绯红眼纹/裂痕（红通道显著高于蓝通道）
	float rune_mask = clamp((outer_tex.r - outer_tex.b) * 4.0, 0.0, 1.0) * outer_tex.a;

	// 2. 内层扩张法阵：随充能进度反向旋转向外扩张直至与外圈荆棘咬合
	float inner_scale = mix(0.26, 0.96, p_clamped);
	vec2 inner_uv = rotate_uv((UV - 0.5) / inner_scale + 0.5, -TIME * 0.52);
	vec4 inner_tex = texture(TEXTURE, clamp(inner_uv, vec2(0.0), vec2(1.0))) * in_unit_box(inner_uv);
	float inner_a = inner_tex.a * (0.42 + 0.52 * p_clamped);

	// 3. 有机噪点吞光暗斑底衬（破除规则圆形边界）
	float n = vnoise(p * 4.5 + vec2(TIME * 0.4, -TIME * 0.3));
	float ragged_r = 0.78 + (n - 0.5) * 0.16;
	float dark_stain = (1.0 - smoothstep(ragged_r - 0.22, ragged_r + 0.04, r)) * (0.28 + 0.16 * p_clamped);
	float inner_fill = (1.0 - smoothstep(inner_scale * 0.78 - 0.12, inner_scale * 0.78 + 0.04, r))
		* (0.14 + 0.20 * p_clamped) * (0.65 + 0.35 * n);

	// 合成：漆黑吞光荆棘 + 炽烈猩红眼纹与外缘 + 扩张中的血红内法阵
	vec3 danger_hot = mix(tint_color.rgb, vec3(1.0, 0.38, 0.34), urgency * 0.48);
	vec3 col = vec3(0.04, 0.012, 0.03);
	float a = dark_stain;

	// 叠加暗红侵蚀底晕
	col = mix(col, tint_color.rgb * 0.55, clamp(inner_fill * 2.2, 0.0, 0.75));
	a = max(a, inner_fill);

	// 叠加向外扩张的猩红手绘荆棘内印
	vec3 inner_col = mix(danger_hot * 0.95, vec3(1.0, 0.52, 0.42), urgency * 0.45);
	col = mix(col, inner_col, clamp(inner_a * 0.92, 0.0, 1.0));
	a = max(a, inner_a * 0.88);

	// 叠加外圈手绘荆棘边缘猩红危光
	col = mix(col, danger_hot * 1.25, clamp(edge_glow * 0.95, 0.0, 1.0));
	a = max(a, edge_glow * (0.78 + 0.20 * urgency));

	// 叠加外圈手绘漆黑荆棘主体 + 点亮绯红眼纹与裂缝
	vec3 outer_ink = mix(vec3(0.03, 0.01, 0.035), danger_hot * (1.2 + 0.4 * urgency), clamp(rune_mask * (0.85 + 0.6 * p_clamped), 0.0, 1.0));
	col = mix(col, outer_ink, outer_tex.a);
	a = max(a, outer_tex.a * 0.96);

	COLOR = vec4(col, clamp(a * mask * pulse * tint_color.a * COLOR.a, 0.0, 0.96));
}
