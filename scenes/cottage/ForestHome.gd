@tool
extends Node2D

## Cottage forest home map using custom 16×16 tiles. Paint inside the yellow rectangle.
@export var map_size_tiles: Vector2i = Vector2i(20, 24)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

## Teal exit rectangle (same style as the old cottage door zone). Walk into it to enter Forest Two.
@export var show_exit_zone: bool = true
@export var exit_zone_tiles: Rect2i = Rect2i(17, 1, 2, 2)
@export var exit_zone_color: Color = Color(0.15, 0.78, 0.72, 1.0)
@export var exit_zone_fill: Color = Color(0.15, 0.78, 0.72, 0.45)
## Spawn in Forest Two — must sit OUTSIDE that scene's return zone.
@export var forest_two_spawn_tile: Vector2i = Vector2i(1, 403)

## Orange door zone over the hobbit house door. Walk in to enter Home Interior.
@export var show_door_zone: bool = true
## Legacy tile fallback; runtime prefers the pixel door sill from the house art.
@export var door_zone_tiles: Rect2i = Rect2i(7, 11, 3, 2)
@export var door_zone_color: Color = Color(0.85, 0.55, 0.2, 1.0)
@export var door_zone_fill: Color = Color(0.85, 0.55, 0.2, 0.4)
## Spawn tile inside Home Interior (away from its exit zone).
@export var home_interior_spawn_tile: Vector2i = Vector2i(8, 6)

## Procedural filler under authored ground (same shader as Forest Two).
@export var filler_ground_seed: float = 17.0

const TILE_SIZE := 16
const FOREST_TWO_HUB := "res://scenes/cottage/ForestTwoHub.tscn"
const HOME_INTERIOR_HUB := "res://scenes/cottage/HomeInteriorHub.tscn"
const FILLER_GROUND_SCRIPT := preload("res://scripts/cottage/ForestFillerGround.gd")
const FLOWER_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestFlowerScatter.gd")
const TREE_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestTreeScatter.gd")
const EDGE_BUSH_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestEdgeBushScatter.gd")
const WIND_SCRIPT := preload("res://scripts/cottage/ForestWind.gd")
const FARM_TILLAGE_SCRIPT := preload("res://scripts/cottage/FarmPlotTillage.gd")

var _transitioning := false
var _farm_tillage: FarmPlotTillage
## Edge-trigger: only fire when stepping onto the zone (not while standing in it).
var _was_in_exit_zone := false
var _was_in_door_zone := false
var _door_zone_world: Rect2 = Rect2()
var _filler_ground: ForestFillerGround
var _flower_scatter: ForestFlowerScatter
var _tree_scatter: ForestTreeScatter
var _edge_bush_scatter: ForestEdgeBushScatter
var _wind: ForestWind


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
	_sync_exit_guide()
	_sync_door_guide()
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
	_apply_pending_spawn()
	_sync_exit_zone_state_from_player()
	_sync_door_zone_state_from_player()
	_setup_filler_ground()
	_setup_flower_scatter()
	_setup_tree_scatter()
	_setup_edge_bush_scatter()
	_setup_wind()
	_setup_farm_tillage()
	_upgrade_buildings_house()


func _setup_farm_tillage() -> void:
	var existing := get_node_or_null("FarmPlotTillage") as FarmPlotTillage
	if existing != null:
		_farm_tillage = existing
	else:
		_farm_tillage = FARM_TILLAGE_SCRIPT.new() as FarmPlotTillage
		add_child(_farm_tillage)
	_farm_tillage.setup(self, "forest_home")


func _upgrade_buildings_house() -> void:
	## TileMap houses can't y-sort as one unit with the player. Promote the
	## painted Buildings hobbit house to a feet-anchored sprite + stump collider.
	var buildings := get_node_or_null("Buildings") as TileMapLayer
	if buildings == null:
		return
	var house := ForestHouseProp.upgrade_tile_layer(self, buildings)
	if house != null and house.has_meta("door_entry_zone"):
		_door_zone_world = house.get_meta("door_entry_zone") as Rect2
		_sync_door_guide()
		_sync_door_zone_state_from_player()


func _setup_filler_ground() -> void:
	var existing := get_node_or_null("FillerGround") as ForestFillerGround
	if existing != null:
		_filler_ground = existing
	else:
		_filler_ground = FILLER_GROUND_SCRIPT.new() as ForestFillerGround
		_filler_ground.name = "FillerGround"
		add_child(_filler_ground)
		move_child(_filler_ground, 0)
	## Ground TileMapLayer is kept for editing but hidden so the shader shows through.
	var ground := get_node_or_null("Ground") as TileMapLayer
	if ground != null:
		ground.visible = false
	_filler_ground.configure(get_map_size_pixels(), filler_ground_seed)


func _setup_flower_scatter() -> void:
	var existing := get_node_or_null("FlowerScatterCtrl") as ForestFlowerScatter
	if existing != null:
		_flower_scatter = existing
	else:
		_flower_scatter = FLOWER_SCATTER_SCRIPT.new() as ForestFlowerScatter
		_flower_scatter.name = "FlowerScatterCtrl"
		add_child(_flower_scatter)
	_flower_scatter.configure(self, filler_ground_seed)
	_flower_scatter.scatter_map(map_size_tiles)


