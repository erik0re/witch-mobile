@tool
extends InteriorMapBase

## Interior map for the hobbit house. Paint with interior_tiles_a / interior_tiles_b
## (atlas sources 9–10) plus any other artwork16 tiles.

## Spawn just outside the hobbit door in Forest Home.
@export var forest_home_spawn_tile: Vector2i = Vector2i(8, 12)
## Bed feet near the north wall, biased toward the right wall (away from exit).
@export var bed_tile: Vector2i = Vector2i(12, 4)
## Optional: rebuild floors/walls/borders (off keeps the painted home).
@export var generate_interior: bool = false
@export var interior_seed: int = 17

const BED_SCRIPT := preload("res://scenes/cottage/HomeInteriorBed.gd")


func _build_interior() -> void:
	if generate_interior:
		_generate_interior_layout()
	else:
		_setup_bed()


func _furniture_scene_id() -> String:
	return "home_interior"


func _furniture_bed_tile() -> Vector2i:
	return bed_tile


func door_scene_id() -> StringName:
	return &"home_interior"


func _on_exit_zone_entered() -> void:
	pass


func _generate_interior_layout() -> void:
	var floor_l := get_node_or_null("Floor") as TileMapLayer
	var walls_l := get_node_or_null("Walls") as TileMapLayer
	var detail_l := _ensure_wall_detail_layer()
	var furniture_l := get_node_or_null("Furniture") as TileMapLayer
	var fg_l := get_node_or_null("Foreground") as TileMapLayer
	InteriorLayoutGenerator.generate(
		floor_l,
		walls_l,
		fg_l,
		map_size_tiles,
		interior_seed,
		{
			"floor_y0": 0,
			"floor_h": map_size_tiles.y,
			"exit_zone": exit_zone_tiles,
			"paneling": true,
			"nooks": false,
			"window_kind": InteriorLayoutGenerator.WindowKind.WREATH,
			"window_count": 2,
			## FurnitureManager owns the bed (move / inventory).
			"spawn_bed": true,
			"bed_tile": bed_tile,
		},
		detail_l,
		furniture_l,
	)


func _setup_bed() -> void:
	if get_node_or_null("HomeBed") != null:
		return
	var bed := BED_SCRIPT.new() as HomeInteriorBed
	bed.name = "HomeBed"
	bed.position = tile_to_world_center(bed_tile)
	add_child(bed)
