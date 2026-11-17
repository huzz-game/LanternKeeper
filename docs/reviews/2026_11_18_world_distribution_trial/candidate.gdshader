shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_atlas : source_color, filter_linear_mipmap;
uniform sampler2D soil_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D low_leaves_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bloom_mask : filter_linear, repeat_disable;
uniform vec2 lamp_position = vec2(0.0);
uniform float lamp_radius = 200.0;
uniform float world_size = 2048.0;
uniform float cave = 0.0;
uniform float boundary_fade : hint_range(0.0, 1.0) = 1.0;
varying vec2 ground_position;

float scatter_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 ground_leaf_sample(vec2 point, float variant) {
	float cell_size = mix(48.0, 64.0, variant);
	// Offset whole rows without deforming the sprite's local coordinates.
	float row = floor(point.y / cell_size);
	vec2 shifted = point - vec2(scatter_hash(vec2(row, variant + 83.0)) * cell_size, 0.0);
	vec2 patch = floor(shifted / cell_size);
	float seed = scatter_hash(patch + variant * 71.0);
	float other = scatter_hash(patch + 29.0);
	float width = mix(18.5 + seed * 15.0, 35.0 + seed * 20.0, variant);
	float inset = width * 0.52;
	vec2 center = vec2(inset) + vec2(scatter_hash(patch + 47.0), other) * (cell_size - inset * 2.0);
	vec2 local = fract(shifted / cell_size) * cell_size - center;
	float angle = (other - 0.5) * 0.24;
	local = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * local;
	vec2 sample_uv = local / vec2(width, width * 0.75) + 0.5;
	float inside = step(0.0, sample_uv.x) * step(sample_uv.x, 1.0)
		* step(0.0, sample_uv.y) * step(sample_uv.y, 1.0);
	// Transparent sprite gutters and an explicit guard prevent neighboring atlas bleed.
	vec2 safe_uv = clamp(sample_uv, vec2(0.002), vec2(0.998));
	vec4 foliage = texture(low_leaves_atlas, vec2((safe_uv.x + variant) * 0.5, safe_uv.y));
	// Stable large-scale density creates clearings and groups, not horizontal bands.
	vec2 group_point = (patch + 0.5) * cell_size / 220.0;
	vec2 group_cell = floor(group_point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(group_point));
	float band = mix(
		mix(scatter_hash(group_cell), scatter_hash(group_cell + vec2(1.0, 0.0)), blend.x),
		mix(scatter_hash(group_cell + vec2(0.0, 1.0)),
			scatter_hash(group_cell + vec2(1.0)), blend.x), blend.y);
	float group_density = smoothstep(0.25, 0.75, band);
	float probability = mix(mix(0.08, 0.78, group_density),
		mix(0.72, 1.0, group_density), variant);
	float present = step(scatter_hash(patch + 137.0), probability);
	foliage.a *= inside * present;
	return foliage;
}

void vertex() {
	ground_position = VERTEX;
}

