shader_type canvas_item;
render_mode unshaded;

uniform float health : hint_range(0.0, 1.0) = 1.0;
uniform float fuel : hint_range(0.0, 1.0) = 1.0;
uniform float experience : hint_range(0.0, 1.0) = 0.0;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float active_ready : hint_range(0.0, 1.0) = 1.0;
uniform float ultimate_charge : hint_range(0.0, 1.0) = 0.0;

float rounded_box(vec2 p, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(p - center) - half_size + radius;
	return 1.0 - smoothstep(-0.8, 0.8,
		length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius);
}

void fragment() {
	vec4 art = COLOR;
	vec2 p = UV * vec2(1672.0, 941.0);

	// 0a. Hide deprecated Top-Center XP bar (now replaced by live clock + bottom-left circular XP liquid orb).
	if (p.x >= 560.0 && p.x <= 1125.0 && p.y >= 16.0 && p.y <= 112.0) {
		art.a = 0.0;
	}

	// 0b. Cleanly hide deprecated Bottom-Center Red/Yellow HP & Fuel bar strip (HP moved overhead; Fuel moved to Space arc).
	if (p.x >= 520.0 && p.x <= 1126.0 && p.y >= 862.0 && length(p - vec2(479.0, 796.0)) > 98.0) {
		float edge_rim = 1.0 - smoothstep(862.0, 871.0, p.y);
		if (p.y > 872.0) {
			art.a = 0.0;
		} else {
			// Finish the bottom plank cleanly with a dark walnut bevel edge.
			vec3 wood_edge = mix(vec3(0.32, 0.18, 0.09), vec3(0.11, 0.05, 0.02),
				smoothstep(862.0, 870.0, p.y));
			art.rgb = mix(art.rgb, wood_edge, 0.92);
			art.a *= edge_rim;
		}
	}

	// 1. Top-Left Dawn Progress Bar (x: 153..485, y: 53..103, masked outside moon-sun medallion & eye pin)
	float dawn_track = rounded_box(p, vec2(319.0, 78.0), vec2(166.0, 24.0), 20.0);
	dawn_track *= 1.0 - step(length(p - vec2(93.0, 83.0)), 69.0);
	dawn_track *= 1.0 - step(length(p - vec2(445.0, 44.0)), 27.0);
	float dawn_end = 153.0 + 332.0 * clamp(dawn, 0.0, 1.0);
	float dawn_fill = dawn_track * (1.0 - smoothstep(dawn_end - 2.0, dawn_end + 2.0, p.x))
		* step(0.001, dawn);
	float dawn_t = clamp((p.x - 153.0) / 332.0, 0.0, 1.0);
	vec3 dawn_col = mix(vec3(0.24, 0.38, 0.78), vec3(0.98, 0.78, 0.30), smoothstep(0.15, 0.92, dawn_t));
	dawn_col = mix(dawn_col, vec3(1.0, 0.95, 0.74),
		(1.0 - smoothstep(0.0, 5.0, abs(p.x - dawn_end))) * 0.75);
	dawn_col *= mix(0.82, 1.08, 1.0 - smoothstep(55.0, 98.0, p.y));
	art.rgb = mix(art.rgb, dawn_col, dawn_fill * art.a);

	// 2. Bottom-Right Live 3-Segment Lantern Fuel Arc around Space button (fixes baked half-full art!)
	vec2 active_p = p - vec2(1454.0, 811.0);
	float active_r = length(active_p);
	float ult_dist = length(p - vec2(1607.0, 815.0));
	// Measure clockwise angle starting at 136 deg (bottom-left of Space arc) sweeping up over top to -18 deg (206 deg total).
	float deg_raw = degrees(atan(active_p.y, active_p.x));
	float sweep_deg = mod(deg_raw - 136.0 + 360.0, 360.0);
	float in_arc_r = smoothstep(82.0, 85.0, active_r) * (1.0 - smoothstep(111.5, 114.5, active_r));
	float in_arc_ang = smoothstep(1.0, 3.5, sweep_deg) * (1.0 - smoothstep(203.0, 206.5, sweep_deg));
	float outside_ult = smoothstep(51.0, 54.0, ult_dist);
	// Preserve the two bronze divider ribs at ~1/3 (99 deg) and ~2/3 (168 deg) of the arc.
	float rib1 = 1.0 - smoothstep(2.0, 5.5, abs(sweep_deg - 99.0));
	float rib2 = 1.0 - smoothstep(2.0, 5.5, abs(sweep_deg - 168.0));
	float arc_channel = in_arc_r * in_arc_ang * outside_ult * (1.0 - max(rib1, rib2));
	if (arc_channel > 0.01 && art.a > 0.1) {
		float arc_t = clamp(sweep_deg / 205.0, 0.0, 1.0);
		float radial_mid = 1.0 - abs((active_r - 98.0) / 16.0);
		vec3 empty_groove = mix(vec3(0.16, 0.09, 0.05), vec3(0.28, 0.17, 0.10), clamp(radial_mid, 0.0, 1.0));
		float fuel_c = clamp(fuel, 0.0, 1.0);
		float is_lit = (1.0 - smoothstep(fuel_c - 0.012, fuel_c + 0.012, arc_t)) * step(0.005, fuel_c);
		vec3 lit_gold = mix(vec3(0.92, 0.48, 0.06), vec3(1.0, 0.89, 0.36), clamp(radial_mid * 0.8 + 0.25, 0.0, 1.0));
		// Subtle specular sheen along lit arc & warm low-fuel pulse below 22%.
		float low_pulse = fuel_c < 0.22 ? (0.78 + 0.22 * sin(TIME * 8.0)) : 1.0;
		float front_glow = exp(-pow((arc_t - fuel_c) / 0.025, 2.0)) * step(0.02, fuel_c) * step(fuel_c, 0.99);
		lit_gold = (lit_gold + vec3(0.35, 0.28, 0.10) * front_glow) * low_pulse;
		vec3 arc_col = mix(empty_groove, lit_gold, is_lit);
		art.rgb = mix(art.rgb, arc_col, arc_channel);
	}

	// 3. Bottom-Right Space & Q Radial Cooldown / Charge Sweeps
	if (active_r < 76.0) {
		float angle = fract((atan(active_p.x, -active_p.y) + 6.283185) / 6.283185);
		art.rgb *= mix(0.38, 1.0, step(angle, active_ready));
	}
	vec2 ultimate_p = p - vec2(1607.0, 815.0);
	if (length(ultimate_p) < 44.0) {
		float angle = fract((atan(ultimate_p.x, -ultimate_p.y) + 6.283185) / 6.283185);
		art.rgb *= mix(0.32, 1.0, step(angle, ultimate_charge));
	}
	COLOR = art;
}
