// Local title tint: retains glyph alpha and the Label outline/shadow colors.
// Derived from the skill CanvasItem color-preserving template; no screen reads.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 upper_tint : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform vec4 lower_tint : source_color = vec4(0.91, 0.51, 0.38, 1.0);
uniform float gradient_top = 22.0;
uniform float gradient_height = 38.0;
varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float amount = clamp((local_y - gradient_top) / gradient_height, 0.0, 1.0);
	vec3 tint = mix(upper_tint.rgb, lower_tint.rgb, amount);
	COLOR = vec4(COLOR.rgb * tint, COLOR.a);
}
