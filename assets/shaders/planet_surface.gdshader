shader_type canvas_item;

// Pixel-art quantized 2D planet disc shader matching WorldView & Main Menu craft:
// crisp texel grid, 4-step Bayer-dithered cel shading, sunlit rim, and 1px dark ink outline.

uniform vec4 primary_color : source_color = vec4(0.2, 0.55, 0.42, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.68, 0.64, 0.36, 1.0);
uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.82, 0.96, 1.0);
uniform float seed_offset : hint_range(0.0, 100.0) = 0.0;
uniform float spin_speed : hint_range(0.0, 0.3) = 0.032;
uniform vec2 light_dir = vec2(0.7, -0.5);
uniform float atmosphere_strength : hint_range(0.0, 1.5) = 0.72;
uniform float pixel_res : hint_range(16.0, 64.0) = 32.0;


float hash21(vec2 p) {
	p = fract(p * vec2(234.17, 789.43));
	p += dot(p, p + 33.71);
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
	for (int i = 0; i < 3; i++) {
		value += amp * value_noise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return value;
}


float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return m[idx] / 16.0;
}


void fragment() {
	vec2 px = floor(UV * pixel_res);
	vec2 quv = (px + 0.5) / pixel_res;
	vec2 centered = (quv - 0.5) * 2.0;
	float r = length(centered);

	if (r > 1.0) {
		COLOR = vec4(0.0);
	} else if (r > 0.90) {
		// Crisp 1-pixel warm dark cosmic outline
		COLOR = vec4(0.085, 0.062, 0.095, 1.0);
	} else {
		float nr = r / 0.90;
		float z = sqrt(max(0.0, 1.0 - nr * nr));
		vec3 normal = normalize(vec3(centered.x / 0.90, centered.y / 0.90, z));

		vec2 sphere_uv = vec2(
			atan(centered.x, z) * 1.15 + floor(TIME * spin_speed * 20.0) / 20.0 + seed_offset,
			centered.y * 2.1 + seed_offset * 0.37
		);

		float continent = fbm(sphere_uv * 2.0);
		float detail = fbm(sphere_uv * 3.8 + vec2(3.7, -2.1));
		float mask_val = continent * 0.78 + detail * 0.22;

		vec3 albedo = primary_color.rgb;
		if (mask_val > 0.54) {
			albedo = secondary_color.rgb;
		} else if (mask_val > 0.47 && mask_val <= 0.54) {
			albedo = mix(primary_color.rgb, secondary_color.rgb, 0.5);
		}

		// Crisp polar snow/ice cap band
		if (abs(centered.y) + detail * 0.08 > 0.74) {
			albedo = vec3(0.88, 0.93, 0.98);
		}

		// 4-step quantized directional lighting with subtle 4x4 Bayer dithering!
		vec2 l2 = normalize(light_dir + vec2(0.0001));
		vec3 l3 = normalize(vec3(l2.x, l2.y, 0.65));
		float ndl = max(dot(normal, l3), 0.0);
		float dither = (bayer4(px) - 0.5) * 0.16;
		float lit_v = ndl + dither;

		vec3 shade_tint = vec3(1.0);
		if (lit_v > 0.76) {
			shade_tint = vec3(1.16, 1.12, 0.98);  // sunlit warm highlight
		} else if (lit_v > 0.44) {
			shade_tint = vec3(1.0, 1.0, 1.0);     // midtone
		} else if (lit_v > 0.22) {
			shade_tint = vec3(0.62, 0.58, 0.72);  // cool dusk shadow
		} else {
			shade_tint = vec3(0.32, 0.28, 0.42);  // deep indigo shadow
		}

		vec3 color = albedo * shade_tint;
		// Crisp 1-pixel atmospheric rim highlight on the sunlit crescent
		if (nr > 0.80 && ndl > 0.45) {
			color = mix(color, atmosphere_color.rgb, 0.62 * clamp(atmosphere_strength, 0.3, 1.0));
		}

		COLOR = vec4(color, 1.0);
	}
}
