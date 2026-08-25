shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/pixel_outline_lib.gdshaderinc"

/// Flower tiles: half-size mesh (bottom-anchored) + tip sway on foot contact.
/// Uses atlas UVs as-is (TileMap UVs are not 0..1 per tile).

uniform vec4 outline_color : source_color = vec4(0.28, 0.42, 0.28, 0.5);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
uniform float outline_shade : hint_range(0.2, 1.0) = 0.62;
uniform float outline_mix : hint_range(0.0, 1.0) = 0.12;
uniform float inner_edge : hint_range(0.0, 1.0) = 0.18;
uniform vec2 player_world_pos = vec2(-99999.0, -99999.0);
/// Foot-contact radius in map pixels (~one tile).
uniform float sway_radius = 12.0;
/// Tip push in map pixels.
uniform float sway_strength = 3.0;
/// 0.5 = half tile size.
uniform float flower_size = 0.5;
uniform float tile_px = 16.0;

varying vec2 map_xy;

void vertex() {
	map_xy = VERTEX;
	float tile = max(tile_px, 1.0);
	vec2 tile_origin = floor(VERTEX / tile) * tile;
	/// Bottom-center of the tile — stem stays planted.
	vec2 pivot = tile_origin + vec2(tile * 0.5, tile);
	vec2 local = VERTEX - pivot;
	/// 1 at top of tile, 0 at base.
	float tip = 1.0 - clamp((VERTEX.y - tile_origin.y) / tile, 0.0, 1.0);

	float d = distance(pivot, player_world_pos);
	/// Only sway when feet are nearly on the flower.
	float w = 1.0 - smoothstep(sway_radius * 0.35, max(sway_radius, 1.0), d);
	float away = sign(pivot.x - player_world_pos.x);
	if (abs(away) < 0.001) {
		away = 1.0;
	}
	float wobble = sin(TIME * 11.0 + pivot.x * 0.33 + pivot.y * 0.17);

	local *= clamp(flower_size, 0.15, 1.0);
	local.x += away * w * tip * sway_strength * (0.55 + 0.45 * wobble);
	VERTEX = pivot + local;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 neighbor = outline_best_neighbor(TEXTURE, UV, px);
	bool is_outline = tex.a < alpha_threshold && neighbor.a >= alpha_threshold;
	if (is_outline) {
		COLOR = soften_outline(neighbor, outline_color, outline_shade, outline_mix);
	} else if (tex.a < alpha_threshold) {
		discard;
	} else {
		COLOR = tex;
		if (inner_edge > 0.001 && outline_min_neighbor_alpha(TEXTURE, UV, px) < alpha_threshold) {
			COLOR.rgb *= mix(1.0, outline_shade, inner_edge);
		}
	}
}
