// Local-coordinate alpha mask. Atlas UVs remain unchanged for all approved portraits.
shader_type canvas_item;

uniform vec2 rect_size = vec2(120.0, 124.0);
uniform float corner_radius = 22.0;
varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 half_size = rect_size * 0.5;
	float radius = min(corner_radius, min(half_size.x, half_size.y));
	vec2 q = abs(local_position - half_size) - half_size + vec2(radius);
	float distance_to_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float feather = max(fwidth(distance_to_edge), 0.001);
	COLOR.a *= 1.0 - smoothstep(-feather, 0.0, distance_to_edge);
}
