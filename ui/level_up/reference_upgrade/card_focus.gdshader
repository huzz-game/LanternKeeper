// 贴合卡牌自身雕花边框 Alpha 轮廓的暖金高亮，取代在缩放贴图上错位的 VERTEX 折角。
shader_type canvas_item;

uniform float focus_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec4 focus_color : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform vec2 frame_size = vec2(276.0, 390.0);

varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float unused_guard = frame_size.x * 0.0;
	if (focus_amount > 0.001 && base.a > 0.02) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * (5.5 + unused_guard);
		float a_n = texture(TEXTURE, UV + vec2(0.0, -step_uv.y)).a;
		float a_s = texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a;
		float a_e = texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a;
		float a_w = texture(TEXTURE, UV + vec2(-step_uv.x, 0.0)).a;
		float a_ne = texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y) * 0.707).a;
		float a_nw = texture(TEXTURE, UV + vec2(-step_uv.x, -step_uv.y) * 0.707).a;
		float a_se = texture(TEXTURE, UV + vec2(step_uv.x, step_uv.y) * 0.707).a;
		float a_sw = texture(TEXTURE, UV + vec2(-step_uv.x, step_uv.y) * 0.707).a;
		float min_neighbor = min(min(min(a_n, a_s), min(a_e, a_w)), min(min(a_ne, a_nw), min(a_se, a_sw)));
		float rim = smoothstep(0.04, 0.82, base.a - min_neighbor);
		vec3 lifted = base.rgb * (1.0 + 0.13 * focus_amount);
		base.rgb = mix(lifted, focus_color.rgb, clamp(rim * 0.85 * focus_amount, 0.0, 0.92));
	}
	COLOR = base * canvas_tint;
}
