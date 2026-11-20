shader_type canvas_item;
render_mode unshaded;

// 0 = shadow_bolt (destructible spectral violet wisp), 1 = abyss_orb (indestructible obsidian-crimson eclipse), 2 = star_lance, 3 = lantern_ember
uniform int orb_mode = 0;
uniform vec4 core_color : source_color = vec4(0.95, 0.85, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.68, 0.38, 1.0, 1.0);
uniform float spin_speed = 3.2;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.2);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float t = TIME * spin_speed;
	float swirl = vnoise(vec2(cos(ang + t * 0.6), sin(ang + t * 0.6)) * 2.8 + vec2(r * 3.0 - t, t * 0.4));

	if (orb_mode == 1) {
		// Indestructible Abyss Orb: menacing black-hole core + jagged crimson-gold solar eclipse corona.
		float corona_r = 0.56 + (swirl - 0.5) * 0.22;
		float dark_core = 1.0 - smoothstep(0.32, 0.48, r);
		float hot_rim = exp(-pow((r - 0.48) / 0.09, 2.0)) * (0.85 + 0.45 * swirl);
		float outer_flare = (1.0 - smoothstep(0.45, 0.98, r)) * (0.45 + 0.55 * swirl);
		float spikes = pow(max(0.0, 0.5 + 0.5 * sin(ang * 6.0 - t * 1.8)), 3.0) * (1.0 - smoothstep(0.42, 0.96, r));
		vec3 col = mix(rim_color.rgb, core_color.rgb, clamp(hot_rim + spikes * 0.7, 0.0, 1.0));
		col = mix(col, vec3(0.06, 0.01, 0.05), dark_core * 0.94);
		float a = clamp(dark_core * 0.98 + hot_rim * 1.15 + outer_flare * 0.62 + spikes * 0.45, 0.0, 1.0);
		COLOR = vec4(col, a * COLOR.a);
	} else if (orb_mode == 2) {
		// Star lance / spearhead: elongated glowing crystal diamond.
		vec2 q = vec2(p.x * 1.75, p.y * 0.95);
		float d = abs(q.x) + abs(q.y);
		float body = 1.0 - smoothstep(0.45, 0.92, d);
		float core = 1.0 - smoothstep(0.0, 0.46, d);
		float halo = exp(-r * r * 3.2) * 0.48;
		vec3 col = mix(rim_color.rgb, core_color.rgb, clamp(core + 0.25 * swirl, 0.0, 1.0));
		COLOR = vec4(col * 1.25, clamp((body + halo) * COLOR.a, 0.0, 1.0));
	} else if (orb_mode == 3) {
		// Living lantern fire spirit orb.
		float flame_r = 0.58 + (swirl - 0.5) * 0.26;
		float body = 1.0 - smoothstep(flame_r * 0.45, flame_r + 0.25, r);
		float core = exp(-r * r * 6.5);
		vec3 col = mix(rim_color.rgb, core_color.rgb, clamp(core * 1.2 + swirl * 0.25, 0.0, 1.0));
		COLOR = vec4(col * 1.3, clamp((body * 0.92 + core) * COLOR.a, 0.0, 1.0));
	} else {
		// Mode 0: Destructible Shadow Bolt - wispy luminous lilac-violet phantom flame.
		float wisps = pow(max(0.0, 0.5 + 0.5 * sin(ang * 3.0 + t * 1.6 + r * 3.0)), 1.6);
		float outer = (1.0 - smoothstep(0.22, 0.95, r)) * (0.45 + 0.55 * swirl * wisps);
		float inner = exp(-r * r * 6.2);
		vec3 col = mix(rim_color.rgb, core_color.rgb, clamp(inner * 1.15, 0.0, 1.0));
		float a = clamp(inner * 0.92 + outer * 0.82, 0.0, 1.0);
		COLOR = vec4(col * 1.15, a * COLOR.a);
	}
}
