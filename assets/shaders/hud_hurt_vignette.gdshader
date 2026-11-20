shader_type canvas_item;
render_mode unshaded;

uniform float hurt_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float shield_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	// Elliptical screen-edge distance so all 4 edges glow evenly on 16:9 screens
	float edge_d = length(centered * vec2(0.96, 1.02));
	float vig = smoothstep(0.58, 1.32, edge_d);
	float pulse = 0.92 + 0.08 * sin(TIME * 22.0);

	vec3 crimson = vec3(0.88, 0.08, 0.14);
	vec3 silver_ice = vec3(0.76, 0.92, 1.0);

	float h_a = vig * hurt_intensity * 0.62 * pulse;
	float s_a = vig * shield_intensity * 0.36;
	float total_a = clamp(max(h_a, s_a), 0.0, 0.72);
	vec3 col = mix(silver_ice, crimson, clamp(h_a / max(0.001, h_a + s_a), 0.0, 1.0));
	COLOR = vec4(col, total_a);
}
