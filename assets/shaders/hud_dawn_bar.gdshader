shader_type canvas_item;
render_mode unshaded;

// 独立锚定的左上角黎明进度条区域着色器（映射自 hud_v0_6.png 的 Rect2(0, 0, 520, 145)）。
uniform float dawn : hint_range(0.0, 1.0) = 0.0;

float rounded_box(vec2 p, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(p - center) - half_size + radius;
	return 1.0 - smoothstep(-0.8, 0.8,
		length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius);
}

void fragment() {
	vec4 art = COLOR;
	vec2 p = UV * vec2(1672.0, 941.0);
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
	COLOR = art;
}
