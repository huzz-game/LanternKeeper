shader_type canvas_item;
render_mode unshaded;

uniform bool reverse_direction = false;
uniform float rule_width = 208.0;
varying float local_x;

void vertex() {
	local_x = VERTEX.x;
}

void fragment() {
	float amount = clamp(local_x / rule_width, 0.0, 1.0);
	if (reverse_direction) {
		amount = 1.0 - amount;
	}
	COLOR.a *= smoothstep(0.0, 0.8, amount);
}
