shader_type canvas_item;

// Pixel-art radiant golden-ivory Primordial Core with tapered compass starburst rays.

uniform vec4 core_inner_color : source_color = vec4(1.0, 0.98, 0.84, 1.0);
uniform vec4 core_mid_color : source_color = vec4(0.98, 0.80, 0.32, 1.0);
uniform vec4 core_outer_color : source_color = vec4(0.84, 0.44, 0.16, 1.0);
uniform float pulse_speed : hint_range(0.2, 4.0) = 1.4;
uniform float pixel_res : hint_range(24.0, 72.0) = 48.0;


void fragment() {
	vec2 px = floor(UV * pixel_res);
	vec2 quv = (px + 0.5) / pixel_res;
	vec2 centered = (quv - 0.5) * 2.0;
	float r = length(centered);
	float pulse_step = floor((sin(TIME * pulse_speed) * 0.5 + 0.5) * 3.0) / 3.0;
	float pr = r - (pulse_step - 0.5) * 0.04;

	float ax = abs(centered.x);
	float ay = abs(centered.y);
	// Tapered cardinal compass spikes (wide near core, razor 1px tip outward!)
	float ray_len = 0.78 + pulse_step * 0.10;
	bool h_spike = ax < ray_len && ay < (1.0 - ax / ray_len) * 0.14;
	bool v_spike = ay < ray_len && ax < (1.0 - ay / ray_len) * 0.14;
	bool diag_spike = (abs(ax - ay) < 0.042) && (r < 0.44 + pulse_step * 0.05);

	if (pr < 0.15) {
		COLOR = vec4(core_inner_color.rgb, 1.0);
	} else if (pr < 0.25) {
		COLOR = vec4(mix(core_inner_color.rgb, core_mid_color.rgb, 0.55), 1.0);
	} else if (pr < 0.34 || h_spike || v_spike) {
		COLOR = vec4(mix(core_mid_color.rgb, core_inner_color.rgb, 0.25), 0.96);
	} else if (pr < 0.50 || diag_spike) {
		COLOR = vec4(core_outer_color.rgb, 0.55);
	} else if (pr < 0.74) {
		float checker = mod(px.x + px.y, 2.0);
		COLOR = checker < 0.5 ? vec4(0.58, 0.30, 0.32, 0.26) : vec4(0.0);
	} else {
		COLOR = vec4(0.0);
	}
}
