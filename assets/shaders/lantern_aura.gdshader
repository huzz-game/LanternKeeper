shader_type canvas_item;
render_mode unshaded;
uniform float pulse = 0.0;
uniform float intensity = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float angle = atan(p.y, p.x);
	float rim = exp(-pow((d - 0.865) * 80.0, 2.0));
	float breaks = pow(max(0.0, sin(angle * 4.0 + pulse * 0.3)), 12.0);
	float core = pow(max(0.0, 1.0 - d), 2.0) * 0.35;
	float haze = (1.0 - smoothstep(0.65, 1.0, d)) * 0.12;
	COLOR = vec4(1.0, 0.75, 0.30, (core + haze + rim * breaks * 0.45) * intensity);
}
