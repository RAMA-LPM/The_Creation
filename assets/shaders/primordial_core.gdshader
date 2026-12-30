shader_type canvas_item;

// Glowing pulsing energy core at the center of the Primordial Void.

uniform vec4 core_inner_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform vec4 core_mid_color : source_color = vec4(0.42, 0.68, 1.0, 1.0);
uniform vec4 core_outer_color : source_color = vec4(0.28, 0.36, 0.78, 1.0);
uniform float pulse_speed : hint_range(0.2, 4.0) = 1.35;


void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float r = length(centered);
	float angle = atan(centered.y, centered.x);

	float pulse = 0.92 + 0.08 * sin(TIME * pulse_speed);
	float inner_orb = exp(-r * r * 30.0 / pulse);
	float corona = exp(-r * r * 6.5) * (0.85 + 0.15 * sin(TIME * pulse_speed * 0.7));
	float halo = exp(-r * 3.1) * 0.42;

	float rays = pow(abs(sin(angle * 4.0 + TIME * 0.22)), 6.0);
	float ray_mask = exp(-r * 3.4) * smoothstep(0.08, 0.28, r) * rays * 0.32;

	vec3 col = core_outer_color.rgb * (halo + ray_mask)
		+ core_mid_color.rgb * corona * 0.95
		+ core_inner_color.rgb * inner_orb * 1.2;

	float alpha = clamp(inner_orb + corona * 0.78 + halo + ray_mask, 0.0, 1.0);
	alpha *= smoothstep(1.0, 0.78, r);
	COLOR = vec4(col, alpha);
}
