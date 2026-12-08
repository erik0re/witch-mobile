shader_type canvas_item;
render_mode unshaded, blend_mix;

/// Full-screen lava fill: wavy surface line, convection warp, rising bubbles.
/// Samples TEXTURE only — no screen read, so clip_contents stays reliable.

uniform float flow_speed : hint_range(0.0, 2.0) = 0.42;
uniform float warp_strength : hint_range(0.0, 0.05) = 0.011;
uniform float bubble_speed : hint_range(0.0, 4.0) = 0.85;
uniform float bubble_amount : hint_range(0.0, 1.0) = 0.55;
uniform float glow_strength : hint_range(0.0, 0.6) = 0.22;
uniform vec4 hot_tint : source_color = vec4(1.0, 0.78, 0.32, 1.0);
/// Mean surface in fill UV (0 = top of screen). Lava is drawn below this + wave.
uniform float surface_uv_y : hint_range(0.0, 1.5) = 1.0;
uniform float wave_amp_uv : hint_range(0.0, 0.08) = 0.012;
uniform float wave_speed : hint_range(0.0, 4.0) = 1.15;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float surface_offset(float x) {
	float t = TIME * wave_speed;
	return sin(x * 17.0 + t)
		* 0.52
		+ sin(x * 29.0 - t * 0.71 + 1.3) * 0.28
		+ sin(x * 8.0 + t * 0.37 + 2.1) * 0.20;
}

void fragment() {
	float snap = max(TEXTURE_PIXEL_SIZE.y, 0.002);
	float wave = surface_offset(UV.x) * wave_amp_uv;
	float surface = floor((surface_uv_y + wave) / snap + 0.5) * snap;
	float y = floor(UV.y / snap + 0.5) * snap;
	if (y + snap * 0.25 < surface) {
		discard;
	}

	float t = TIME * flow_speed;
	vec2 warp = vec2(
		sin((UV.y * 16.0) + (t * 1.65)) * cos((UV.x * 8.5) - t) * warp_strength,
		cos((UV.x * 13.0) - (t * 1.2)) * sin((UV.y * 10.0) + (t * 0.75)) * warp_strength
	);

	vec2 grid = UV * vec2(5.5, 9.0);
	grid.y -= TIME * bubble_speed;
	vec2 cell = floor(grid);
	vec2 local = fract(grid) - vec2(0.5);
	float rnd = hash(cell);
	vec2 center = vec2(rnd - 0.5, hash(cell + vec2(3.1, 7.7)) - 0.5) * 0.28;
	float life = fract(rnd + TIME * (0.35 + rnd * 0.25));
	float pop = smoothstep(0.0, 0.18, life) * (1.0 - smoothstep(0.55, 1.0, life));
	float present = step(1.0 - bubble_amount, rnd);
	float d = length(local - center);
	float bubble = present * pop * (1.0 - smoothstep(0.08, 0.28, d));
	vec2 bubble_warp = normalize(local - center + vec2(0.001)) * bubble * 0.008;

	vec2 sample_uv = clamp(UV + warp + bubble_warp, TEXTURE_PIXEL_SIZE, vec2(1.0) - TEXTURE_PIXEL_SIZE);
	sample_uv = (floor(sample_uv / TEXTURE_PIXEL_SIZE) + 0.5) * TEXTURE_PIXEL_SIZE;

	vec4 tex = texture(TEXTURE, sample_uv);
	if (tex.a < 0.01) {
		discard;
	}

	float shimmer = 0.5 + 0.5 * sin((TIME * 2.6) + (UV.x * 18.0) + (UV.y * 11.0));
	float glow = (shimmer * 0.45 + bubble * 1.15) * glow_strength;
	float rim = 1.0 - smoothstep(0.0, max(wave_amp_uv * 1.6, snap * 2.0), UV.y - surface);
	vec3 color = mix(tex.rgb, hot_tint.rgb, glow + rim * 0.28);
	COLOR = vec4(color, tex.a);
}