void fragment() {
	vec2 p = ground_position;
	vec2 uv = (p + world_size * 0.5) / world_size;
	float grain = sin(p.x * 0.071 + sin(p.y * 0.053) * 2.0)
		* sin(p.y * 0.063 + cos(p.x * 0.039));
	vec2 warp = vec2(sin(p.y * 0.043), cos(p.x * 0.051)) * 0.003;
	float growth = texture(bloom_mask, uv + warp).r;
	float meadow = smoothstep(0.2, 0.85, growth + grain * 0.055);
	vec2 tile = fract(p / 512.0) * 0.496 + vec2(0.002, cave * 0.5 + 0.002);
	vec3 source = texture(ground_atlas, tile).rgb;
	vec3 soil = texture(soil_texture, p / 256.0).rgb
		* vec3(0.84, 0.80, 0.73) + vec3(0.018, 0.009, 0.004);
	float light = 1.0 - smoothstep(lamp_radius * 0.45, lamp_radius * 1.18,
		length(p - lamp_position));
	vec3 night_low = mix(vec3(0.105, 0.105, 0.20), vec3(0.035, 0.055, 0.16), cave);
	vec3 night_high = mix(vec3(0.14, 0.14, 0.235), vec3(0.075, 0.12, 0.22), cave);
	vec3 night = mix(night_low, night_high,
		clamp(dot(source, vec3(0.333)) * 2.5, 0.0, 1.0));
	vec3 grass = mix(vec3(0.13, 0.18, 0.15), vec3(0.21, 0.27, 0.18),
		clamp(source.g * 1.7 + grain * 0.12, 0.0, 1.0));
	grass = mix(grass, vec3(0.15, 0.26, 0.34), cave * 0.35);
	vec3 surface = mix(night, grass, meadow * 0.48);
	surface = mix(surface, soil, 0.70 * (1.0 - meadow * 0.20));
	float grit = scatter_hash(floor(p / 2.0));
	surface += (grit - 0.5) * vec3(0.030, 0.027, 0.023);
	if (cave >= 0.5) {
		vec2 patch = floor(p / 48.0);
		float seed = scatter_hash(patch);
		vec2 local = fract(p / 48.0) * 48.0 - vec2(12.0 + seed * 24.0,
			12.0 + scatter_hash(patch + 19.0) * 24.0);
		float angle = seed * 6.283185;
		local = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * local;
		float leaf = 1.0 - smoothstep(0.75, 1.05, length(local / vec2(2.5, 6.0)));
		leaf = max(leaf, 1.0 - smoothstep(0.75, 1.05,
			length((local - vec2(4.0, 3.0)) / vec2(4.5, 2.0))));
		leaf *= step(0.8, seed);
		surface = mix(surface, mix(vec3(0.14, 0.18, 0.15), grass, meadow), leaf * 0.18);
	}
	vec3 soil_light = mix(vec3(0.26, 0.17, 0.045), vec3(0.16, 0.12, 0.05), cave);
	vec3 leaf_light = mix(vec3(0.23, 0.20, 0.07), vec3(0.15, 0.17, 0.05), cave);
	surface += light * mix(soil_light, leaf_light, meadow);
	// A soft lamp-facing core adds warmth without shifting the gameplay light boundary.
	vec2 core_offset = (p - lamp_position - lamp_radius * vec2(0.24, -0.18))
		/ max(lamp_radius, 1.0) / vec2(0.30, 0.19);
	float lamp_core = exp(-dot(core_offset, core_offset));
	surface += lamp_core * light * vec3(0.22, 0.15, 0.045) * (1.0 - cave)
		* mix(1.0, 0.4, meadow);
	if (cave < 0.5) {
		vec2 edge_step = vec2(36.0 / world_size, 0.0);
		float nearby = max(growth, texture(bloom_mask, uv + edge_step).r);
		nearby = max(nearby, texture(bloom_mask, uv - edge_step).r);
		nearby = max(nearby, texture(bloom_mask, uv + edge_step.yx).r);
		nearby = max(nearby, texture(bloom_mask, uv - edge_step.yx).r);
		float leaf_bed = smoothstep(0.08, 0.85, nearby);
		vec3 leaf_tint = mix(vec3(0.50, 0.62, 0.72), vec3(1.03, 0.98, 0.72), light);
		vec4 sparse = ground_leaf_sample(p, 0.0);
		vec4 fringe = ground_leaf_sample(p + vec2(19.0, 13.0), 1.0);
		surface = mix(surface, sparse.rgb * leaf_tint, sparse.a * 0.90);
		surface = mix(surface, fringe.rgb * leaf_tint, fringe.a * leaf_bed * 0.94);
	}
	float boundary = 1.0 - smoothstep(world_size * 0.48, world_size * 0.5,
		max(abs(p.x), abs(p.y)));
	float boundary_shade = mix(0.4, 1.0, boundary);
	COLOR = vec4(surface * mix(1.0, boundary_shade, boundary_fade), 1.0);
}
