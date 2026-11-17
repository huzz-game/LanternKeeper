shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_atlas : source_color, filter_linear_mipmap;
uniform sampler2D soil_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bloom_mask : filter_linear, repeat_disable;
uniform vec2 lamp_position = vec2(0.0);
uniform float lamp_radius = 200.0;
uniform float world_size = 2048.0;
uniform float cave = 0.0;
varying vec2 ground_position;

float scatter_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ground_leaf(vec2 point, vec2 extent) {
	vec2 unit = point / extent;
	unit.x /= max(0.22, 1.0 - abs(unit.y) * 0.70);
	return 1.0 - smoothstep(0.62, 1.0, dot(unit, unit));
}

float ground_leaf_group(vec2 point) {
	float leaves = ground_leaf(point - vec2(0.0, -3.0), vec2(2.0, 5.0));
	vec2 left = mat2(vec2(0.64, -0.77), vec2(0.77, 0.64)) * (point - vec2(-3.0, 0.0));
	vec2 right = mat2(vec2(0.50, 0.87), vec2(-0.87, 0.50)) * (point - vec2(3.0, 1.0));
	leaves = max(leaves, ground_leaf(left, vec2(2.0, 4.6)));
	leaves = max(leaves, ground_leaf(right, vec2(1.8, 4.4)));
	return max(leaves, ground_leaf(point - vec2(0.5, 3.0), vec2(1.7, 3.4)));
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
	if (cave < 0.5) {
		// World-anchored ground cover, independent of mature flowers and gameplay counts.
		// Sampling neighboring bloom cells feathers only the low leaf bed across its edge.
		vec2 fringe_offset = vec2(36.0 / world_size, 0.0);
		float near_growth = max(growth, texture(bloom_mask, uv + fringe_offset).r);
		near_growth = max(near_growth, texture(bloom_mask, uv - fringe_offset).r);
		near_growth = max(near_growth, texture(bloom_mask, uv + fringe_offset.yx).r);
		near_growth = max(near_growth, texture(bloom_mask, uv - fringe_offset.yx).r);
		float leaf_bed = smoothstep(0.08, 0.85, near_growth);
		vec2 leaf_patch = floor(p / 37.0);
		float leaf_seed = scatter_hash(leaf_patch + 71.0);
		float placement = scatter_hash(leaf_patch + 137.0);
		float inset = mix(12.0, 16.0, leaf_bed);
		float jitter_range = 37.0 - inset * 2.0;
		vec2 leaf_local = fract(p / 37.0) * 37.0 - vec2(inset + leaf_seed * jitter_range,
			inset + scatter_hash(leaf_patch + 29.0) * jitter_range);
		float leaf_angle = placement * 6.283185;
		leaf_local = mat2(vec2(cos(leaf_angle), -sin(leaf_angle)),
			vec2(sin(leaf_angle), cos(leaf_angle))) * leaf_local;
		leaf_local /= vec2(0.65 + leaf_seed * 0.50, 0.54 + leaf_seed * 0.32)
			* mix(1.0, 1.48, leaf_bed);
		float irregular_band = 0.5 + 0.5
			* sin(p.x * 0.011 + sin(p.y * 0.014) * 2.0) * cos(p.y * 0.008 - p.x * 0.004);
		float density = mix(0.28 + irregular_band * 0.24, 0.94, leaf_bed);
		float present = step(placement, density);
		float cover = ground_leaf_group(leaf_local) * present;
		float contact = ground_leaf_group(leaf_local - vec2(0.0, 1.1)) * present;
		surface = mix(surface, surface * 0.68, contact * 0.55);
		float leaf_face = smoothstep(-7.0, 6.0, -leaf_local.y + leaf_local.x * 0.25);
		vec3 cover_color = mix(vec3(0.095, 0.17, 0.17), vec3(0.19, 0.29, 0.23), leaf_face);
		cover_color += leaf_bed * vec3(0.015, 0.025, 0.005);
		surface = mix(surface, cover_color, cover * mix(0.72, 0.88, leaf_bed));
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
	float boundary = 1.0 - smoothstep(world_size * 0.48, world_size * 0.5,
		max(abs(p.x), abs(p.y)));
	COLOR = vec4(surface * mix(0.4, 1.0, boundary), 1.0);
}
