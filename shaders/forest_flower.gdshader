shader_type canvas_item;
render_mode unshaded;

/// Flower tiles: half-size mesh (bottom-anchored) + tip sway on foot contact.
/// Uses atlas UVs as-is (TileMap UVs are not 0..1 per tile).

uniform vec4 outline_color : source_color = vec4(0.30, 0.52, 0.34, 1.0);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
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
	float a = tex.a;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbor = max(
		max(
			texture(TEXTURE, UV + vec2(0.0, -px.y)).a,
			texture(TEXTURE, UV + vec2(0.0, px.y)).a
		),
		max(
			texture(TEXTURE, UV + vec2(-px.x, 0.0)).a,
			texture(TEXTURE, UV + vec2(px.x, 0.0)).a
		)
	);
	bool is_outline = a < alpha_threshold && neighbor >= alpha_threshold;
	if (is_outline) {
		COLOR = outline_color;
	} else if (a < alpha_threshold) {
		discard;
	} else {
		COLOR = tex;
	}
}
