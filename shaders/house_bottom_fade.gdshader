shader_type canvas_item;
#include "res://shaders/pixel_outline_lib.gdshaderinc"

// House sprite: soft 1px alpha outline, optional fade on the bottom texel rows
// (hobbit grass fringe). fade_rows <= 0 disables the fade.

uniform vec4 outline_color : source_color = vec4(0.34, 0.24, 0.16, 0.58);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
uniform float fade_rows : hint_range(0.0, 64.0) = 0.0;
uniform float bottom_alpha : hint_range(0.0, 1.0) = 0.2;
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
	vec4 color;
	if (is_outline) {
		color = soften_outline(neighbor, outline_color, outline_shade, outline_mix);
	} else {
		color = tex;
		if (inner_edge > 0.001 && outline_min_neighbor_alpha(TEXTURE, UV, px) < alpha_threshold) {
			color.rgb *= mix(1.0, outline_shade, inner_edge);
		}
	}
	if (fade_rows > 0.5) {
		float from_bottom = (1.0 - UV.y) / max(px.y, 0.0001);
		float t = clamp(from_bottom / fade_rows, 0.0, 1.0);
		color.a *= mix(bottom_alpha, 1.0, t);
	}
	COLOR = color;
}
