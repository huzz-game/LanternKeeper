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

	// 2. Top-Center XP Bar (x: 587..1097, y: 62..82, masked outside level medallion)
	float xp = rounded_box(p, vec2(842.0, 72.0), vec2(255.0, 10.0), 9.0)
		* step(p.x, 587.0 + 510.0 * experience) * step(0.001, experience);
	xp *= 1.0 - step(length(p - vec2(843.0, 64.0)), 41.0);
	vec3 xp_color = mix(vec3(0.37, 0.97, 0.88), vec3(0.10, 0.61, 0.71),
		smoothstep(67.0, 75.0, p.y));
	float xp_top = 1.0 - smoothstep(0.25, 1.05, abs(p.y - 63.2));
	xp_color = mix(xp_color, vec3(0.73, 1.0, 0.98), xp_top * 0.85);
	art.rgb = mix(art.rgb, xp_color, xp * art.a);

	// 3. Bottom-Center HP Bar (x: 684..841, y: 884..906)
	float hp_mask = rounded_box(p, vec2(762.5, 895.0), vec2(78.5, 10.5), 8.5)
		* step(p.x, 684.0 + 157.0 * health) * step(0.001, health);
	hp_mask *= 1.0 - step(length(p - vec2(661.0, 896.0)), 26.0);
	vec3 hp_color = mix(vec3(0.78, 0.08, 0.14), vec3(1.0, 0.36, 0.40),
		1.0 - smoothstep(885.0, 904.0, p.y));
	art.rgb = mix(art.rgb, hp_color, hp_mask * art.a);

	// 4. Bottom-Center Lantern Fuel Bar (x: 923..1079, y: 884..906)
	float fuel_mask = rounded_box(p, vec2(1001.0, 895.0), vec2(78.0, 10.5), 8.5)
		* step(p.x, 923.0 + 156.0 * fuel) * step(0.001, fuel);
	fuel_mask *= 1.0 - step(length(p - vec2(899.0, 896.0)), 26.0);
	vec3 fuel_color = mix(vec3(0.90, 0.44, 0.06), vec3(1.0, 0.82, 0.28),
		1.0 - smoothstep(885.0, 904.0, p.y));
	art.rgb = mix(art.rgb, fuel_color, fuel_mask * art.a);

	// 5. Bottom-Right Space & Q Radial Sweeps
	vec2 active_p = p - vec2(1454.0, 811.0);
	if (length(active_p) < 76.0) {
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
