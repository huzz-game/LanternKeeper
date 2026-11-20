shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 shield_color : source_color = vec4(1.0, 0.86, 0.46, 0.92);
uniform vec4 radiant_color : source_color = vec4(0.62, 0.98, 0.94, 0.92);
uniform float radiant_mix : hint_range(0.0, 1.0) = 0.0;
uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float t = TIME;

	// Fresnel glass-lantern dome rim + rotating light caustic shimmer.
	float fresnel = pow(smoothstep(0.32, 0.94, r), 2.4) * (1.0 - smoothstep(0.92, 1.0, r));
	float rim_sharp = exp(-pow((r - 0.90) / 0.045, 2.0));
	float shimmer = pow(max(0.0, 0.5 + 0.5 * sin(ang * 4.0 - t * 2.4 + r * 4.0)), 2.2);
	float dome_sheen = pow(max(0.0, 1.0 - length(p - vec2(-0.28, -0.32)) * 1.55), 3.0) * 0.35;

	// Subtle charge-ratio sweep when radiant shield is partially charged.
	float norm_ang = fract((ang + 1.5707963) / 6.2831853);
	float arc_boost = mix(0.45, 1.0, step(norm_ang, clamp(fill_ratio, 0.05, 1.0)));

	vec3 base_col = mix(shield_color.rgb, radiant_color.rgb, radiant_mix);
	vec3 col = mix(base_col, vec3(1.0, 0.99, 0.92), clamp(rim_sharp * shimmer * 0.65 + dome_sheen, 0.0, 1.0));
	float a = (fresnel * (0.45 + 0.35 * shimmer) + rim_sharp * (0.55 + 0.45 * shimmer) * arc_boost + dome_sheen) * COLOR.a;
	COLOR = vec4(col, clamp(a, 0.0, 0.9));
}
