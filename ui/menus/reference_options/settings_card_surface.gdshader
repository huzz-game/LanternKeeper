// CanvasItem COLOR-preserving surface, adapted from the bundled flash/vignette patterns.
// Local coordinates keep the grain stationary and the inset shadow resolution independent.
shader_type canvas_item;

uniform vec2 card_size = vec2(485.0, 74.0);
uniform float corner_radius = 18.0;
uniform float grain_strength = 0.0035;
uniform float inset_strength = 0.20;

varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec4 surface = COLOR;
	vec2 half_size = card_size * 0.5;
	vec2 q = abs(local_position - half_size) - half_size + vec2(corner_radius);
	float edge_distance = length(max(q, vec2(0.0)))
		+ min(max(q.x, q.y), 0.0) - corner_radius;
	// Keep the original gold outline, antialiasing and external shadow intact.
	float face = (1.0 - step(0.25, max(surface.r, max(surface.g, surface.b))))
		* (1.0 - smoothstep(-2.0, -0.5, edge_distance));
	vec2 uv = local_position / card_size;
	float grain = sin(dot(local_position, vec2(1.73, 2.37)))
		* sin(dot(local_position, vec2(-2.11, 0.91)));
	float weave = sin(uv.x * 13.0 + uv.y * 3.2) * 0.0015;
	float inset = 1.0 - smoothstep(1.0, 9.0, -edge_distance);
	vec3 texture_color = surface.rgb
		+ vec3(0.9, 0.6, 1.0) * (grain * grain_strength + weave);
	texture_color *= 1.0 - inset * inset_strength;
	COLOR = vec4(mix(surface.rgb, texture_color, face), surface.a);
}
