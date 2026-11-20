shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed_offset = 0.0;
uniform vec4 primary_color : source_color = vec4(1.0, 0.86, 0.44, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.99, 0.92, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 0.98) {
		discard;
	}
	float t = clamp(progress, 0.0, 1.0);
	float ease = 1.0 - pow(1.0 - t, 2.8);
	float fade = pow(1.0 - t, 1.7);
	float ang = atan(p.y, p.x);

	// Soft painterly star-flare with FBM-broken wisps (no rigid geometric circles or stick lines)
	float ca = cos(seed_offset);
	float sa = sin(seed_offset);
	vec2 rp = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
	float streak_a = exp(-abs(rp.y) * mix(10.0, 18.0, t)) * exp(-abs(rp.x) * mix(3.2, 1.7, ease));
	float streak_b = exp(-abs(rp.x) * mix(12.0, 20.0, t)) * exp(-abs(rp.y) * mix(3.8, 2.1, ease)) * 0.72;
	float n = vnoise(vec2(cos(ang), sin(ang)) * 4.5 + vec2(seed_offset, t * 3.0));
	float wisp_front = mix(0.14, 0.76, ease) + (n - 0.5) * 0.16;
	float wisp = exp(-pow((r - wisp_front) / 0.14, 2.0)) * smoothstep(0.32, 0.85, n) * 0.58;
	float hot_core = exp(-r * r * mix(8.0, 22.0, t)) * pow(1.0 - t, 1.5);
	float edge_soft = smoothstep(0.98, 0.76, r);

	float alpha = (streak_a + streak_b + wisp + hot_core * 1.15) * fade * edge_soft;
	float hot = clamp(hot_core * 0.95 + (streak_a + streak_b) * 0.45, 0.0, 0.92);
	vec3 col = mix(primary_color.rgb, core_color.rgb, hot);
	COLOR = vec4(col, clamp(alpha * primary_color.a * COLOR.a, 0.0, 0.92));
}
