shader_type canvas_item;
// 通用 Alpha 轮廓贴合高亮：在贴图自身 Alpha 边缘生成贴身暖金呼吸轮廓光，不产生生硬矩形外框。

uniform float focus_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec4 focus_color : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform float rim_texels : hint_range(1.0, 10.0, 0.5) = 5.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (focus_amount > 0.001 && base.a > 0.02) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * rim_texels;
		float a_n = texture(TEXTURE, UV + vec2(0.0, -step_uv.y)).a;
		float a_s = texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a;
		float a_e = texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a;
		float a_w = texture(TEXTURE, UV + vec2(-step_uv.x, 0.0)).a;
		float a_ne = texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y) * 0.707).a;
		float a_nw = texture(TEXTURE, UV + vec2(-step_uv.x, -step_uv.y) * 0.707).a;
		float a_se = texture(TEXTURE, UV + vec2(step_uv.x, step_uv.y) * 0.707).a;
		float a_sw = texture(TEXTURE, UV + vec2(-step_uv.x, step_uv.y) * 0.707).a;
		float min_neighbor = min(min(min(a_n, a_s), min(a_e, a_w)), min(min(a_ne, a_nw), min(a_se, a_sw)));
		float pulse = 0.88 + 0.12 * sin(TIME * 4.2);
		float rim = smoothstep(0.05, 0.85, base.a - min_neighbor);
		vec3 lifted = base.rgb * (1.0 + 0.12 * focus_amount * pulse);
		base.rgb = mix(lifted, focus_color.rgb, clamp(rim * 0.82 * focus_amount * pulse, 0.0, 0.9));
	}
	COLOR = base * COLOR;
}
