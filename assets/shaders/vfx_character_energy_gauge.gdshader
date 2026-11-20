shader_type canvas_item;
render_mode unshaded;

// 通用角色右下角能量槽同源 SDF 着色器：槽框、刻度、充能液体、主动/终结技徽章全部由同一套数学坐标生成，0 像素偏移。
// character_style: 0=阿萤(3格暖金灯火), 1=花铃(4格青玉花瓣), 2=星川(3格星轨冰蓝), 3=铜壶(连续熔炉炽铜)
uniform int character_style = 0;
uniform int segment_count = 3;
uniform float energy : hint_range(0.0, 1.0) = 0.66;
uniform float active_ready : hint_range(0.0, 1.0) = 1.0;
uniform float ultimate_charge : hint_range(0.0, 1.0) = 0.66;
uniform vec4 fill_low : source_color = vec4(0.92, 0.48, 0.08, 1.0);
uniform vec4 fill_high : source_color = vec4(1.0, 0.92, 0.42, 1.0);
uniform vec4 rim_gold : source_color = vec4(0.86, 0.68, 0.34, 1.0);

const float PI_VAL = 3.14159265;
const float TAU_VAL = 6.28318530;

float arc_sdf(vec2 p, float r_mid, float half_w, float a_start, float a_end) {
	float r = length(p);
	float ang = mod(atan(p.y, p.x) - a_start + TAU_VAL, TAU_VAL);
	float span = a_end - a_start;
	float radial_d = abs(r - r_mid) - half_w;
	if (ang <= span) {
		return radial_d;
	}
	// Distance to the two rounded arc end caps
	vec2 cap0 = vec2(cos(a_start), sin(a_start)) * r_mid;
	vec2 cap1 = vec2(cos(a_end), sin(a_end)) * r_mid;
	return min(length(p - cap0), length(p - cap1)) - half_w;
}

