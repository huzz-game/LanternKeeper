shader_type canvas_item;

void fragment() {
	vec2 p = UV - vec2(0.5);
	vec2 box_half = vec2(0.35);
	float rr = length(max(abs(p) - box_half, vec2(0.0))) - 0.15;
	float inside = 1.0 - smoothstep(-0.02, 0.02, rr);

	float stripe = smoothstep(0.35, 0.65, sin((UV.x + UV.y) * 26.0) * 0.5 + 0.5);
	vec3 dim_rgb = mix(vec3(0.08, 0.03, 0.04), vec3(0.24, 0.06, 0.07), stripe * 0.45);
	vec4 out_col = vec4(dim_rgb, 0.42);

	float border = smoothstep(-0.10, -0.03, rr) * inside;
	out_col = mix(out_col, vec4(0.95, 0.30, 0.24, 0.86), border * 0.65);

	float dist_center = length(p);
	float d_ring = abs(dist_center - 0.38);
	float in_circle = 1.0 - smoothstep(0.37, 0.40, dist_center);
	float d_slash = abs(p.x - p.y) * 0.70710678;

	float halo_ring = 1.0 - smoothstep(0.048, 0.082, d_ring);
	float halo_slash = (1.0 - smoothstep(0.042, 0.074, d_slash)) * in_circle;
	float halo = clamp(max(halo_ring, halo_slash), 0.0, 1.0);
	out_col = mix(out_col, vec4(0.04, 0.01, 0.02, 0.62), halo * 0.55);

	float ring = 1.0 - smoothstep(0.026, 0.046, d_ring);
	float slash = (1.0 - smoothstep(0.024, 0.042, d_slash)) * in_circle;
	float sym = clamp(max(ring, slash), 0.0, 1.0);
	out_col = mix(out_col, vec4(1.0, 0.34, 0.28, 0.86), sym);

	COLOR = vec4(out_col.rgb, out_col.a * inside);
}
