shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
// 0 = lantern_wave (pulse/flare), 1 = dandelion_bloom, 2 = shadow_dissolve, 3 = beacon_sigil, 4 = sun_nova, 5 = slash_arc, 6 = prism_spark
uniform int effect_mode = 0;
uniform vec4 primary_color : source_color = vec4(1.0, 0.78, 0.32, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.74, 1.0);
uniform float arc_span = 6.283185;
uniform float arc_angle = 0.0;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

float angle_diff(float a, float b) {
	float d = mod(a - b + 3.14159265, 6.2831853) - 3.14159265;
	return abs(d);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 0.99) {
		discard;
	}
	float edge_guard = smoothstep(0.99, 0.84, r);
	float ang = atan(p.y, p.x);
	float t = clamp(progress, 0.0, 1.0);
	float ease = 1.0 - pow(1.0 - t, 3.0);
	float fade = pow(1.0 - t, 1.55);

	vec2 dir = vec2(cos(ang), sin(ang));
	float n_ang = fbm(dir * 2.8 + vec2(seed_offset, t * 1.6));
	float n_fine = vnoise(dir * 7.2 - vec2(t * 2.5, seed_offset * 1.7));

	float alpha = 0.0;
	float hot = 0.0;

	if (effect_mode == 0) {
		// Lantern shockwave: crisp carved golden flame-petal wavefront, transparent interior so enemies stay readable.
		float front = mix(0.16, 0.84, ease) + (n_ang - 0.5) * 0.095;
		float thick = mix(0.095, 0.032, t);
		float wave1 = exp(-pow((r - front) / max(thick, 0.01), 2.0));
		float trail_fill = smoothstep(front - 0.22, front, r) * (1.0 - smoothstep(front, front + 0.03, r));
		float front2 = mix(0.08, 0.62, ease) + (n_fine - 0.5) * 0.06;
		float wave2 = exp(-pow((r - front2) / 0.032, 2.0)) * 0.42;
		float petals = pow(max(0.0, 0.5 + 0.5 * cos(ang * 8.0 + seed_offset + t * 1.8)), 2.4);
		float core_flash = exp(-r * r * mix(9.0, 22.0, t)) * pow(1.0 - t, 2.8);
		alpha = (wave1 * (0.62 + 0.48 * n_fine) + trail_fill * (0.14 + 0.22 * petals) + wave2 + core_flash * 0.65) * fade;
		hot = clamp(wave1 * 0.48 + core_flash * 0.75, 0.0, 0.78);
	} else if (effect_mode == 1) {
		// Dandelion bloom: 6 delicate floral petals + glowing pollen rays.
		float front = mix(0.12, 0.84, ease);
		float petal_wave = pow(max(0.0, cos(ang * 3.0 + seed_offset)), 2.0);
		float petal_r = front * (0.66 + 0.34 * petal_wave);
		float bloom = smoothstep(petal_r + 0.06, petal_r - 0.14, r) * smoothstep(0.08, 0.36, r);
		float rim = exp(-pow((r - petal_r) / 0.045, 2.0)) * (0.55 + 0.55 * petal_wave);
		float mist = (1.0 - smoothstep(0.0, 0.85, r)) * n_ang * 0.28;
		float center_star = exp(-r * r * 14.0) * (1.0 - t);
		alpha = (bloom * 0.34 + rim * 0.78 + mist + center_star * 0.72) * fade;
		hot = clamp(rim * 0.5 + center_star * 0.8, 0.0, 0.75);
	} else if (effect_mode == 2) {
		// Shadow dissolve: swirling evaporating wisps + purification spark.
		float expand = mix(0.16, 0.88, ease);
		float swirl_ang = ang + (1.0 - r) * 2.0 * t;
		float cloud = fbm(vec2(cos(swirl_ang), sin(swirl_ang)) * 3.0 + vec2(seed_offset, t * 2.2));
		float wisp_ring = exp(-pow((r - expand * 0.68) / 0.18, 2.0)) * smoothstep(0.32, 0.80, cloud);
		float burst_rays = pow(max(0.0, 0.5 + 0.5 * sin(ang * 5.0 + cloud * 4.0)), 3.2) * (1.0 - smoothstep(0.0, expand, r));
		float spark = exp(-r * r * 16.0) * pow(1.0 - t, 2.2);
		alpha = (wisp_ring * 0.75 + burst_rays * 0.36 + spark * 0.85) * fade;
		hot = clamp(spark * 0.9 + wisp_ring * 0.3, 0.0, 0.8);
	} else if (effect_mode == 3) {
		// Beacon sigil: diamond lantern rune + crisp 4-point starflare (non-circular!).
		float d_dia = abs(p.x) + abs(p.y);
		float front = mix(0.22, 0.88, ease);
		float dia_ring = exp(-pow((d_dia - front) / 0.055, 2.0));
		float cross_x = exp(-abs(p.y) * 18.0) * exp(-abs(p.x) * 3.0);
		float cross_y = exp(-abs(p.x) * 18.0) * exp(-abs(p.y) * 3.0);
		float star = (cross_x + cross_y) * pow(1.0 - t, 1.7);
		alpha = (dia_ring * (0.65 + 0.35 * n_fine) + star * 0.95) * fade;
		hot = clamp(star * 0.95 + dia_ring * 0.45, 0.0, 0.85);
	} else if (effect_mode == 4) {
		// Solar nova / flare / awaken: fiery corona tendrils + carved solar wave.
		float front = mix(0.12, 0.88, ease) + (n_ang - 0.5) * 0.14;
		float wave = exp(-pow((r - front) / mix(0.14, 0.045, t), 2.0));
		float rays = pow(max(0.0, 0.5 + 0.5 * sin(ang * 10.0 + n_ang * 3.5)), 2.8);
		float corona = (1.0 - smoothstep(0.0, front + 0.06, r)) * (0.20 + 0.55 * rays) * (0.55 + 0.45 * n_fine);
		float sun_core = exp(-r * r * mix(5.5, 14.0, t)) * pow(1.0 - t, 1.8);
		alpha = (wave * 0.88 + corona * 0.46 + sun_core * 0.85) * fade;
		hot = clamp(sun_core * 0.85 + wave * 0.52, 0.0, 0.82);
	} else if (effect_mode == 5) {
		// Mode 5: Crescent slash sweep.
		float ad = angle_diff(ang, arc_angle);
		float half_span = max(arc_span * 0.5, 0.15);
		float in_arc = 1.0 - smoothstep(half_span * 0.62, half_span, ad);
		float sweep_r = mix(0.58, 0.86, ease) + (n_fine - 0.5) * 0.05;
		float blade_thick = mix(0.18, 0.055, t) * (1.0 - ad / max(half_span, 0.01) * 0.65);
		float blade = exp(-pow((r - sweep_r) / max(blade_thick, 0.015), 2.0)) * in_arc;
		float edge_sharp = exp(-pow((r - (sweep_r + blade_thick * 0.35)) / 0.022, 2.0)) * in_arc;
		alpha = (blade * (0.62 + 0.35 * n_ang) + edge_sharp * 0.78) * fade;
		hot = clamp(edge_sharp * 0.9 + blade * 0.45, 0.0, 0.85);
	} else {
		// Mode 6: Prism electric starburst (ZERO circular rings! Pure refracting crystal rays + diagonal spikes).
		float ca = cos(0.785398 + seed_offset);
		float sa = sin(0.785398 + seed_offset);
		vec2 rp = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		float s1 = exp(-abs(p.y) * 20.0) * exp(-abs(p.x) * mix(4.2, 2.0, ease));
		float s2 = exp(-abs(p.x) * 20.0) * exp(-abs(p.y) * mix(4.2, 2.0, ease));
		float s3 = (exp(-abs(rp.y) * 24.0) * exp(-abs(rp.x) * 4.0) + exp(-abs(rp.x) * 24.0) * exp(-abs(rp.y) * 4.0)) * 0.55;
		float core = exp(-r * r * 14.0) * 0.75;
		alpha = (s1 + s2 + s3 + core) * fade;
		hot = clamp((s1 + s2) * 0.55 + core * 0.65, 0.0, 0.72);
	}

	vec3 col = mix(primary_color.rgb, core_color.rgb, hot);
	float out_a = clamp(alpha * edge_guard * primary_color.a * COLOR.a * 0.76, 0.0, 0.88);
	COLOR = vec4(col, out_a);
}
