shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.84, 1.0);
uniform vec4 outer_color : source_color = vec4(1.0, 0.62, 0.18, 0.95);
uniform float flow_speed = 4.5;
uniform float turbulence = 0.32;
uniform float intensity = 1.25;
uniform float noise_scale = 3.6;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.x: 0.0 at tail -> 1.0 at projectile head; UV.y: 0.0..1.0 across ribbon width.
	float along = clamp(UV.x, 0.0, 1.0);
	float across = abs(UV.y - 0.5) * 2.0;

	vec2 flow_uv = vec2(along * noise_scale - TIME * flow_speed, UV.y * 2.4);
	float n1 = fbm(flow_uv);
	float n2 = vnoise(vec2(along * noise_scale * 2.2 - TIME * (flow_speed * 1.65), UV.y * 4.2 + 3.1));

	// Tail dissolves into wispy licking flames as along -> 0.
	float tail_fade = smoothstep(0.0, 0.35, along);
	float head_boost = smoothstep(0.55, 1.0, along);
	float wobble = (n1 - 0.5) * turbulence * (1.15 - along * 0.65);
	float dist = across + wobble;

	// Flame body + bright incandescent center filament.
	float body_mask = 1.0 - smoothstep(0.28, 0.96, dist);
	float core_mask = 1.0 - smoothstep(0.0, 0.42, dist);
	float wisp_erode = smoothstep(0.18 + (1.0 - along) * 0.48, 0.78, n1 * 0.7 + n2 * 0.3 + along * 0.35);

	float alpha = body_mask * tail_fade * mix(wisp_erode, 1.0, head_boost * 0.8);
	vec3 col = mix(outer_color.rgb, core_color.rgb, clamp(core_mask * (0.65 + head_boost * 0.45), 0.0, 1.0));
	float final_alpha = clamp(alpha * mix(outer_color.a, core_color.a, core_mask) * COLOR.a, 0.0, 1.0);
	COLOR = vec4(col * COLOR.rgb * intensity, final_alpha);
}