func _setup_tree_scatter() -> void:
	var existing := get_node_or_null("TreeScatterCtrl") as ForestTreeScatter
	if existing != null:
		_tree_scatter = existing
	else:
		_tree_scatter = TREE_SCATTER_SCRIPT.new() as ForestTreeScatter
		_tree_scatter.name = "TreeScatterCtrl"
		add_child(_tree_scatter)
	_tree_scatter.configure(self, filler_ground_seed)
	_tree_scatter.scatter_map(map_size_tiles)


func _setup_edge_bush_scatter() -> void:
	var existing := get_node_or_null("EdgeBushScatterCtrl") as ForestEdgeBushScatter
	if existing != null:
		_edge_bush_scatter = existing
	else:
		_edge_bush_scatter = EDGE_BUSH_SCATTER_SCRIPT.new() as ForestEdgeBushScatter
		_edge_bush_scatter.name = "EdgeBushScatterCtrl"
		add_child(_edge_bush_scatter)
	_edge_bush_scatter.configure(self, filler_ground_seed)
	## Only leave a bush gap at the Forest Two exit (door is interior, not an edge).
	_edge_bush_scatter.set_gap_rects([exit_zone_tiles])
	_edge_bush_scatter.scatter_map(map_size_tiles)


func _setup_wind() -> void:
	var existing := get_node_or_null("ForestWind") as ForestWind
	if existing != null:
		_wind = existing
	else:
		_wind = WIND_SCRIPT.new() as ForestWind
		_wind.name = "ForestWind"
		add_child(_wind)
	_wind.configure(self)


func await_initial_load() -> void:
	## Full-map tree / edge-bush queues drain under the loading screen.
	if _tree_scatter != null:
		await _tree_scatter.await_spawn_queue_idle()
	if _edge_bush_scatter != null:
		await _edge_bush_scatter.await_spawn_queue_idle()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		if show_map_bounds:
			queue_redraw()
		_sync_exit_guide()
		_sync_door_guide()
		return
	if _transitioning:
		return
	_check_door_zone()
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


func _sync_door_guide() -> void:
	var guide := get_node_or_null("DoorZoneGuide") as Node2D
	if guide == null:
		return
	## World-pixel zones are drawn in local space — keep guide at map origin.
	guide.position = Vector2.ZERO
	if _door_zone_world.size.x > 0.0 and guide.has_method("set_zone_world_rect"):
		guide.call("set_zone_world_rect", _door_zone_world)
	elif guide.has_method("set_zone_rect"):
		guide.set_zone_rect(door_zone_tiles)
	if "outline_color" in guide:
		guide.outline_color = door_zone_color
	if "fill_color" in guide:
		guide.fill_color = door_zone_fill
	if "show_guide" in guide:
		guide.show_guide = show_door_zone
	if "tile_size" in guide:
		guide.tile_size = TILE_SIZE
	guide.visible = show_door_zone
	guide.queue_redraw()


func _apply_pending_spawn() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var tile := GameState.consume_pending_spawn()
	if tile.x >= 0 and tile.y >= 0 and player.has_method("apply_spawn_tile"):
		player.apply_spawn_tile(tile)
	var facing := GameState.consume_pending_facing()
	if facing >= 0 and player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(facing)


func _sync_exit_zone_state_from_player() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		_was_in_exit_zone = false
		return
	_was_in_exit_zone = _tile_in_exit_zone(_world_to_tile(player.position))


func _sync_door_zone_state_from_player() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		_was_in_door_zone = false
		return
	_was_in_door_zone = _player_in_door_zone(player.position)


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
	GameState.set_pending_spawn(forest_two_spawn_tile)
	GameState.set_pending_facing(CottagePlayer.Facing.RIGHT)
	SceneManager.go_to(FOREST_TWO_HUB)


func _check_door_zone() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var in_zone := _player_in_door_zone(player.position)
	var entered := in_zone and not _was_in_door_zone
	_was_in_door_zone = in_zone
	if not entered:
		return
	_transitioning = true
	GameState.set_pending_spawn(home_interior_spawn_tile)
	GameState.set_pending_facing(CottagePlayer.Facing.BACKWARD)
	SceneManager.go_to(HOME_INTERIOR_HUB)


func _tile_in_exit_zone(tile: Vector2i) -> bool:
	return exit_zone_tiles.has_point(tile)


func _player_in_door_zone(world_pos: Vector2) -> bool:
	if _door_zone_world.size.x > 0.0 and _door_zone_world.size.y > 0.0:
		return _door_zone_world.has_point(world_pos)
	return door_zone_tiles.has_point(_world_to_tile(world_pos))


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(TILE_SIZE))),
		int(floor(world_pos.y / float(TILE_SIZE)))
	)


func _ensure_tileset() -> void:
	var tileset: TileSet = null
	if ResourceLoader.exists(Artwork16TileSetBuilder.TILESET_PATH):
		tileset = load(Artwork16TileSetBuilder.TILESET_PATH) as TileSet
	if tileset == null or tileset.get_source_count() == 0:
		tileset = _find_layer_tileset()
	## Prefer the hand-authored tileset. Only generate as a last resort —
	## rebuilding wipes y-sort origins and other hand-tuned tile data.
	if tileset == null or tileset.get_source_count() == 0:
		tileset = Artwork16TileSetBuilder.build_and_save()
	else:
		tileset = Artwork16TileSetBuilder.ensure_additional_sources(tileset)
		Artwork16TileSetBuilder.repair_sheet1_field_animations(tileset)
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
