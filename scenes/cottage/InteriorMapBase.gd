@tool
class_name InteriorMapBase
extends Node2D
## Shared behavior for interior map scenes (home + shops): artwork16 tileset,
## nearest filtering, viewport fit, exit-zone travel, pending spawn, furniture.
## Subclasses override the small virtual hooks at the bottom.

@export var map_size_tiles: Vector2i = Vector2i(16, 12)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 100.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

@export var show_exit_zone: bool = true
@export var exit_zone_tiles: Rect2i = Rect2i(7, 10, 2, 2)
@export var exit_zone_color: Color = Color(0.85, 0.55, 0.2, 1.0)
@export var exit_zone_fill: Color = Color(0.85, 0.55, 0.2, 0.4)

const TILE_SIZE := TileMath.TILE_PX
const FURNITURE_MANAGER_SCRIPT := preload("res://scenes/cottage/InteriorFurnitureManager.gd")

var _transitioning := false
var _was_in_exit_zone := false
var _furniture_manager: InteriorFurnitureManager


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
	_sync_exit_guide()
	var parent := get_parent() as Control
	if parent and not parent.resized.is_connected(_fit_to_parent):
		parent.resized.connect(_fit_to_parent)
	if Engine.is_editor_hint():
		_fit_to_parent()
		queue_redraw()
		return
	_build_interior()
	_setup_furniture()
	CottageMapLib.apply_pending_spawn(self, _default_spawn_tile(), _default_spawn_facing())
	_sync_exit_zone_state_from_player()
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_exit_guide()
		if show_map_bounds:
			queue_redraw()
		return
	if _transitioning:
		return


func _draw() -> void:
	if not show_map_bounds:
		return
	if not Engine.is_editor_hint() and not show_map_bounds_in_game:
		return
	var rect := get_walkable_rect_tiles()
	var rect_px := Rect2(
		TileMath.tile_origin(rect.position),
		Vector2(float(rect.size.x * TILE_SIZE), float(rect.size.y * TILE_SIZE)),
	)
	draw_rect(rect_px, map_bounds_fill, true)
	draw_rect(rect_px, map_bounds_color, false, 2.0)


## --- Tileset / display -------------------------------------------------------


func _ensure_tileset() -> void:
	Artwork16TileSetBuilder.ensure_map_tileset(self)
	_apply_nearest_filter()


func _apply_nearest_filter() -> void:
	CottageMapLib.apply_nearest_filter(self)


func fit_to_viewport() -> void:
	_fit_to_parent()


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


## --- Grid / bounds API (read by CottagePlayer and collision) -----------------


func get_walkable_rect_tiles() -> Rect2i:
	return Rect2i(Vector2i.ZERO, map_size_tiles)


func get_map_origin_tiles() -> Vector2i:
	return get_walkable_rect_tiles().position


func get_map_size_tiles() -> Vector2i:
	return get_walkable_rect_tiles().size


func get_map_size_pixels() -> Vector2:
	var size := get_map_size_tiles()
	return Vector2(float(size.x * TILE_SIZE), float(size.y * TILE_SIZE))


func get_tile_size() -> int:
	return TILE_SIZE


func get_blocking_tile_layer_names() -> PackedStringArray:
	## Walls + Furniture tiles are solid. Decor / WallDetail stay walkable.
	return PackedStringArray(["Walls", "Furniture"])


func get_camera_padding_tiles() -> Vector4:
	## Walls stack above the floor (6) + raised moon trim (1); a little bottom room too.
	return Vector4(2.0, 8.0, 2.0, 3.0)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return TileMath.world_to_tile(world_pos, TILE_SIZE)


func tile_to_world_center(tile: Vector2i) -> Vector2:
	return TileMath.tile_to_world_center(tile, TILE_SIZE)


## --- Exit zone ----------------------------------------------------------------


func _sync_exit_guide() -> void:
	CottageMapLib.sync_zone_guide(
		self, "ExitZoneGuide", exit_zone_tiles, exit_zone_color, exit_zone_fill, show_exit_zone
	)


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
	if entered:
		_on_exit_zone_entered()


func begin_scene_transition() -> void:
	_transitioning = true


func _travel_to(hub_scene: String, spawn_tile: Vector2i, facing: int) -> void:
	_transitioning = true
	GameState.set_pending_spawn(spawn_tile)
	GameState.set_pending_facing(facing)
	SceneManager.go_to(hub_scene)


## Shops return wherever the visitor came from (pending_return_*), or a fallback.
func _exit_to_pending_return(fallback_hub: String, fallback_tile: Vector2i) -> void:
	var return_tile := GameState.consume_pending_return_spawn()
	var return_hub := GameState.consume_pending_return_hub()
	if return_tile.x < 0:
		return_tile = fallback_tile
	if return_hub.is_empty():
		return_hub = fallback_hub
	_travel_to(return_hub, return_tile, CottagePlayer.Facing.FORWARD)


## --- Furniture ----------------------------------------------------------------


func _setup_furniture() -> void:
	var existing := get_node_or_null("FurnitureManager") as InteriorFurnitureManager
	if existing != null:
		_furniture_manager = existing
	else:
		_furniture_manager = FURNITURE_MANAGER_SCRIPT.new() as InteriorFurnitureManager
		_furniture_manager.name = "FurnitureManager"
		add_child(_furniture_manager)
	_furniture_manager.setup(self, _furniture_scene_id(), tile_to_world_center(_furniture_bed_tile()))


func get_furniture_manager() -> InteriorFurnitureManager:
	return _furniture_manager


func get_bed() -> HomeInteriorBed:
	if _furniture_manager != null:
		var managed := _furniture_manager.get_bed()
		if managed != null:
			return managed
	return get_node_or_null("HomeBed") as HomeInteriorBed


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


## --- Virtual hooks (override in subclasses) ------------------------------------


## Build/generate room content at runtime (layout generation, beds, titles).
func _build_interior() -> void:
	pass


## Persistence key for this room's furniture in GameState.
func _furniture_scene_id() -> String:
	return "interior"


## Default bed tile handed to the furniture manager on first visit.
func _furniture_bed_tile() -> Vector2i:
	return Vector2i(12, 4)


func _default_spawn_tile() -> Vector2i:
	return Vector2i(8, 8)


func _default_spawn_facing() -> int:
	return CottagePlayer.Facing.BACKWARD


func door_scene_id() -> StringName:
	return &"interior"


## Called once when the player steps onto the exit zone.
func _on_exit_zone_entered() -> void:
	pass
