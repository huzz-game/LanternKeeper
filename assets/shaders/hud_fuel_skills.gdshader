shader_type canvas_item;
render_mode unshaded;

// 独立贴角锚定的右下角技能组着色器（映射自 hud_v0_6.png 的 Rect2(1300, 665, 372, 276)）：
// 方案 A 一槽三格统一灯火蓄能：
// - 外圈 3 段弧槽严格 1:1 映射 3 格蓄能（0..1/3、1/3..2/3、2/3..1.0）；
// - Space 主动技需 >= 1 格且不在冷却；Q 大招需 3/3 满格，蓄满时弧槽与 Q 同步绽放流金脉冲。
uniform float fuel : hint_range(0.0, 1.0) = 0.3334;
uniform float active_ready : hint_range(0.0, 1.0) = 1.0;
uniform float ultimate_charge : hint_range(0.0, 1.0) = 0.3334;

void fragment() {
	vec4 art = COLOR;
	vec2 p = UV * vec2(1672.0, 941.0);

	// 1. Space 外圈 3 段灯火蓄能弧槽（将 3 个物理弧段等权映射到 3 格逻辑能量）
	vec2 active_p = p - vec2(1454.0, 811.0);
	float active_r = length(active_p);
	float ult_dist = length(p - vec2(1607.0, 815.0));
	float deg_raw = degrees(atan(active_p.y, active_p.x));
	float sweep_deg = mod(deg_raw - 136.0 + 360.0, 360.0);
	float in_arc_r = smoothstep(82.0, 85.0, active_r) * (1.0 - smoothstep(111.5, 114.5, active_r));
	float in_arc_ang = smoothstep(1.0, 3.5, sweep_deg) * (1.0 - smoothstep(203.0, 206.5, sweep_deg));
	float outside_ult = smoothstep(51.0, 54.0, ult_dist);
	float rib1 = 1.0 - smoothstep(2.0, 5.5, abs(sweep_deg - 99.0));
	float rib2 = 1.0 - smoothstep(2.0, 5.5, abs(sweep_deg - 168.0));
	float arc_channel = in_arc_r * in_arc_ang * outside_ult * (1.0 - max(rib1, rib2));
	float fuel_c = clamp(fuel, 0.0, 1.0);
	float ult_full = step(0.992, fuel_c);
	if (arc_channel > 0.01 && art.a > 0.1) {
		// 物理段 1: 0..99° -> 逻辑 [0, 1/3]
		// 物理段 2: 99..168° -> 逻辑 [1/3, 2/3]
		// 物理段 3: 168..205° -> 逻辑 [2/3, 1.0]
		float logical_t = 0.0;
		if (sweep_deg < 99.0) {
			logical_t = (sweep_deg / 99.0) * 0.333333;
		} else if (sweep_deg < 168.0) {
			logical_t = 0.333333 + ((sweep_deg - 99.0) / 69.0) * 0.333333;
		} else {
			logical_t = 0.666667 + clamp((sweep_deg - 168.0) / 37.0, 0.0, 1.0) * 0.333333;
		}
		float radial_mid = 1.0 - abs((active_r - 98.0) / 16.0);
		vec3 empty_groove = mix(vec3(0.14, 0.08, 0.05), vec3(0.24, 0.15, 0.09), clamp(radial_mid, 0.0, 1.0));
		float is_lit = (1.0 - smoothstep(fuel_c - 0.010, fuel_c + 0.010, logical_t)) * step(0.005, fuel_c);
		vec3 lit_gold = mix(vec3(0.94, 0.50, 0.07), vec3(1.0, 0.91, 0.38), clamp(radial_mid * 0.8 + 0.25, 0.0, 1.0));
		float front_glow = exp(-pow((logical_t - fuel_c) / 0.022, 2.0)) * step(0.02, fuel_c) * step(fuel_c, 0.99);
		float full_shimmer = ult_full * (0.18 + 0.16 * sin(TIME * 6.5 - logical_t * 6.0));
		lit_gold = lit_gold + vec3(0.36, 0.28, 0.10) * front_glow + vec3(0.42, 0.34, 0.14) * full_shimmer;
		vec3 arc_col = mix(empty_groove, lit_gold, is_lit);
		art.rgb = mix(art.rgb, arc_col, arc_channel);
	}

	// 2. Space 冷却 / 1格就绪遮罩
	if (active_r < 76.0) {
		float angle = fract((atan(active_p.x, -active_p.y) + 6.283185) / 6.283185);
		art.rgb *= mix(0.38, 1.0, step(angle, active_ready));
	}

	// 3. Q 大招 3/3 充能与满格绽放脉冲
	vec2 ultimate_p = p - vec2(1607.0, 815.0);
	float ult_r = length(ultimate_p);
	if (ult_r < 44.0) {
		float angle = fract((atan(ultimate_p.x, -ultimate_p.y) + 6.283185) / 6.283185);
		float ult_fill = mix(0.30, 0.72, step(angle, ultimate_charge));
		float ready_boost = 1.12 + 0.18 * sin(TIME * 6.5);
		art.rgb *= mix(ult_fill, ready_boost, ult_full);
		if (ult_full > 0.5) {
			float rim = smoothstep(30.0, 42.0, ult_r);
			art.rgb += vec3(0.45, 0.32, 0.08) * rim * (0.55 + 0.45 * sin(TIME * 6.5));
		}
	}
	COLOR = art;
}
