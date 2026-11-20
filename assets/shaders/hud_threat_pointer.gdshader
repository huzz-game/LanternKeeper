shader_type canvas_item;

uniform float pointer_angle = 0.0;
uniform float is_boss = 0.0;
uniform float casting = 0.0;
uniform float pulse_time = 0.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);

	float beat = 0.5 + 0.5 * sin(pulse_time * (casting > 0.5 ? 14.0 : (is_boss > 0.5 ? 6.0 : 4.2)));
	float halo_r = 0.62;
	float halo = exp(-max(0.0, r - halo_r) * (casting > 0.5 ? 4.5 : 6.8));
	halo *= smoothstep(1.0, 0.68, r);
	float halo_alpha = halo * (casting > 0.5 ? (0.48 + 0.34 * beat) : (is_boss > 0.5 ? 0.36 + 0.16 * beat : 0.26 + 0.10 * beat));
	vec3 halo_col = mix(vec3(0.92, 0.10, 0.18), vec3(1.0, 0.36, 0.18), is_boss * 0.45 + casting * 0.35);

	// Obsidian medallion body + crimson danger rim
	float body_mask = 1.0 - smoothstep(0.58, 0.63, r);
	float rim_outer = smoothstep(0.50, 0.54, r) * (1.0 - smoothstep(0.60, 0.64, r));
	float rim_inner = smoothstep(0.45, 0.48, r) * (1.0 - smoothstep(0.50, 0.53, r)) * is_boss;

	vec3 core_col = mix(vec3(0.07, 0.02, 0.05), vec3(0.16, 0.03, 0.06), smoothstep(0.0, 0.56, r));
	vec3 rim_col = mix(vec3(0.95, 0.16, 0.24), vec3(1.0, 0.26, 0.20), is_boss);
	rim_col = mix(rim_col, vec3(1.0, 0.72, 0.32), casting * 0.42 * beat);

	// Rotated directional spearhead pointing at pointer_angle
	float ca = cos(-pointer_angle);
	float sa = sin(-pointer_angle);
	vec2 q = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
	float tip_x = 0.98;
	float base_x = 0.60;
	float t_arrow = clamp((tip_x - q.x) / (tip_x - base_x), 0.0, 1.0);
	float half_w = t_arrow * 0.32;
	float in_x = step(base_x - 0.04, q.x) * (1.0 - smoothstep(tip_x - 0.03, tip_x + 0.02, q.x));
	float notch = step(base_x + 0.05 * (1.0 - abs(q.y) / 0.32), q.x);
	float arrow_fill = (1.0 - smoothstep(half_w - 0.04, half_w + 0.02, abs(q.y))) * in_x * notch;
	float arrow_outline = (1.0 - smoothstep(half_w + 0.02, half_w + 0.08, abs(q.y)))
		* step(base_x - 0.06, q.x) * (1.0 - smoothstep(tip_x, tip_x + 0.06, q.x));
	float arrow_core = (1.0 - smoothstep(half_w * 0.45 - 0.02, half_w * 0.45 + 0.03, abs(q.y)))
		* step(base_x + 0.08, q.x) * (1.0 - smoothstep(tip_x - 0.06, tip_x - 0.01, q.x));

	vec4 col = vec4(halo_col, halo_alpha);
	col = mix(col, vec4(0.05, 0.01, 0.03, 0.92), arrow_outline);
	vec3 arrow_rgb = mix(vec3(0.98, 0.16, 0.22), vec3(1.0, 0.42, 0.22), is_boss * 0.55 + casting * 0.35 * beat);
	col = mix(col, vec4(arrow_rgb, 0.98), arrow_fill);
	col = mix(col, vec4(1.0, 0.88, 0.68, 0.95), arrow_core * 0.72);
	col = mix(col, vec4(core_col, 0.90), body_mask);
	col = mix(col, vec4(rim_col, 0.98), rim_outer);
	col = mix(col, vec4(1.0, 0.78, 0.34, 0.94), rim_inner);

	COLOR = col;
}
