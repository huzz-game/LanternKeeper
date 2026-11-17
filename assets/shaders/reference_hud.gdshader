shader_type canvas_item;
render_mode unshaded;

uniform float health : hint_range(0.0, 1.0) = 1.0;
uniform float fuel : hint_range(0.0, 1.0) = 1.0;
uniform float experience : hint_range(0.0, 1.0) = 0.0;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float active_ready : hint_range(0.0, 1.0) = 1.0;
uniform float ultimate_charge : hint_range(0.0, 1.0) = 0.0;

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

float rounded_box(vec2 p, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(p - center) - half_size + radius;
	return 1.0 - smoothstep(-0.7, 0.7,
		length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius);
}

void fragment() {
	vec4 art = COLOR;
	vec2 p = UV * vec2(1672.0, 941.0);
	float hp = rounded_box(p, vec2(394.0, 85.0), vec2(76.0, 10.0), 8.0)
		* step(p.x, 318.0 + 152.0 * health);
	vec3 hp_color = mix(vec3(0.80, 0.055, 0.12), vec3(1.0, 0.35, 0.4),
		1.0 - smoothstep(77.0, 93.0, p.y));
	art.rgb = mix(art.rgb, hp_color, hp);
	float xp = rounded_box(p, vec2(842.0, 72.0), vec2(255.0, 10.0), 9.0)
		* step(p.x, 587.0 + 510.0 * experience);
	xp *= 1.0 - step(length(p - vec2(843.0, 64.0)), 41.0);
	vec3 xp_color = mix(vec3(0.37, 0.97, 0.88), vec3(0.10, 0.61, 0.71),
		smoothstep(67.0, 75.0, p.y));
	float xp_top = 1.0 - smoothstep(0.25, 1.05, abs(p.y - 63.2));
	xp_color = mix(xp_color, vec3(0.73, 1.0, 0.98), xp_top * 0.85);
	float xp_inner_edge = 1.0 - smoothstep(0.2, 0.85, abs(p.y - 79.7));
	xp_color = mix(xp_color, vec3(0.16, 0.84, 0.88), xp_inner_edge * 0.8);
	xp_color = mix(xp_color, vec3(0.02, 0.27, 0.32), smoothstep(80.5, 82.0, p.y));
	if (experience <= 0.0) {
		xp_color = mix(vec3(0.04, 0.63, 0.62), vec3(0.54, 1.0, 0.88),
			1.0 - smoothstep(63.0, 80.0, p.y));
	}
	art.rgb = mix(art.rgb, xp_color, xp);
	if (p.x > 115.0 && p.x < 225.0 && p.y > 95.0 && p.y < 193.0) {
		float vessel = 999.0;
		vec2 last = vec2(204.0, 102.0);
		for (int i = 1; i <= 8; i++) {
			float t = float(i) / 8.0;
			vec2 curve = mix(mix(vec2(204.0, 102.0), vec2(198.0, 157.0), t),
				mix(vec2(198.0, 157.0), vec2(132.0, 180.0), t), t);
			vessel = min(vessel, segment_distance(p, last, curve));
			last = curve;
		}
		float mask = 1.0 - smoothstep(13.0, 16.5, vessel);
		float surface = 190.0 - fuel * 94.0;
		float filled = smoothstep(surface - 1.5, surface + 1.5, p.y);
		vec3 oil = vec3(1.0, 0.48 + (1.0 - vessel / 19.0) * 0.25, 0.06);
		float glint = smoothstep(0.72, 1.0, min(art.r, art.g));
		vec3 glass = mix(vec3(0.21, 0.17, 0.13), oil, filled);
		glass = mix(glass, vec3(1.0, 0.94, 0.71), glint * 0.55);
		art.rgb = mix(art.rgb, glass, mask);
	}
	float dawn_shape = rounded_box(p, vec2(843.0, 117.5), vec2(219.5, 16.0), 16.0);
	dawn_shape *= art.a * (1.0 - step(length(p - vec2(843.0, 64.0)), 41.0));
	float dawn_front = mix(623.5, 1062.5, dawn);
	float dawn_filled = 1.0 - smoothstep(dawn_front - 3.0, dawn_front + 3.0, p.x);
	dawn_filled = mix(dawn_filled, 0.0, 1.0 - step(0.0001, dawn));
	dawn_filled = mix(dawn_filled, 1.0, step(0.9999, dawn));
	art.rgb *= mix(1.0, mix(0.58, 1.0, dawn_filled), dawn_shape);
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
