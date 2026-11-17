shader_type canvas_item;
render_mode unshaded;

// Offline candidate: compile/render verification is still pending.
// Separate authored coverage; the flattened reference has no original alpha.
// Sampler declaration/mask structure follows the local Godot dissolve template.
uniform sampler2D source_rgb : source_color, filter_nearest, repeat_disable;
uniform sampler2D geometry_coverage : filter_nearest, repeat_disable;

vec4 covered_texel(vec2 pixel, vec2 extent) {
	vec2 sample_uv = (clamp(pixel, vec2(0.0), extent - vec2(1.0)) + vec2(0.5)) / extent;
	float coverage = texture(geometry_coverage, sample_uv).r;
	vec3 rgb = texture(source_rgb, sample_uv).rgb;
	return vec4(rgb * coverage, coverage);
}

void fragment() {
	vec2 extent = vec2(textureSize(source_rgb, 0));
	vec2 pixel = clamp(UV, vec2(0.0), vec2(1.0)) * extent - vec2(0.5);
	vec2 origin = floor(pixel);
	vec2 fraction = fract(pixel);
	vec4 upper = mix(covered_texel(origin, extent),
		covered_texel(origin + vec2(1.0, 0.0), extent), fraction.x);
	vec4 lower = mix(covered_texel(origin + vec2(0.0, 1.0), extent),
		covered_texel(origin + vec2(1.0, 1.0), extent), fraction.x);
	vec4 covered = mix(upper, lower, fraction.y);
	// Filter only covered metal; hidden flower RGB never contributes to an edge tap.
	vec3 rgb = covered.a > 0.000001 ? covered.rgb / covered.a : vec3(0.0);
	COLOR = vec4(rgb, covered.a);
}
