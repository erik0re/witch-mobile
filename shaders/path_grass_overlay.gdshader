shader_type canvas_item;
render_mode unshaded;

/// Path grass fringe: keep the overlay silhouette, paint filler-ground stripes.

uniform vec4 base_color : source_color = vec4(0.3724, 0.682733, 0.387003, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.388235, 0.721569, 0.392157, 1.0);
uniform float seed = 17.0;
uniform float stripe_freq = 0.03;
uniform float stripe_thickness = 0.5;
uniform float stripe_edge_soft = 0.15;
uniform float stripe_angle_deg = 12.0;
uniform float stripe_bend_freq = 0.028;
uniform float stripe_bend_amp = 0.20;
uniform float edge_noise_scale = 0.22;
uniform float edge_noise_amp = 0.1;
uniform float edge_noise_fine_scale = 0.55;
uniform float edge_noise_fine_amp = 0.14;
uniform float alpha_threshold = 0.05;

varying vec2 world_xy;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33 + seed * 0.17);
	return fract((p3.x + p3.y) * p3.z);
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

vec3 ground_color_at(vec2 xy) {
	float angle = radians(stripe_angle_deg);
	float axis = xy.x * sin(angle) + xy.y * cos(angle);
	float bend = sin(xy.x * stripe_bend_freq + seed * 0.31) * stripe_bend_amp
		+ sin(xy.y * stripe_bend_freq * 0.85 + seed * 0.19) * (stripe_bend_amp * 0.55);
	float n_big = value_noise(xy * edge_noise_scale + vec2(seed * 0.41, seed * 0.17)) * 2.0 - 1.0;
	float n_fine = value_noise(xy * edge_noise_fine_scale + vec2(11.3, 7.9) + seed) * 2.0 - 1.0;
	float jagged = n_big * edge_noise_amp + n_fine * edge_noise_fine_amp;
	axis += jagged / max(stripe_freq, 0.001);
	float phase = axis * stripe_freq + bend;
	float wave01 = 0.5 + 0.5 * sin(phase);
	float duty = clamp(stripe_thickness, 0.0, 0.9);
	float edge = 1.0 - duty;
	float soft = clamp(stripe_edge_soft, 0.0, 0.45);
	float stripe_mask = smoothstep(edge - soft, edge + soft, wave01);
	float alt_dark = mod(floor(phase / TAU), 2.0);
	vec3 dark_a = base_color.rgb;
	vec3 dark_b = base_color.rgb * 0.95;
	return mix(mix(dark_a, dark_b, alt_dark), stripe_color.rgb, stripe_mask);
}

void vertex() {
	/// Map-local pixels — same space as ForestFillerGround.
	world_xy = VERTEX;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < alpha_threshold) {
		discard;
	}
	COLOR = vec4(ground_color_at(world_xy), tex.a);
}
