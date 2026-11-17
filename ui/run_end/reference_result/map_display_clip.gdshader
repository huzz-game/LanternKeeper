shader_type canvas_item;

// Display-only inner corner clip; the SubViewport export stays rectangular and complete.
uniform float corner_radius_texels = 17.0;

void fragment() {
	vec2 extent = vec2(textureSize(TEXTURE, 0));
	float radius = min(corner_radius_texels, min(extent.x, extent.y) * 0.5);
	vec2 delta = abs(UV * extent - extent * 0.5) - extent * 0.5 + vec2(radius);
	float distance_to_corner = length(max(delta, vec2(0.0)))
		+ min(max(delta.x, delta.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-0.5, 0.5, distance_to_corner);
}
