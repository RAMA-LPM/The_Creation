shader_type canvas_item;

// Procedural 2D planet disc shader with soft directional lighting from the Primordial Core.

uniform vec4 primary_color : source_color = vec4(0.2, 0.55, 0.42, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.68, 0.64, 0.36, 1.0);
uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.82, 0.96, 1.0);
uniform float seed_offset : hint_range(0.0, 100.0) = 0.0;
uniform float spin_speed : hint_range(0.0, 0.3) = 0.035;
uniform vec2 light_dir = vec2(0.7, -0.5);
uniform float atmosphere_strength : hint_range(0.0, 1.5) = 0.72;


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
	for (int i = 0; i < 4; i++) {
		value += amp * value_noise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return value;
}


void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float r = length(centered);
	if (r > 1.0) {
		COLOR = vec4(0.0);
	} else {
		float z = sqrt(max(0.0, 1.0 - r * r));
		vec3 normal = normalize(vec3(centered.x, centered.y, z));

		vec2 sphere_uv = vec2(
			atan(centered.x, z) * 1.15 + TIME * spin_speed + seed_offset,
			centered.y * 2.1 + seed_offset * 0.37
		);

		float continent = fbm(sphere_uv * 2.1);
		float detail = fbm(sphere_uv * 4.2 + vec2(3.7, -2.1));
		float bands = sin((centered.y * 4.5 + detail * 0.85)) * 0.5 + 0.5;

		float mix_mask = smoothstep(0.38, 0.66, continent * 0.78 + bands * 0.22);
		vec3 albedo = mix(primary_color.rgb, secondary_color.rgb, mix_mask);

		// Subtle polar highlight
		float polar = smoothstep(0.76, 0.98, abs(centered.y) + detail * 0.08);
		albedo = mix(albedo, mix(albedo, vec3(0.92, 0.95, 1.0), 0.32), polar);

		// Directional lighting oriented toward the Primordial Core
		vec2 l2 = normalize(light_dir + vec2(0.0001));
		vec3 l3 = normalize(vec3(l2.x, l2.y, 0.65));
		float ndl = max(dot(normal, l3), 0.0);
		float shade = 0.24 + 0.86 * ndl;

		// Atmosphere Fresnel rim on lit crescent
		float fresnel = pow(1.0 - z, 2.8);
		float rim_lit = 0.35 + 0.65 * ndl;
		vec3 color = albedo * shade + atmosphere_color.rgb * fresnel * atmosphere_strength * rim_lit;

		// Smooth circular edge anti-aliasing
		float edge_alpha = 1.0 - smoothstep(0.965, 1.0, r);
		COLOR = vec4(color, edge_alpha);
	}
}
