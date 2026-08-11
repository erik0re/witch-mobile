@tool
extends Node2D

## Interior map for the hobbit house. Paint with interior_tiles_a / interior_tiles_b
## (atlas sources 9–10) plus any other artwork16 tiles.
@export var map_size_tiles: Vector2i = Vector2i(16, 12)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 100.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

## Walk into this zone to leave back to Forest Home (outside the door).
@export var show_exit_zone: bool = true
@export var exit_zone_tiles: Rect2i = Rect2i(7, 10, 2, 2)
@export var exit_zone_color: Color = Color(0.85, 0.55, 0.2, 1.0)
@export var exit_zone_fill: Color = Color(0.85, 0.55, 0.2, 0.4)
## Spawn just outside the hobbit door in Forest Home.
@export var forest_home_spawn_tile: Vector2i = Vector2i(8, 12)

const TILE_SIZE := 16
const COTTAGE_HUB := "res://scenes/cottage/CottageHub.tscn"
const BED_SCRIPT := preload("res://scenes/cottage/HomeInteriorBed.gd")
const FURNITURE_MANAGER_SCRIPT := preload("res://scenes/cottage/InteriorFurnitureManager.gd")
const FURNITURE_SCENE_ID := "home_interior"
## Bed feet near the north wall, biased toward the right wall (away from exit).
@export var bed_tile: Vector2i = Vector2i(12, 4)
## Optional: rebuild floors/walls/borders (off keeps the painted home).
@export var generate_interior: bool = false
@export var interior_seed: int = 17

var _transitioning := false
var _was_in_exit_zone := false
var _bed: HomeInteriorBed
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
	if generate_interior:
		_generate_interior_layout()
	else:
		_setup_bed()
	_setup_furniture()
	_bed = get_bed()
	_apply_pending_spawn()
	_sync_exit_zone_state_from_player()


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


func _setup_furniture() -> void:
	var existing := get_node_or_null("FurnitureManager") as InteriorFurnitureManager
	if existing != null:
		_furniture_manager = existing
	else:
		_furniture_manager = FURNITURE_MANAGER_SCRIPT.new() as InteriorFurnitureManager
		_furniture_manager.name = "FurnitureManager"
		add_child(_furniture_manager)
	_furniture_manager.setup(self, FURNITURE_SCENE_ID, tile_to_world_center(bed_tile))


func get_furniture_manager() -> InteriorFurnitureManager:
	return _furniture_manager


func _ensure_wall_detail_layer() -> TileMapLayer:
	var existing := get_node_or_null("WallDetail") as TileMapLayer
	if existing != null:
		existing.z_index = 3
		existing.y_sort_enabled = false
		return existing
	var created := TileMapLayer.new()
	created.name = "WallDetail"
	created.z_index = 3
	created.y_sort_enabled = false
	created.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var walls := get_node_or_null("Walls")
	if walls is TileMapLayer and (walls as TileMapLayer).tile_set != null:
		created.tile_set = (walls as TileMapLayer).tile_set
	add_child(created)
	if walls != null:
		move_child(created, walls.get_index() + 1)
	return created


func _setup_bed() -> void:
	var existing := get_node_or_null("HomeBed") as HomeInteriorBed
	if existing != null:
		_bed = existing
		return
	_bed = BED_SCRIPT.new() as HomeInteriorBed
	_bed.name = "HomeBed"
	_bed.position = tile_to_world_center(bed_tile)
	add_child(_bed)


func get_bed() -> HomeInteriorBed:
	if _furniture_manager != null:
		var managed := _furniture_manager.get_bed()
		if managed != null:
			return managed
	return get_node_or_null("HomeBed") as HomeInteriorBed


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		if show_map_bounds:
			queue_redraw()
		_sync_exit_guide()
		return
	if _transitioning:
		return
	_check_exit_zone()


func _draw() -> void:
	if show_map_bounds and (Engine.is_editor_hint() or show_map_bounds_in_game):
		var size_px := Vector2(float(map_size_tiles.x * TILE_SIZE), float(map_size_tiles.y * TILE_SIZE))
		var rect := Rect2(Vector2.ZERO, size_px)
		draw_rect(rect, map_bounds_fill, true)
		draw_rect(rect, map_bounds_color, false, 2.0)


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
	else:
		if player.has_method("apply_spawn_tile"):
			player.apply_spawn_tile(Vector2i(8, 8))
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
	_was_in_exit_zone = _tile_in_exit_zone(_world_to_tile(player.position))


func _check_exit_zone() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var in_zone := _tile_in_exit_zone(_world_to_tile(player.position))
	var entered := in_zone and not _was_in_exit_zone
	_was_in_exit_zone = in_zone
	if not entered:
		return
	_transitioning = true
	GameState.set_pending_spawn(forest_home_spawn_tile)
	GameState.set_pending_facing(CottagePlayer.Facing.FORWARD)
	SceneManager.go_to(COTTAGE_HUB)


func _tile_in_exit_zone(tile: Vector2i) -> bool:
	return exit_zone_tiles.has_point(tile)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(TILE_SIZE))),
		int(floor(world_pos.y / float(TILE_SIZE)))
	)


func tile_to_world_center(tile: Vector2i) -> Vector2:
	var half := float(TILE_SIZE) * 0.5
	return Vector2(float(tile.x * TILE_SIZE) + half, float(tile.y * TILE_SIZE) + half)


func _ensure_tileset() -> void:
	var tileset: TileSet = null
	if ResourceLoader.exists(Artwork16TileSetBuilder.TILESET_PATH):
		tileset = load(Artwork16TileSetBuilder.TILESET_PATH) as TileSet
	if tileset == null or tileset.get_source_count() == 0:
		tileset = _find_layer_tileset()
	if tileset == null or tileset.get_source_count() == 0:
		tileset = Artwork16TileSetBuilder.build_and_save()
	else:
		tileset = Artwork16TileSetBuilder.ensure_additional_sources(tileset)
	_apply_tileset(tileset)


func _find_layer_tileset() -> TileSet:
	for child in get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			if layer.tile_set != null:
				return layer.tile_set
	return null


func _apply_tileset(tileset: TileSet) -> void:
	for child in get_children():
		if child is TileMapLayer:
			(child as TileMapLayer).tile_set = tileset
	_apply_nearest_filter()


func _apply_nearest_filter() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			for nested in child.get_children():
				if nested is CanvasItem:
					(nested as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func fit_to_viewport() -> void:
	_fit_to_parent()


func get_map_size_tiles() -> Vector2i:
	return map_size_tiles


func get_map_size_pixels() -> Vector2:
	return Vector2(float(map_size_tiles.x * TILE_SIZE), float(map_size_tiles.y * TILE_SIZE))


func get_tile_size() -> int:
	return TILE_SIZE


func get_blocking_tile_layer_names() -> PackedStringArray:
	return PackedStringArray(["Walls", "Furniture"])


func get_camera_padding_tiles() -> Vector4:
	## Walls stack above the floor (6) + raised moon trim (1); a little bottom room too.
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
