// Adapted from the bundled MIT/Apache Godot flash template; per-scene material.
shader_type canvas_item;
instance uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.84, 1.0);
instance uniform float edge_light : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 base = COLOR;
	vec2 offset = TEXTURE_PIXEL_SIZE * 12.0;
	float edge = max(max(texture(TEXTURE, UV + vec2(offset.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(offset.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, offset.y)).a,
		texture(TEXTURE, UV - vec2(0.0, offset.y)).a));
	float rim = max(0.0, edge - base.a) * edge_light;
	base.rgb = mix(base.rgb, vec3(1.0, 0.72, 0.30), rim);
	base.a = max(base.a, rim);
	COLOR = vec4(mix(base.rgb, flash_color.rgb, flash_amount), base.a);
}
