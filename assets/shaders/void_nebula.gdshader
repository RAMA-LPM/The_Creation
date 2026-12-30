shader_type canvas_item;

// Subtle cosmic Void backdrop with restrained drifting nebula clouds.

uniform vec4 void_deep_color : source_color = vec4(0.02, 0.028, 0.055, 1.0);
uniform vec4 void_mid_color : source_color = vec4(0.045, 0.062, 0.12, 1.0);
uniform vec4 nebula_color_a : source_color = vec4(0.11, 0.19, 0.36, 1.0);
uniform vec4 nebula_color_b : source_color = vec4(0.16, 0.10, 0.28, 1.0);
uniform float nebula_intensity : hint_range(0.0, 1.0) = 0.42;
uniform float drift_speed : hint_range(0.0, 0.2) = 0.015;
uniform vec2 parallax_offset = vec2(0.0, 0.0);


float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}


float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);

	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));

	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}


float fbm(vec2 p) {
	float value = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amp * value_noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return value;
}


void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - 0.5) * vec2(1.6, 1.0);
	float dist_center = length(centered);

	vec3 base = mix(void_mid_color.rgb, void_deep_color.rgb, clamp(dist_center * 1.15, 0.0, 1.0));

	vec2 drift = vec2(TIME * drift_speed, -TIME * drift_speed * 0.45);
	vec2 sample_uv = (uv + parallax_offset) * 3.1;
	float n1 = fbm(sample_uv + drift);
	float n2 = fbm(sample_uv * 1.45 - drift * 0.7 + vec2(5.2, 1.3));

	float cloud_a = smoothstep(0.42, 0.85, n1);
	float cloud_b = smoothstep(0.46, 0.88, n2);

	vec3 nebula = nebula_color_a.rgb * cloud_a * 0.65 + nebula_color_b.rgb * cloud_b * 0.55;
	float vignette = smoothstep(1.28, 0.25, dist_center);

	vec3 final_col = base + nebula * nebula_intensity * (0.45 + 0.55 * vignette);
	COLOR = vec4(final_col, 1.0);
}
