shader_type canvas_item;
render_mode unshaded;

// 敌方暗影/夜魇专用尾焰着色器（普通 Alpha 混合，非 blend_add）：
// 以吞光的漆黑/深暗内芯遮蔽战场暖光，外缘勾勒刺目猩红或暗蚀紫红危险描边，
// 与我方加法混合的暖金发光尾焰形成绝对明暗反转与阵营隔离。
uniform vec4 core_color : source_color = vec4(0.04, 0.015, 0.06, 0.96);
uniform vec4 rim_color : source_color = vec4(0.92, 0.12, 0.18, 0.95);
uniform float flow_speed = 5.4;
uniform float turbulence = 0.42;
uniform float noise_scale = 4.0;
uniform float rim_boost = 1.25;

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
	float along = clamp(UV.x, 0.0, 1.0);
	float across = abs(UV.y - 0.5) * 2.0;

	vec2 flow_uv = vec2(along * noise_scale - TIME * flow_speed, UV.y * 2.6);
	float n1 = fbm(flow_uv);
	float n2 = vnoise(vec2(along * noise_scale * 2.4 - TIME * (flow_speed * 1.5), UV.y * 4.5 + 2.7));

	float tail_fade = smoothstep(0.0, 0.36, along);
	float head_boost = smoothstep(0.50, 1.0, along);
	float wobble = (n1 - 0.5) * turbulence * (1.2 - along * 0.55);
	float dist = across + wobble;

	// Outer danger rim + opaque pitch-black swallowing core.
	float body_mask = 1.0 - smoothstep(0.42, 0.96, dist);
	float core_mask = 1.0 - smoothstep(0.0, 0.52, dist);
	float rim_band = clamp(body_mask - core_mask * 0.88, 0.0, 1.0);
	float wisp_erode = smoothstep(0.16 + (1.0 - along) * 0.52, 0.76, n1 * 0.68 + n2 * 0.32 + along * 0.34);

	float alpha = body_mask * tail_fade * mix(wisp_erode, 1.0, head_boost * 0.85);
	vec3 col = mix(rim_color.rgb * rim_boost, core_color.rgb, clamp(core_mask * (0.78 + head_boost * 0.22), 0.0, 1.0));
	col += rim_color.rgb * rim_band * 0.45 * head_boost;
	float final_alpha = clamp(alpha * mix(rim_color.a, core_color.a, core_mask) * COLOR.a, 0.0, 0.96);
	COLOR = vec4(col, final_alpha);
}
