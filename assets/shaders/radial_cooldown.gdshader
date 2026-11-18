shader_type canvas_item;
render_mode unshaded;

uniform float cooldown_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float charge_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_glow : hint_range(0.0, 1.0) = 0.0;
uniform float circular_mask : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);
	float box_alpha = 1.0;
	if (circular_mask > 0.5) {
		box_alpha = 1.0 - smoothstep(0.47, 0.50, dist);
	} else {
		vec2 q = abs(centered) - vec2(0.38);
		float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.10;
		box_alpha = 1.0 - smoothstep(-0.01, 0.015, d);
	}
	// Clockwise angle from 12 o'clock in [0, 1)
	float cw_angle = fract(atan(centered.x, -centered.y) / 6.2831853 + 1.0);
	vec4 out_col = vec4(0.0);

	// League-of-Legends style remaining cooldown dark sector (sweeps clockwise toward 1.0)
	if (cooldown_ratio > 0.001) {
		float elapsed_frac = 1.0 - cooldown_ratio;
		float in_cd = step(elapsed_frac, cw_angle);
		float edge_dist = abs(cw_angle - elapsed_frac);
		float hand = (1.0 - smoothstep(0.0, 0.018, edge_dist)) * step(dist, 0.48);
		vec3 sweep_rgb = mix(vec3(0.04, 0.03, 0.07), vec3(1.0, 0.86, 0.42), hand * 0.9);
		float sweep_a = max(in_cd * 0.68, hand * 0.92) * box_alpha;
		out_col = vec4(sweep_rgb, sweep_a);
	}

	// Outer golden charge ring (for movement-stacked passives like Hua Ling)
	if (charge_ratio > 0.001) {
		float ring = smoothstep(0.40, 0.43, dist) * (1.0 - smoothstep(0.47, 0.50, dist));
		float filled = step(cw_angle, charge_ratio);
		vec3 ring_col = mix(vec3(0.45, 0.95, 0.88), vec3(1.0, 0.88, 0.42), charge_ratio);
		out_col.rgb = mix(out_col.rgb, ring_col, ring * filled);
		out_col.a = max(out_col.a, ring * filled * 0.92);
	}

	// Rim pulse glow when passive procs or shield is active
	if (pulse_glow > 0.001) {
		float rim = smoothstep(0.36, 0.46, dist) * box_alpha;
		out_col.rgb = mix(out_col.rgb, vec3(1.0, 0.88, 0.46), rim * pulse_glow * 0.85);
		out_col.a = max(out_col.a, rim * pulse_glow * 0.78);
	}

	COLOR = out_col;
}
