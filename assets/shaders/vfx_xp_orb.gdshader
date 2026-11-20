shader_type canvas_item;
render_mode unshaded;

// 同心圆经验环：内圆为纯净深棕被动槽底（不遮挡被动图标），外圈为围绕被动图标的同心圆环形经验进度条（底部留口给 Lv.X 铭牌）。
uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.5);
	float r = length(p);
	if (r > 0.5) {
		discard;
	}

	// 1. 内圆纯净被动底盘 (r <= 0.345) + 细金内圈分隔环 (0.345..0.372)
	vec3 inner_bg = mix(vec3(0.16, 0.10, 0.09), vec3(0.09, 0.055, 0.075), smoothstep(0.0, 0.34, r));
	// 轻微顶部高光让内槽有立体凹陷感
	inner_bg += vec3(0.05, 0.035, 0.025) * smoothstep(0.12, -0.32, p.y);
	vec3 col = inner_bg;
	float alpha = 1.0;

	// 内圆金色细环
	float inner_rim = smoothstep(0.335, 0.348, r) * (1.0 - smoothstep(0.366, 0.378, r));
	vec3 gold_rim = mix(vec3(0.55, 0.35, 0.14), vec3(1.0, 0.88, 0.50),
		clamp(0.55 - p.y * 1.1, 0.0, 1.0));
	col = mix(col, gold_rim, inner_rim);

	// 2. 同心圆外环经验槽 (r = 0.372..0.464)
	float in_ring = smoothstep(0.366, 0.376, r) * (1.0 - smoothstep(0.456, 0.468, r));
	if (in_ring > 0.001) {
		// 顺时针角度：从正下方偏左 (+116°) 顺时针绕顶到正下方偏右 (+64°)，总跨度 308°，底部留 52° 给 Lv 铭牌
		float deg_raw = degrees(atan(p.y, p.x));
		float sweep_deg = mod(deg_raw - 116.0 + 360.0, 360.0);
		float span_deg = 308.0;
		float in_arc = smoothstep(0.0, 3.0, sweep_deg) * (1.0 - smoothstep(span_deg - 3.0, span_deg, sweep_deg));
		float arc_t = clamp(sweep_deg / span_deg, 0.0, 1.0);
		float radial_mid = 1.0 - abs((r - 0.416) / 0.044);

		// 暗槽底色
		vec3 track_col = mix(vec3(0.06, 0.08, 0.16), vec3(0.11, 0.14, 0.25), clamp(radial_mid, 0.0, 1.0));
		// 底部铭牌后方的铜色底座衔接
		vec3 gap_metal = vec3(0.24, 0.15, 0.08);
		vec3 ring_col = mix(gap_metal, track_col, in_arc);

		// 填充部分：流光青碧水波能量条
		float fill_c = clamp(fill_ratio, 0.0, 1.0);
		float filled = in_arc * (1.0 - smoothstep(fill_c - 0.012, fill_c + 0.012, arc_t)) * step(0.004, fill_c);
		float wave_shimmer = 0.5 + 0.5 * sin(arc_t * 22.0 - TIME * 4.2 + r * 28.0);
		vec3 xp_deep = vec3(0.08, 0.56, 0.78);
		vec3 xp_bright = vec3(0.45, 0.98, 0.96);
		vec3 xp_col = mix(xp_deep, xp_bright, clamp(radial_mid * 0.65 + wave_shimmer * 0.28 + arc_t * 0.18, 0.0, 1.0));
		// 进度前端流光水滴高亮
		float head_glow = exp(-pow((arc_t - fill_c) / 0.032, 2.0)) * step(0.02, fill_c) * step(fill_c, 0.995);
		xp_col += vec3(0.45, 0.55, 0.50) * head_glow;
		// 接近升级脉冲
		float near_full = 1.0 + pulse * (0.15 + 0.15 * sin(TIME * 7.5));
		xp_col *= near_full;

		ring_col = mix(ring_col, xp_col, filled);
		col = mix(col, ring_col, in_ring);
	}

	// 3. 最外圈雕花古铜金边框 (r = 0.464..0.50)
	float outer_rim = smoothstep(0.458, 0.468, r) * (1.0 - smoothstep(0.490, 0.500, r));
	vec3 outer_gold = mix(vec3(0.32, 0.18, 0.07), vec3(0.96, 0.80, 0.40),
		clamp(0.55 - p.y * 1.15 + (0.484 - abs(r - 0.480) * 14.0) * 0.35, 0.0, 1.0));
	col = mix(col, outer_gold, outer_rim);

	// 抗锯齿外缘
	alpha = 1.0 - smoothstep(0.490, 0.500, r);
	COLOR = vec4(col, alpha);
}
