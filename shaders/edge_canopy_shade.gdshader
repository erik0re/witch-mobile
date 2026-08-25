shader_type canvas_item;
#include "res://shaders/pixel_outline_lib.gdshaderinc"

// Multiplies canopy RGB toward a shady tint while keeping texture detail/alpha.
// Also draws the same soft 1px rim used on borderless treetops.
uniform vec4 shade_color : source_color = vec4(0.38, 0.44, 0.36, 1.0);
uniform float shade_amount : hint_range(0.0, 1.0) = 0.55;
uniform vec4 outline_color : source_color = vec4(0.34, 0.24, 0.16, 0.58);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
uniform float outline_shade : hint_range(0.2, 1.0) = 0.58;
uniform float outline_mix : hint_range(0.0, 1.0) = 0.16;
uniform float inner_edge : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 neighbor = outline_best_neighbor(TEXTURE, UV, px);
	bool is_outline = tex.a < alpha_threshold && neighbor.a >= alpha_threshold;
	if (!is_outline && tex.a < alpha_threshold) {
		discard;
	}
	if (is_outline) {
		vec3 shaded_n = mix(neighbor.rgb, neighbor.rgb * shade_color.rgb, shade_amount);
		COLOR = soften_outline(vec4(shaded_n, neighbor.a), outline_color, outline_shade, outline_mix);
	} else {
		vec3 shaded = mix(tex.rgb, tex.rgb * shade_color.rgb, shade_amount);
		COLOR = vec4(shaded, tex.a * shade_color.a);
		if (inner_edge > 0.001 && outline_min_neighbor_alpha(TEXTURE, UV, px) < alpha_threshold) {
			COLOR.rgb *= mix(1.0, outline_shade, inner_edge);
		}
	}
}
