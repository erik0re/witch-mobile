shader_type canvas_item;
#include "res://shaders/pixel_outline_lib.gdshaderinc"

// Soft 1px nearest-neighbor rim. Tints from the adjacent sprite color so the
// border reads as shading instead of a hard black sticker edge.
// outline_only: draw just the rim (silhouette twins behind a layered stack).

uniform vec4 outline_color : source_color = vec4(0.34, 0.24, 0.16, 0.58);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
uniform bool outline_only = true;
uniform float outline_shade : hint_range(0.2, 1.0) = 0.58;
uniform float outline_mix : hint_range(0.0, 1.0) = 0.16;
uniform float inner_edge : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 neighbor = outline_best_neighbor(TEXTURE, UV, px);
	bool is_outline = tex.a < alpha_threshold && neighbor.a >= alpha_threshold;
	if (outline_only) {
		if (is_outline) {
			COLOR = soften_outline(neighbor, outline_color, outline_shade, outline_mix);
		} else {
			discard;
		}
	} else if (!is_outline && tex.a < alpha_threshold) {
		discard;
	} else if (is_outline) {
		COLOR = soften_outline(neighbor, outline_color, outline_shade, outline_mix);
	} else {
		COLOR = tex;
		if (inner_edge > 0.001 && outline_min_neighbor_alpha(TEXTURE, UV, px) < alpha_threshold) {
			COLOR.rgb *= mix(1.0, outline_shade, inner_edge);
		}
	}
}
