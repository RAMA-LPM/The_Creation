shader_type canvas_item;

// Pixel-art cosmic indigo-plum backdrop with 4x4 Bayer-dithered nebula bands.
// Quantized to 320x180 (4x4 art pixels at 1280x720) to match WorldView CELL_PX=4!

uniform vec4 void_deep_color : source_color = vec4(0.082, 0.062, 0.125, 1.0);
uniform vec4 void_mid_color : source_color = vec4(0.125, 0.098, 0.195, 1.0);
uniform vec4 nebula_color_a : source_color = vec4(0.17, 0.16, 0.30, 1.0);
uniform vec4 nebula_color_b : source_color = vec4(0.24, 0.13, 0.26, 1.0);
uniform float nebula_intensity : hint_range(0.0, 1.0) = 0.52;
uniform float drift_speed : hint_range(0.0, 0.2) = 0.01;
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
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}


float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}


float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return m[x + y * 4] / 16.0;
}


void fragment() {
	vec2 art_res = vec2(320.0, 180.0);
	vec2 px = floor(UV * art_res);
	vec2 quv = (px + 0.5) / art_res;
	vec2 centered = (quv - 0.5) * vec2(1.6, 1.0);
	float dist_center = length(centered);
	float d = (bayer4(px) - 0.5) * 0.22;

	vec3 base = (dist_center + d < 0.72) ? void_mid_color.rgb : void_deep_color.rgb;

	vec2 drift = vec2(floor(TIME * drift_speed * 24.0) / 24.0, -floor(TIME * drift_speed * 10.0) / 24.0);
	vec2 suv = (quv + parallax_offset) * 3.0;
	float n1 = fbm(suv + drift);
	float n2 = fbm(suv * 1.4 - drift * 0.7 + vec2(5.2, 1.3));

	float band = n1 * 0.65 + n2 * 0.35 + d * nebula_intensity;
	vec3 col = base;
	if (band > 0.62) {
		col = mix(base, nebula_color_b.rgb, 0.85 * nebula_intensity + 0.15);
	} else if (band > 0.49) {
		col = mix(base, nebula_color_a.rgb, 0.85 * nebula_intensity + 0.15);
	}
	COLOR = vec4(col, 1.0);
}
