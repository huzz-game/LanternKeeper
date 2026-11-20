shader_type canvas_item;
render_mode blend_add;

// halo_mode: 0 = Eye Boss concentric compression rings; 1 = Witch Staff-tip swirling arcane mist vortex
uniform int halo_mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ring_color : source_color = vec4(0.92, 0.28, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform float intensity : hint_range(0.0, 2.5) = 1.15;

float ring_layer(float dist, float ang, float t, float seed) {
	if (t <= 0.001 || t >= 0.999) {
		return 0.0;
	}
	float ease = pow(t, 1.32);
	float r = mix(0.455, 0.024, ease);
	float width = mix(0.016, 0.011, ease);
	float d = abs(dist - r);
	float sharp = exp(-pow(d / width, 2.0));
	float soft_glow = exp(-pow(d / (width * 3.4), 2.0)) * 0.48;
	float wobble = 0.88 + 0.12 * sin(ang * 6.0 + seed * 4.3 - t * 9.0);
	float fade_in = smoothstep(0.0, 0.14, t);
	float fade_out = 1.0 - smoothstep(0.88, 1.0, t);
	return (sharp + soft_glow) * wobble * fade_in * fade_out;
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float dist = length(p);
	float ang = atan(p.y, p.x);
	float edge_safe = 1.0 - smoothstep(0.45, 0.495, dist);

	// Phase 2 (0.70 -> 0.90) & Phase 3 (0.88 -> 1.00): shared compressed peak pause + crisp release star
	float hold_in = smoothstep(0.66, 0.76, progress);
	float hold_out = 1.0 - smoothstep(0.87, 0.94, progress);
	float hold_env = hold_in * hold_out;
	float pulse = 0.85 + 0.15 * sin(progress * 72.0);
	float hold_core = exp(-pow(dist / (0.048 * pulse), 2.0)) * hold_env * 1.45;
	float hold_halo = exp(-pow(dist / 0.105, 2.0)) * hold_env * 0.65;

	float rel_t = clamp((progress - 0.87) / 0.13, 0.0, 1.0);
	float rel_env = smoothstep(0.0, 0.25, rel_t) * (1.0 - smoothstep(0.55, 1.0, rel_t));
	float star_axes = pow(max(abs(cos(ang * 2.0)), abs(sin(ang * 2.0))), 16.0);
	float star_diag = pow(max(abs(cos((ang + 0.7854) * 2.0)), abs(sin((ang + 0.7854) * 2.0))), 20.0) * 0.65;
	float rel_star = (star_axes + star_diag) * exp(-dist * 7.5) * rel_env * 1.55;
	float rel_core = exp(-pow(dist / 0.065, 2.0)) * rel_env * 1.4;

	float main_fx = 0.0;
	float sub_fx = 0.0;

	if (halo_mode == 1) {
		// Witch Staff-Tip Arcane Vortex: 4 curved starlight-mist spiral arms + converging star motes
		float charge_env = smoothstep(0.0, 0.16, progress) * (1.0 - smoothstep(0.72, 0.86, progress));
		float spiral_phase = ang * 4.0 + dist * 22.0 - progress * 16.0;
		float arms = pow(max(0.0, sin(spiral_phase) * 0.5 + 0.5), 4.0);
		float radial_band = smoothstep(0.02, 0.12, dist) * (1.0 - smoothstep(0.24, 0.44, dist));
		// Swirling outer arcane ribbon shrinking smoothly toward staff crystal
		float outer_r = mix(0.42, 0.05, pow(clamp(progress / 0.76, 0.0, 1.0), 1.15));
		float ribbon = exp(-pow((dist - outer_r) / 0.032, 2.0)) * (0.55 + 0.45 * sin(ang * 5.0 - progress * 12.0));
		// Twinkling starlight motes pulled along spiral
		float motes = pow(max(0.0, sin(ang * 10.0 - progress * 14.0) * sin(dist * 34.0 + progress * 18.0)), 6.0);
		main_fx = (arms * radial_band * 0.95 + ribbon * 0.75) * charge_env;
		sub_fx = (motes * radial_band * 1.15) * charge_env;
	} else {
		// Eye Boss Mode 0: 3 huge staggered concentric rings compressing straight into the pupil
		float t0 = clamp(progress / 0.44, 0.0, 1.0);
		float t1 = clamp((progress - 0.15) / 0.44, 0.0, 1.0);
		float t2 = clamp((progress - 0.30) / 0.44, 0.0, 1.0);
		main_fx = ring_layer(dist, ang, t0, 1.0)
			+ ring_layer(dist, ang, t1, 2.3)
			+ ring_layer(dist, ang, t2, 3.7);
		float charge_env = smoothstep(0.04, 0.18, progress) * (1.0 - smoothstep(0.68, 0.78, progress));
		float rays = pow(max(0.0, sin(ang * 12.0 + progress * 4.0) * 0.5 + 0.5), 6.0);
		float ray_band = smoothstep(0.04, 0.14, dist) * (1.0 - smoothstep(0.24, 0.44, dist));
		sub_fx = rays * ray_band * charge_env * 0.38;
	}

	vec3 col = ring_color.rgb * (main_fx + sub_fx + hold_halo);
	col += mix(ring_color.rgb, vec3(1.0), 0.72) * (main_fx * 0.42 + hold_core);
	col += core_color.rgb * (rel_star + rel_core + hold_core * 0.45 + sub_fx * (halo_mode == 1 ? 0.65 : 0.0));

	float alpha = clamp((main_fx + sub_fx + hold_core + hold_halo + rel_star + rel_core) * intensity * edge_safe, 0.0, 1.0);
	COLOR = vec4(col * intensity * edge_safe, alpha);
}
