@tool
extends Node2D

## Cottage forest home map using custom 16×16 tiles. Paint inside the yellow rectangle.
@export var map_size_tiles: Vector2i = Vector2i(40, 48)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

## Tiles in front of the stump house's door: the house sits on this footprint
## and scatter trees keep clear of it.
@export var door_zone_tiles: Rect2i = Rect2i(7, 11, 3, 2)

## Owned pets at home wander here, just right of the stump-house door.
@export var pet_home_tile: Vector2i = Vector2i(10, 14)
@export var pet_wander_radius_tiles: float = 6.0
## Tree-free margin (tiles) around the stump house and around the pet yard.
## Tree canopies rise far above their trunks, so trees below the yard would
## hide the pets; the margin below is larger.
@export var house_clearing_tiles: int = 5
@export var yard_clearing_side_tiles: int = 4
@export var yard_clearing_below_tiles: int = 9

## Procedural filler under authored ground.
@export var filler_ground_seed: float = 17.0

const TILE_SIZE := TileMath.TILE_PX
const FILLER_GROUND_SCRIPT := preload("res://scripts/cottage/ForestFillerGround.gd")
const FLOWER_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestFlowerScatter.gd")
const TREE_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestTreeScatter.gd")
const EDGE_BUSH_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestEdgeBushScatter.gd")
const WIND_SCRIPT := preload("res://scripts/cottage/ForestWind.gd")
const CLOUD_SHADOW_SCRIPT := preload("res://scripts/cottage/CloudShadowOverlay.gd")
const FARM_TILLAGE_SCRIPT := preload("res://scripts/cottage/FarmPlotTillage.gd")
const DECOR_MANAGER_SCRIPT := preload("res://scenes/cottage/ForestDecorManager.gd")

var _transitioning := false
var _farm_tillage: FarmPlotTillage
var _decor_manager: ForestDecorManager
var _filler_ground: ForestFillerGround
var _flower_scatter: ForestFlowerScatter
var _tree_scatter: ForestTreeScatter
var _edge_bush_scatter: ForestEdgeBushScatter
var _wind: ForestWind
var _cloud_shadows: CloudShadowOverlay


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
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
	_setup_filler_ground()
	_setup_flower_scatter()
	_setup_tree_scatter()
	_setup_edge_bush_scatter()
	_setup_wind()
	_setup_cloud_shadows()
	_setup_farm_tillage()
	_upgrade_buildings_house()
	_spawn_home_pets()
	## Stumps are placed and decorated only on the playable home map, not when
	## this map is drawn as a job screen's backdrop (parent is a SubViewport).
	if hub != null:
		_setup_decor()
	_apply_pending_spawn()


func refresh_pet_from_save() -> void:
	_spawn_home_pets()


func _spawn_home_pets() -> void:
	var home := Vector2((Vector2(pet_home_tile) + Vector2(0.5, 0.5)) * float(TILE_SIZE))
	var radius := pet_wander_radius_tiles * float(TILE_SIZE)
	CottageMapLib.spawn_owned_home_pets(self, home, radius)


func _setup_farm_tillage() -> void:
	var existing := get_node_or_null("FarmPlotTillage") as FarmPlotTillage
	if existing != null:
		_farm_tillage = existing
	else:
		_farm_tillage = FARM_TILLAGE_SCRIPT.new() as FarmPlotTillage
		add_child(_farm_tillage)
	_farm_tillage.setup(self, "forest_home")


func _setup_decor() -> void:
	_decor_manager = get_node_or_null("DecorManager") as ForestDecorManager
	if _decor_manager == null:
		_decor_manager = DECOR_MANAGER_SCRIPT.new() as ForestDecorManager
		_decor_manager.name = "DecorManager"
		add_child(_decor_manager)
	_decor_manager.setup(self)


func get_decor_manager() -> ForestDecorManager:
	return _decor_manager


func _upgrade_buildings_house() -> void:
	## Home is the stump house. Buildings tiles (if any) are only a footprint.
	var buildings := get_node_or_null("Buildings") as TileMapLayer
	if buildings != null:
		for cell in buildings.get_used_cells():
			buildings.erase_cell(cell)
	var existing := get_node_or_null("House_home")
	if existing != null:
		existing.queue_free()
	var tex := load(ForestHouseProp.STUMP_HOUSE_PATH) as Texture2D
	if tex == null:
		return
	ForestHouseProp.spawn(self, tex, _home_house_feet_world(), "House_home")


func _home_house_feet_world() -> Vector2:
	var tile := Vector2i(
		door_zone_tiles.position.x + int(floor(float(door_zone_tiles.size.x) * 0.5)),
		door_zone_tiles.position.y + maxi(0, door_zone_tiles.size.y - 1),
	)
	return Vector2((float(tile.x) + 0.5) * float(TILE_SIZE), (float(tile.y) + 0.85) * float(TILE_SIZE))


func blocks_tree_at_cell(cell: Vector2i) -> bool:
	## Keep scatter trees off the stump house, its door apron, and the pet yard.
	var zone := door_zone_tiles
	var m := house_clearing_tiles
	## The house art rises ~8 tiles above its door.
	var house_pad := Rect2i(zone.position.x - m, zone.position.y - 8 - m, zone.size.x + m * 2, zone.size.y + 8 + m * 2)
	if house_pad.has_point(cell):
		return true
	var r := int(ceil(pet_wander_radius_tiles))
	var side := yard_clearing_side_tiles
	var yard_pad := Rect2i(
		pet_home_tile.x - r - side, pet_home_tile.y - r - side,
		(r + side) * 2 + 1, r * 2 + side + yard_clearing_below_tiles + 1,
	)
	return yard_pad.has_point(cell)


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


func _setup_cloud_shadows() -> void:
	var existing := get_node_or_null("CloudShadowOverlay") as CloudShadowOverlay
	if existing != null:
		_cloud_shadows = existing
	else:
		_cloud_shadows = CLOUD_SHADOW_SCRIPT.new() as CloudShadowOverlay
		_cloud_shadows.name = "CloudShadowOverlay"
		add_child(_cloud_shadows)
	_cloud_shadows.configure(filler_ground_seed)


func await_initial_load() -> void:
	## Full-map tree / edge-bush queues drain under the loading screen.
	if _tree_scatter != null:
		await _tree_scatter.await_spawn_queue_idle()
	if _edge_bush_scatter != null:
		await _edge_bush_scatter.await_spawn_queue_idle()


func begin_scene_transition() -> void:
	_transitioning = true


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		if show_map_bounds:
			queue_redraw()
		return
	if _transitioning:
		return


func _draw() -> void:
	if show_map_bounds and (Engine.is_editor_hint() or show_map_bounds_in_game):
		var size_px := Vector2(float(map_size_tiles.x * TILE_SIZE), float(map_size_tiles.y * TILE_SIZE))
		var rect := Rect2(Vector2.ZERO, size_px)
		draw_rect(rect, map_bounds_fill, true)
		draw_rect(rect, map_bounds_color, false, 2.0)


func _apply_pending_spawn() -> void:
	## Default: just south of the stump-house door, facing the camera.
	CottageMapLib.apply_pending_spawn(
		self, Vector2i(8, 13), CottagePlayer.Facing.FORWARD
	)


func _ensure_tileset() -> void:
	Artwork16TileSetBuilder.ensure_map_tileset(self, true)
	_apply_nearest_filter()


func _apply_nearest_filter() -> void:
	CottageMapLib.apply_nearest_filter(self)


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
