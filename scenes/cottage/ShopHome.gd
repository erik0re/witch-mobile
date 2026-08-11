@tool
extends Node2D
## Editable "Shop home" interior (Ash's shop). Paint TileMapLayers in the editor;
## leave generate_interior off. Exit returns to Forest Two via pending_return_*.

## Configured walk rect (tile units). Merged with Floor paint when expand_walkable_to_floor.
@export var map_origin_tiles: Vector2i = Vector2i.ZERO
@export var map_size_tiles: Vector2i = Vector2i(16, 24)
## When true, walk/camera bounds grow to include every Floor tile (e.g. left extensions).
@export var expand_walkable_to_floor: bool = true
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 100.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

@export var show_exit_zone: bool = true
## Door sill near the south edge of the taller room.
@export var exit_zone_tiles: Rect2i = Rect2i(7, 22, 2, 2)
@export var exit_zone_color: Color = Color(0.85, 0.55, 0.2, 1.0)
@export var exit_zone_fill: Color = Color(0.85, 0.55, 0.2, 0.4)

## Keep false so editor paint is the source of truth.
@export var generate_interior: bool = false
@export var interior_seed: int = 41
@export var bed_tile: Vector2i = Vector2i(12, 4)
## Default entry tile just inside the south exit.
@export var default_spawn_tile: Vector2i = Vector2i(8, 20)

const TILE_SIZE := 16
const FOREST_TWO_HUB := "res://scenes/cottage/ForestTwoHub.tscn"
const TILESET_PATH := "res://assets/home/craftpix/artwork16_tileset.tres"
const FURNITURE_MANAGER_SCRIPT := preload("res://scenes/cottage/InteriorFurnitureManager.gd")
const FURNITURE_SCENE_ID := "shop_home_ash"
const HOME_VARIANT_NAME := "Shop home"

var _transitioning := false
var _was_in_exit_zone := false
var _furniture_manager: InteriorFurnitureManager


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
	_sync_exit_guide()
	if Engine.is_editor_hint():
		_fit_to_parent()
		queue_redraw()
		var parent := get_parent() as Control
		if parent and not parent.resized.is_connected(_fit_to_parent):
			parent.resized.connect(_fit_to_parent)
		return
	var hub := get_parent() as Control
	if hub and not hub.resized.is_connected(_fit_to_parent):
		hub.resized.connect(_fit_to_parent)
	## Consume pending shop name so it doesn't leak into another shop later.
	GameState.consume_pending_shop_name()
	if generate_interior:
		_generate_interior_layout()
	_setup_furniture()
	_apply_pending_spawn()
	_sync_exit_zone_state_from_player()
	queue_redraw()


func get_shop_title() -> String:
	return HOME_VARIANT_NAME


func get_bed() -> HomeInteriorBed:
	if _furniture_manager != null:
		var managed := _furniture_manager.get_bed()
		if managed != null:
			return managed
	return get_node_or_null("HomeBed") as HomeInteriorBed


func get_furniture_manager() -> InteriorFurnitureManager:
	return _furniture_manager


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


func _setup_furniture() -> void:
	var existing := get_node_or_null("FurnitureManager") as InteriorFurnitureManager
	if existing != null:
		_furniture_manager = existing
	else:
		_furniture_manager = FURNITURE_MANAGER_SCRIPT.new() as InteriorFurnitureManager
		_furniture_manager.name = "FurnitureManager"
		add_child(_furniture_manager)
	_furniture_manager.setup(self, FURNITURE_SCENE_ID, tile_to_world_center(bed_tile))


func _ensure_wall_detail_layer() -> TileMapLayer:
	var existing := get_node_or_null("WallDetail") as TileMapLayer
	if existing != null:
		existing.z_index = 3
		existing.y_sort_enabled = false
		_copy_tileset_from_walls(existing)
		return existing
	var created := TileMapLayer.new()
	created.name = "WallDetail"
	created.z_index = 3
	created.y_sort_enabled = false
	created.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_copy_tileset_from_walls(created)
	var walls := get_node_or_null("Walls")
	add_child(created)
	if walls != null:
		move_child(created, walls.get_index() + 1)
	return created


func _copy_tileset_from_walls(layer: TileMapLayer) -> void:
	var walls := get_node_or_null("Walls") as TileMapLayer
	if walls != null and walls.tile_set != null:
		layer.tile_set = walls.tile_set


