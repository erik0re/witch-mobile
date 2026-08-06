shader_type canvas_item;
render_mode unshaded, blend_mix;

/// Soft, noisy blob fill so lava micros read as molten blobs instead of hard squares.
/// Pair with a ColorRect sized larger than the micro cell so edges can overlap neighbors.

uniform float blob_radius : hint_range(0.2, 0.7) = 0.46;
uniform float edge_softness : hint_range(0.02, 0.5) = 0.24;
uniform float noise_amp : hint_range(0.0, 0.4) = 0.17;
uniform float noise_scale : hint_range(1.0, 14.0) = 5.2;
uniform float flow_speed : hint_range(0.0, 3.0) = 0.6;
uniform float aspect_squash : hint_range(0.7, 1.2) = 0.9;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = (UV - vec2(0.5)) * vec2(1.0, aspect_squash);
	float n1 = value_noise(UV * noise_scale + vec2(TIME * flow_speed * 0.33, TIME * flow_speed * 0.21));
	float n2 = value_noise(UV * noise_scale * 2.15 - vec2(TIME * 0.19, TIME * 0.27));
	float n = (n1 + 0.55 * n2) / 1.55;
	float radius = blob_radius + (n - 0.5) * noise_amp;
	float d = length(uv);
	float alpha = 1.0 - smoothstep(radius - edge_softness, radius + edge_softness * 0.4, d);
	if (alpha < 0.02) {
		discard;
	}
	vec3 col = COLOR.rgb;
	col = mix(col * vec3(0.86, 0.55, 0.22), col * vec3(1.18, 0.95, 0.55), n);
	COLOR = vec4(col, COLOR.a * alpha);
}
