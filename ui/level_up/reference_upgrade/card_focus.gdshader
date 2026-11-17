// Small focus brackets in the card's existing corner margin; no texture-wide lift.
shader_type canvas_item;

uniform float focus_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec4 focus_color : source_color = vec4(1.0, 0.86, 0.4, 1.0);
uniform vec2 frame_size = vec2(300.0, 440.0);

varying vec2 card_position;
varying vec4 canvas_tint;

void vertex() {
	card_position = VERTEX;
	canvas_tint = COLOR;
}

void fragment() {
	vec2 corner = min(card_position, frame_size - card_position);
	vec2 horizontal = abs(corner - vec2(16.0, 9.0)) - vec2(7.0, 1.0);
	vec2 vertical = abs(corner - vec2(9.0, 16.0)) - vec2(1.0, 7.0);
	float edge = min(max(horizontal.x, horizontal.y), max(vertical.x, vertical.y));
	float outline = 1.0 - smoothstep(1.0, 2.0, edge);
	float stroke = 1.0 - smoothstep(-0.5, 0.5, edge);
	vec3 marker = mix(vec3(0.12, 0.065, 0.025), focus_color.rgb, stroke);
	float amount = outline * focus_amount * focus_color.a;
	COLOR.rgb = mix(COLOR.rgb, marker * canvas_tint.rgb, amount);
	// The existing atlas margin is transparent: give only the marker its own alpha.
	COLOR.a = max(COLOR.a, amount * canvas_tint.a);
}