func _ensure_tileset() -> void:
	var tileset: TileSet = null
	if ResourceLoader.exists(TILESET_PATH):
		tileset = load(TILESET_PATH) as TileSet
	if tileset == null:
		tileset = Artwork16TileSetBuilder.build_and_save()
	else:
		tileset = Artwork16TileSetBuilder.ensure_additional_sources(tileset)
	for child in get_children():
		if child is TileMapLayer:
			(child as TileMapLayer).tile_set = tileset


func _apply_nearest_filter() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_exit_guide()
		queue_redraw()
		return
	if _transitioning:
		return
	_check_exit_zone()


func _draw() -> void:
	if not show_map_bounds:
		return
	if not Engine.is_editor_hint() and not show_map_bounds_in_game:
		return
	var rect := get_walkable_rect_tiles()
	var origin_px := Vector2(float(rect.position.x * TILE_SIZE), float(rect.position.y * TILE_SIZE))
	var size_px := Vector2(float(rect.size.x * TILE_SIZE), float(rect.size.y * TILE_SIZE))
	draw_rect(Rect2(origin_px, size_px), map_bounds_fill, true)
	draw_rect(Rect2(origin_px, size_px), map_bounds_color, false, 1.0)


func _sync_exit_guide() -> void:
	var guide := get_node_or_null("ExitZoneGuide") as Node2D
	if guide == null:
		return
	if guide.has_method("set_zone_rect"):
		guide.set_zone_rect(exit_zone_tiles)
	if "outline_color" in guide:
		guide.outline_color = exit_zone_color
	if "fill_color" in guide:
		guide.fill_color = exit_zone_fill
	if "show_guide" in guide:
		guide.show_guide = show_exit_zone
	if "tile_size" in guide:
		guide.tile_size = TILE_SIZE
	guide.visible = show_exit_zone
	guide.queue_redraw()


func _apply_pending_spawn() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var tile := GameState.consume_pending_spawn()
	if tile.x >= 0 and tile.y >= 0 and player.has_method("apply_spawn_tile"):
		player.apply_spawn_tile(tile)
	elif player.has_method("apply_spawn_tile"):
		player.apply_spawn_tile(default_spawn_tile)
	var facing := GameState.consume_pending_facing()
	if facing >= 0 and player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(facing)
	elif player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(CottagePlayer.Facing.BACKWARD)


func _sync_exit_zone_state_from_player() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		_was_in_exit_zone = false
		return
	_was_in_exit_zone = exit_zone_tiles.has_point(_world_to_tile(player.position))


func _check_exit_zone() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var in_zone := exit_zone_tiles.has_point(_world_to_tile(player.position))
	var entered := in_zone and not _was_in_exit_zone
	_was_in_exit_zone = in_zone
	if not entered:
		return
	_transitioning = true
	var return_tile := GameState.consume_pending_return_spawn()
	var return_hub := GameState.consume_pending_return_hub()
	if return_tile.x < 0:
		return_tile = Vector2i(28, 424)
	if return_hub.is_empty():
		return_hub = FOREST_TWO_HUB
	GameState.set_pending_spawn(return_tile)
	GameState.set_pending_facing(CottagePlayer.Facing.FORWARD)
	SceneManager.go_to(return_hub)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(TILE_SIZE))),
		int(floor(world_pos.y / float(TILE_SIZE)))
	)


func tile_to_world_center(tile: Vector2i) -> Vector2:
	var half := float(TILE_SIZE) * 0.5
	return Vector2(float(tile.x * TILE_SIZE) + half, float(tile.y * TILE_SIZE) + half)


func fit_to_viewport() -> void:
	_fit_to_parent()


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


func get_map_origin_tiles() -> Vector2i:
	return get_walkable_rect_tiles().position


func get_map_size_tiles() -> Vector2i:
	return get_walkable_rect_tiles().size


func get_tile_size() -> int:
	return TILE_SIZE


func get_blocking_tile_layer_names() -> PackedStringArray:
	## Walls + Furniture tiles are solid. Decor / WallDetail stay walkable.
	return PackedStringArray(["Walls", "Furniture"])


func get_camera_padding_tiles() -> Vector4:
	return Vector4(2.0, 8.0, 2.0, 3.0)


func _fit_to_parent() -> void:
	if Engine.is_editor_hint():
		scale = Vector2.ONE
		position = Vector2.ZERO
		queue_redraw()
		return
	var parent := get_parent() as Control
	if parent == null or parent.size.x <= 0.0:
		return
	var fit := screen_tile_size / float(TILE_SIZE)
	scale = Vector2(fit, fit)
	position = Vector2.ZERO
	queue_redraw()
	var player := get_node_or_null("Player")
	if player != null and player.has_method("refresh_map_bounds"):
		player.refresh_map_bounds()
