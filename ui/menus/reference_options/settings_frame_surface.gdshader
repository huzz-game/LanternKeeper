// Preserve the original border at one scale; replace its baked interior with clean grain.
shader_type canvas_item;

uniform sampler2D grain_texture : source_color, filter_linear;
uniform vec2 frame_size = vec2(959.23444976, 448.37407014);
uniform vec2 source_size = vec2(1253.0, 586.0);
uniform vec4 inner_rect = vec4(15.0, 13.0, 1223.0, 556.0);
uniform float inner_radius = 78.0;

varying vec2 local_position;
varying vec4 canvas_tint;

void vertex() {
	local_position = VERTEX;
	canvas_tint = COLOR;
}

void fragment() {
	vec2 normalized = local_position / frame_size;
	vec2 point = normalized * source_size;
	vec2 half_size = inner_rect.zw * 0.5;
	vec2 q = abs(point - inner_rect.xy - half_size) - half_size + vec2(inner_radius);
	float distance = length(max(q, vec2(0.0)))
		+ min(max(q.x, q.y), 0.0) - inner_radius;
	float interior = 1.0 - smoothstep(-1.0, 1.0, distance);
	vec2 grain_position = (point - vec2(1.0)) / vec2(1251.0, 584.0);
	vec2 grain_uv = (vec2(1080.0, 715.0) + grain_position * vec2(240.0, 51.0))
		/ vec2(1672.0, 941.0);
	vec4 grain = texture(grain_texture, grain_uv) * canvas_tint;
	COLOR = mix(COLOR, grain, interior);
}
