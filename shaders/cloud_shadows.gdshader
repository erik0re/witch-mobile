shader_type canvas_item;
render_mode unshaded, blend_mix;

// Wide ovals with large-scale edge lumps. World-space; camera clips to view.

const int MAX_CLOUDS = 8;

uniform float shadow_strength : hint_range(0.0, 0.6) = 0.22;
uniform float softness : hint_range(0.02, 0.5) = 0.18;
uniform float oval_squash : hint_range(1.0, 2.0) = 1.28;
uniform float chunk_scale : hint_range(0.35, 2.5) = 0.72;
uniform float chunk_amp : hint_range(0.0, 0.6) = 0.26;
uniform vec2 world_origin = vec2(0.0, 0.0);
uniform vec2 world_size = vec2(320.0, 384.0);
uniform vec4 shadow_color : source_color = vec4(0.10, 0.12, 0.16, 1.0);
uniform int cloud_count = 0;
uniform vec2 cloud_centers[8];
uniform float cloud_radii[8];

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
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

float chunk_noise(vec2 p) {
	// Two very coarse octaves — big lobes, not sparkle.
	float n = value_noise(p);
	n = n * 0.72 + value_noise(p * 1.65 + 9.2) * 0.28;
	return n * 2.0 - 1.0;
}

void fragment() {
	vec2 world = world_origin + UV * world_size;
	float soft = clamp(softness, 0.02, 0.95);
	float squash = max(oval_squash, 1.0);
	float mask = 0.0;
	int n = clamp(cloud_count, 0, MAX_CLOUDS);
	for (int i = 0; i < MAX_CLOUDS; i++) {
		if (i >= n) {
			break;
		}
		float r = max(cloud_radii[i], 0.01);
		vec2 local = world - cloud_centers[i];
		local.y *= squash;
		float d = length(local);
		float lumps = chunk_noise(local / max(r * chunk_scale, 1.0) + cloud_centers[i] * 0.003);
		float edge = r * (1.0 + lumps * chunk_amp);
		float inner = edge * (1.0 - soft);
		float blob = 1.0 - smoothstep(inner, edge, d);
		mask = max(mask, blob);
	}
	COLOR = vec4(shadow_color.rgb, mask * shadow_strength);
}
