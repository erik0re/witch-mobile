@tool
extends InteriorMapBase
## Generated character-shop interior. Same scale/camera fit as HomeInterior
## (screen_tile_size 48 → 3×). Layout is seeded from the visited shop's name.

@export var generate_interior: bool = true

var _shop_title := "Shop"


func get_shop_title() -> String:
	return _shop_title


func _build_interior() -> void:
	_shop_title = GameState.consume_pending_shop_name()
	if _shop_title.is_empty():
		_shop_title = "Shop"
	if generate_interior:
		_generate_interior_layout()


func _furniture_scene_id() -> String:
	var key := _shop_title.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		key = "shop"
	return "shop_%s" % key


func door_scene_id() -> StringName:
	return &"shop_interior"


func _on_exit_zone_entered() -> void:
	pass


func _generate_interior_layout() -> void:
	var floor_l := get_node_or_null("Floor") as TileMapLayer
	var walls_l := get_node_or_null("Walls") as TileMapLayer
	var detail_l := _ensure_wall_detail_layer()
	var furniture_l := get_node_or_null("Furniture") as TileMapLayer
	var fg_l := get_node_or_null("Foreground") as TileMapLayer
	var seed_value := hash(_shop_title)
	var window_kind := absi(seed_value) % 3
	InteriorLayoutGenerator.generate(
		floor_l,
		walls_l,
		fg_l,
		map_size_tiles,
		seed_value,
		{
			"floor_y0": 0,
			"floor_h": map_size_tiles.y,
			"exit_zone": exit_zone_tiles,
			"paneling": true,
			"nooks": (absi(int(seed_value / 3.0)) % 3) == 0,
			"window_kind": window_kind,
			"window_count": 1 + (absi(seed_value) % 2),
			"spawn_bed": true,
			"bed_tile": _furniture_bed_tile(),
		},
		detail_l,
		furniture_l,
	)