void fragment() {
	// Normalized pixel space matching 232 x 171 BottomRightSkills rect
	vec2 size = vec2(232.0, 171.0);
	vec2 px = UV * size;

	// Exact shared centers for Active (Space) button & Ultimate (Q) button
	vec2 c_act = vec2(96.0, 96.0);
	vec2 c_ult = vec2(190.0, 108.0);
	vec2 pa = px - c_act;
	vec2 pu = px - c_ult;
	float ra = length(pa);
	float ru = length(pu);

	// Outer arc parameters: starts at 142° (bottom-left) and sweeps 206° clockwise up to 348° (right-top)
	float a_start = radians(142.0);
	float a_span = radians(206.0);
	float a_end = a_start + a_span;
	float arc_r = 66.0;
	float groove_hw = 10.5;
	float frame_hw = 14.5;

	float d_frame = arc_sdf(pa, arc_r, frame_hw, a_start, a_end);
	float d_groove = arc_sdf(pa, arc_r, groove_hw, a_start, a_end);

	vec4 out_col = vec4(0.0);

	// 1. Arc Outer Ornate Frame + Exact Recessed Groove + Zero-Drift Energy Fill
	float frame_m = 1.0 - smoothstep(-0.9, 0.9, d_frame);
	if (frame_m > 0.001) {
		float bevel = clamp(0.5 - (ra - arc_r) / (frame_hw * 2.0), 0.0, 1.0);
		vec3 metal = mix(rim_gold.rgb * 0.42, rim_gold.rgb * 1.12, bevel);
		// Subtle dark outer outline
		float edge_dark = smoothstep(-2.4, -0.4, d_frame);
		metal = mix(metal, vec3(0.10, 0.07, 0.14), edge_dark * 0.85);
		out_col = vec4(metal, frame_m);
	}

	float groove_m = 1.0 - smoothstep(-0.8, 0.8, d_groove);
	if (groove_m > 0.001) {
		float ang_raw = mod(atan(pa.y, pa.x) - a_start + TAU_VAL, TAU_VAL);
		float half_gap = (TAU_VAL - a_span) * 0.5;
		float ang = ang_raw > a_span + half_gap ? 0.0 : min(ang_raw, a_span);
		float t = clamp(ang / a_span, 0.0, 1.0);

		// Compute exact mathematical dividers strictly inside the same arc
		float div_mask = 0.0;
		int segs = max(1, segment_count);
		if (segs > 1) {
			float fsegs = float(segs);
			for (int i = 1; i < 4; i++) {
				if (i >= segs) {
					break;
				}
				float boundary = float(i) / fsegs;
				float bd = abs(t - boundary) * a_span * arc_r;
				div_mask = max(div_mask, 1.0 - smoothstep(1.2, 2.6, bd));
			}
		}

		// Recessed inner track
		float radial_mid = clamp(1.0 - abs(ra - arc_r) / groove_hw, 0.0, 1.0);
		vec3 track = mix(vec3(0.08, 0.06, 0.14), vec3(0.16, 0.12, 0.24), radial_mid);

		// Energy fill strictly mapped to t in [0, 1] — 0.00px drift!
		float e_clamped = clamp(energy, 0.0, 1.0);
		float is_full = step(0.992, e_clamped);
		float lit_m = (1.0 - smoothstep(e_clamped - 0.008, e_clamped + 0.008, t)) * step(0.004, e_clamped);

		// Character-distinct liquid styling
		float wave = 0.5 + 0.5 * sin(t * 24.0 - TIME * 4.2 + (ra - arc_r) * 0.35);
		vec3 liquid = mix(fill_low.rgb, fill_high.rgb, clamp(radial_mid * 0.72 + 0.18 + wave * 0.14, 0.0, 1.0));
		if (character_style == 3) {
			// Tong Hu molten furnace: heat intensifies near full charge
			liquid = mix(fill_low.rgb, fill_high.rgb, clamp(t * 0.65 + radial_mid * 0.35, 0.0, 1.0));
		} else if (character_style == 2) {
			// Xing Chuan faceted crystal gleam
			float facet = 0.85 + 0.15 * sin(t * 38.0 + TIME * 3.0);
			liquid *= facet;
		}

		// Leading edge spark + full-charge golden flow shimmer
		float front_glow = exp(-pow((t - e_clamped) / 0.020, 2.0)) * step(0.02, e_clamped) * (1.0 - is_full);
		float full_wave = is_full * (0.18 + 0.16 * sin(TIME * 6.5 - t * 8.0));
		liquid += vec3(0.38, 0.34, 0.20) * front_glow + vec3(0.32, 0.30, 0.18) * full_wave;

		vec3 inner_col = mix(track, liquid, lit_m);
		// Overlay metallic divider ribs right on segment boundaries
		vec3 rib_col = mix(rim_gold.rgb * 0.55, rim_gold.rgb * 1.15, radial_mid);
		inner_col = mix(inner_col, rib_col, div_mask);
		out_col = vec4(mix(out_col.rgb, inner_col, groove_m), max(out_col.a, groove_m));
	}

	// 2. Active Skill Medallion (Space) — concentric with arc center c_act!
	float act_outer = 46.0;
	float act_inner = 40.5;
	float act_m = 1.0 - smoothstep(act_outer - 1.0, act_outer + 0.8, ra);
	if (act_m > 0.001) {
		float in_m = 1.0 - smoothstep(act_inner - 0.8, act_inner + 0.8, ra);
		float ring_bevel = clamp(0.5 - pa.y / (act_outer * 2.0), 0.0, 1.0);
		vec3 ring_col = mix(rim_gold.rgb * 0.48, rim_gold.rgb * 1.18, ring_bevel);
		float dark_rim = smoothstep(act_outer - 2.6, act_outer - 0.3, ra);
		ring_col = mix(ring_col, vec3(0.08, 0.05, 0.12), dark_rim * 0.85);

		// Inner medallion background + radial cooldown fill + emblem glow
		vec3 disc_bg = mix(vec3(0.11, 0.09, 0.19), vec3(0.20, 0.16, 0.30), clamp(1.0 - ra / act_inner, 0.0, 1.0));
		float ready_glow = exp(-pow(ra / 26.0, 2.0)) * 0.55;
		vec3 ready_col = disc_bg + mix(fill_low.rgb, fill_high.rgb, 0.55) * ready_glow;
		float sweep_a = fract((atan(pa.x, -pa.y) + TAU_VAL) / TAU_VAL);
		float ready_m = step(sweep_a, active_ready);
		vec3 disc_col = mix(disc_bg * 0.55, ready_col, ready_m);

		// Subtle character-themed icon core silhouette inside Space button
		float core_d = length(pa - vec2(0.0, -4.0));
		float emblem = exp(-pow(core_d / 11.0, 2.0)) * (0.45 + 0.55 * ready_m);
		disc_col += fill_high.rgb * emblem * 0.65;

		vec3 med_col = mix(ring_col, disc_col, in_m);
		out_col = vec4(mix(out_col.rgb, med_col, act_m), max(out_col.a, act_m));
	}

	// 3. Ultimate Skill Medallion (Q) — nested cleanly on the right at c_ult!
	float ult_outer = 33.0;
	float ult_inner = 28.0;
	float ult_m = 1.0 - smoothstep(ult_outer - 1.0, ult_outer + 0.8, ru);
	if (ult_m > 0.001) {
		float in_m = 1.0 - smoothstep(ult_inner - 0.8, ult_inner + 0.8, ru);
		float ring_bevel = clamp(0.5 - pu.y / (ult_outer * 2.0), 0.0, 1.0);
		float u_full = step(0.992, clamp(ultimate_charge, 0.0, 1.0));
		vec3 ring_col = mix(rim_gold.rgb * 0.50, rim_gold.rgb * 1.25, ring_bevel);
		ring_col += fill_high.rgb * u_full * (0.22 + 0.16 * sin(TIME * 6.5));
		float dark_rim = smoothstep(ult_outer - 2.4, ult_outer - 0.3, ru);
		ring_col = mix(ring_col, vec3(0.08, 0.05, 0.12), dark_rim * 0.85);

		// Vertical liquid fill inside Q orb + full-charge radiant burst
		float fill_y = clamp(0.5 - pu.y / (ult_inner * 1.85), 0.0, 1.0);
		float u_lit = 1.0 - smoothstep(ultimate_charge - 0.02, ultimate_charge + 0.02, fill_y);
		vec3 u_bg = vec3(0.10, 0.08, 0.18);
		vec3 u_fill = mix(fill_low.rgb, fill_high.rgb, clamp(fill_y * 0.7 + 0.25, 0.0, 1.0));
		vec3 disc_col = mix(u_bg, u_fill * 0.78, u_lit);
		if (u_full > 0.5) {
			float pulse = 1.05 + 0.18 * sin(TIME * 6.5);
			disc_col = mix(u_fill, vec3(1.0, 0.98, 0.86), exp(-pow(ru / 15.0, 2.0)) * 0.65) * pulse;
		}
		// 4-point star emblem in Q orb
		float u_ang = atan(pu.y, pu.x);
		float star_e = pow(max(abs(cos(u_ang * 2.0)), abs(sin(u_ang * 2.0))), 10.0) * exp(-ru / 14.0);
		disc_col += fill_high.rgb * star_e * (0.45 + 0.55 * u_full);

		vec3 med_col = mix(ring_col, disc_col, in_m);
		out_col = vec4(mix(out_col.rgb, med_col, ult_m), max(out_col.a, ult_m));
	}

	COLOR = out_col;
}
