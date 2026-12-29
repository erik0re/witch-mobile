shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float ring_radius = 0.32;
uniform vec4 tint : source_color = vec4(0.40, 0.92, 0.86, 1.0);

void fragment() {
	if (glow <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = UV - vec2(0.5);
		float dist = abs(length(p) - ring_radius);
		float halo = smoothstep(0.18, 0.0, dist);
		COLOR = vec4(tint.rgb, halo * glow * 0.48);
	}
}
