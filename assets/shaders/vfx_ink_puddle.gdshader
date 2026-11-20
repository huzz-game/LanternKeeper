shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed_offset = 0.0;
uniform vec4 puddle_color : source_color = vec4(0.18, 0.09, 0.30, 0.92);
uniform vec4 rim_color : source_color = vec4(0.68, 0.38, 0.95, 0.85);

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
	// Elliptical top-down ground projection
	vec2 ep = vec2(p.x, p.y * 1.65);
	float r = length(ep);
	float ang = atan(ep.y, ep.x);
	float t = clamp(progress, 0.0, 1.0);
	float spread = smoothstep(0.0, 0.24, t);
	float fade = 1.0 - smoothstep(0.55, 1.0, t);

	float n1 = vnoise(vec2(cos(ang), sin(ang)) * 2.6 + vec2(seed_offset, 1.3));
	float n2 = vnoise(vec2(cos(ang), sin(ang)) * 5.2 + vec2(seed_offset * 2.1, 4.7));
	float edge_r = mix(0.26, 0.86, spread) * (0.76 + 0.24 * n1 + 0.10 * n2);

	float fill = 1.0 - smoothstep(edge_r - 0.09, edge_r + 0.02, r);
	if (fill <= 0.005) {
		discard;
	}
	float rim = smoothstep(edge_r - 0.14, edge_r - 0.02, r) * fill;
	// Subtle glossy slime sheen near top-left of puddle
	float spec = exp(-length(ep - vec2(-0.22, -0.14)) * 6.5) * 0.45 * fill;
	vec3 col = mix(puddle_color.rgb, rim_color.rgb, clamp(rim * 0.65 + spec, 0.0, 1.0));
	COLOR = vec4(col, fill * fade * puddle_color.a * COLOR.a);
}
