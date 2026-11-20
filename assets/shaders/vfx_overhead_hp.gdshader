shader_type canvas_item;
render_mode unshaded;

uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float trail_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float shield_ratio : hint_range(0.0, 1.0) = 0.0;

float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	// Aspect ~ 6.2 : 1 (e.g. 74 x 12 px)
	vec2 size = vec2(6.2, 1.0);
	vec2 p = (UV - 0.5) * size;
	float d_outer = rounded_box(p, size * 0.5 - vec2(0.06), 0.42);
	if (d_outer > 0.04) {
		discard;
	}
	float outer_alpha = 1.0 - smoothstep(-0.04, 0.04, d_outer);
	float d_inner = rounded_box(p, size * 0.5 - vec2(0.18), 0.28);
	float inner_mask = 1.0 - smoothstep(-0.03, 0.03, d_inner);

	// Clean dark-bronze outer rim + deep recessed track (no black vertical ticks)
	vec3 border_col = mix(vec3(0.36, 0.22, 0.14), vec3(0.88, 0.70, 0.36),
		1.0 - smoothstep(-0.5, 0.5, p.y));
	vec3 bg_col = vec3(0.09, 0.06, 0.15);

	float x = clamp((UV.x - 0.03) / 0.94, 0.0, 1.0);
	float hp_end = clamp(hp_ratio, 0.0, 1.0);
	float sh_end = clamp(hp_end + max(0.0, shield_ratio), hp_end, 1.0);
	float tr_end = clamp(max(sh_end, trail_ratio), sh_end, 1.0);

	float hp_m = step(x, hp_end) * step(0.001, hp_end);
	float sh_m = step(hp_end, x) * step(x, sh_end) * step(0.001, shield_ratio);
	float tr_m = step(sh_end, x) * step(x, tr_end) * step(0.002, tr_end - sh_end);

	float top_gloss = exp(-pow((UV.y - 0.26) / 0.12, 2.0)) * 0.24;

	// Lush crimson-rose HP fill on the left
	vec3 hp_col = mix(vec3(0.72, 0.11, 0.17), vec3(0.99, 0.34, 0.36),
		1.0 - smoothstep(0.15, 0.88, UV.y)) + vec3(top_gloss);

	// Crisp light grey-white Shield segment immediately to the RIGHT of current HP
	vec3 sh_col = mix(vec3(0.68, 0.72, 0.78), vec3(0.95, 0.97, 1.0),
		1.0 - smoothstep(0.15, 0.88, UV.y)) + vec3(top_gloss * 0.65);

	vec3 fill_col = bg_col;
	fill_col = mix(fill_col, vec3(1.0, 0.90, 0.72), tr_m * 0.82);
	fill_col = mix(fill_col, hp_col, hp_m);
	fill_col = mix(fill_col, sh_col, sh_m);

	// Subtle crisp 1px bright seam only where HP meets Shield
	if (shield_ratio > 0.002 && hp_end > 0.01 && hp_end < 0.99) {
		float seam = 1.0 - smoothstep(0.004, 0.014, abs(x - hp_end));
		fill_col = mix(fill_col, vec3(1.0, 0.98, 0.96), seam * 0.7);
	}

	vec3 final_col = mix(border_col, fill_col, inner_mask);
	COLOR = vec4(final_col, outer_alpha * COLOR.a);
}
