@tool
extends InteriorMapBase
## Editable "Shop home" interior (Ash's shop). Paint TileMapLayers in the editor;
## leave generate_interior off. Exit returns to Forest Two via pending_return_*.

## Configured walk rect origin (tile units). Merged with Floor paint when
## expand_walkable_to_floor.
@export var map_origin_tiles: Vector2i = Vector2i.ZERO
## When true, walk/camera bounds grow to include every Floor tile (e.g. left extensions).
@export var expand_walkable_to_floor: bool = true
## Keep false so editor paint is the source of truth.
@export var generate_interior: bool = false
@export var interior_seed: int = 41
@export var bed_tile: Vector2i = Vector2i(12, 4)
## Default entry tile just inside the south exit.
@export var default_spawn_tile: Vector2i = Vector2i(8, 20)

const FURNITURE_SCENE_ID := "shop_home_ash"
const HOME_VARIANT_NAME := "Shop home"


func _init() -> void:
	## Scene defaults that differ from InteriorMapBase (kept here so .tscn files
	## without stored overrides keep their original values).
	map_size_tiles = Vector2i(16, 24)
	exit_zone_tiles = Rect2i(7, 22, 2, 2)


func get_shop_title() -> String:
	return HOME_VARIANT_NAME


func _build_interior() -> void:
	## Consume pending shop name so it doesn't leak into another shop later.
	GameState.consume_pending_shop_name()
	if generate_interior:
		_generate_interior_layout()


func _furniture_scene_id() -> String:
	return FURNITURE_SCENE_ID


func _furniture_bed_tile() -> Vector2i:
	return bed_tile


func _default_spawn_tile() -> Vector2i:
	return default_spawn_tile


func door_scene_id() -> StringName:
	return &"shop_home"


func _on_exit_zone_entered() -> void:
	pass


func get_walkable_rect_tiles() -> Rect2i:
	var rect := Rect2i(map_origin_tiles, map_size_tiles)
	if not expand_walkable_to_floor:
		return rect
	var floor_l := get_node_or_null("Floor") as TileMapLayer
	if floor_l == null:
		return rect
	var used := floor_l.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return rect
	return rect.merge(used)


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
			"nooks": true,
			"window_kind": InteriorLayoutGenerator.WindowKind.WREATH,
			"window_count": 2,
			"spawn_bed": true,
			"bed_tile": bed_tile,
		},
		detail_l,
		furniture_l,
	)
