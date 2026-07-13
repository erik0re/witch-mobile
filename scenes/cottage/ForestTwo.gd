@tool
extends Node2D

## Second forest map — paint freely with the artwork16 tileset.
@export var map_size_tiles: Vector2i = Vector2i(20, 24)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
@export var show_map_bounds_in_game: bool = false
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

## Teal return rectangle on the left. Walk into it to go back to Forest Home.
@export var show_return_zone: bool = true
@export var return_zone_tiles: Rect2i = Rect2i(0, 7, 2, 3)
@export var return_zone_color: Color = Color(0.15, 0.78, 0.72, 1.0)
@export var return_zone_fill: Color = Color(0.15, 0.78, 0.72, 0.45)
## Spawn back in Forest Home — must sit OUTSIDE Forest Home's exit zone.
@export var forest_home_spawn_tile: Vector2i = Vector2i(15, 2)

## Pet keeper stand + pet field spawn (away from the return zone).
@export var pet_seller_tile: Vector2i = Vector2i(8, 10)
@export var pet_spawn_tile: Vector2i = Vector2i(11, 12)
@export var interact_radius_px: float = 40.0

const TILE_SIZE := 16
const FOREST_HOME_HUB := "res://scenes/cottage/CottageHub.tscn"

var _transitioning := false
var _was_in_return_zone := false
var _pet_seller: PetSeller
var _cottage_pet: CottagePet


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
	_sync_return_guide()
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
	_sync_return_zone_state_from_player()
	_setup_pet_system()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		if show_map_bounds:
			queue_redraw()
		_sync_return_guide()
		return
	if _transitioning:
		return
	_check_return_zone()


func _draw() -> void:
	if show_map_bounds and (Engine.is_editor_hint() or show_map_bounds_in_game):
		var size_px := Vector2(float(map_size_tiles.x * TILE_SIZE), float(map_size_tiles.y * TILE_SIZE))
		var rect := Rect2(Vector2.ZERO, size_px)
		draw_rect(rect, map_bounds_fill, true)
		draw_rect(rect, map_bounds_color, false, 2.0)


func _sync_return_guide() -> void:
	var guide := get_node_or_null("ReturnZoneGuide") as Node2D
	if guide == null:
		return
	if guide.has_method("set_zone_rect"):
		guide.set_zone_rect(return_zone_tiles)
	if "outline_color" in guide:
		guide.outline_color = return_zone_color
	if "fill_color" in guide:
		guide.fill_color = return_zone_fill
	if "show_guide" in guide:
		guide.show_guide = show_return_zone
	if "tile_size" in guide:
		guide.tile_size = TILE_SIZE
	guide.visible = show_return_zone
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
			player.apply_spawn_tile(Vector2i(3, 8))
	var facing := GameState.consume_pending_facing()
	if facing >= 0 and player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(facing)
	elif player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(CottagePlayer.Facing.RIGHT)


func _sync_return_zone_state_from_player() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		_was_in_return_zone = false
		return
	_was_in_return_zone = _tile_in_return_zone(_world_to_tile(player.position))


func _check_return_zone() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var in_zone := _tile_in_return_zone(_world_to_tile(player.position))
	var entered := in_zone and not _was_in_return_zone
	_was_in_return_zone = in_zone
	if not entered:
		return
	_transitioning = true
	GameState.set_pending_spawn(forest_home_spawn_tile)
	GameState.set_pending_facing(CottagePlayer.Facing.LEFT)
	SceneManager.go_to(FOREST_HOME_HUB)


func _tile_in_return_zone(tile: Vector2i) -> bool:
	return return_zone_tiles.has_point(tile)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(TILE_SIZE))),
		int(floor(world_pos.y / float(TILE_SIZE)))
	)


func tile_to_world_center(tile: Vector2i) -> Vector2:
	var half := float(TILE_SIZE) * 0.5
	return Vector2(float(tile.x * TILE_SIZE) + half, float(tile.y * TILE_SIZE) + half)


func _setup_pet_system() -> void:
	_pet_seller = PetSeller.new()
	_pet_seller.name = "PetSeller"
	add_child(_pet_seller)
	_pet_seller.position = tile_to_world_center(pet_seller_tile)

	_cottage_pet = CottagePet.new()
	_cottage_pet.name = "CottagePet"
	add_child(_cottage_pet)
	refresh_pet_from_save()


func refresh_pet_from_save() -> void:
	if _cottage_pet == null:
		return
	if GameState.has_pet() and PetCatalog.is_valid(GameState.pet_id):
		_cottage_pet.setup(GameState.pet_id, tile_to_world_center(pet_spawn_tile))
	else:
		_cottage_pet.clear()


func adopt_pet(pet_id: String) -> void:
	if not PetCatalog.is_valid(pet_id):
		return
	GameState.set_pet_id(pet_id)
	if _cottage_pet:
		_cottage_pet.setup(pet_id, tile_to_world_center(pet_spawn_tile))


func get_pet_seller() -> PetSeller:
	return _pet_seller


func get_cottage_pet() -> CottagePet:
	return _cottage_pet


func is_near_seller(player: Node2D) -> bool:
	if player == null or _pet_seller == null:
		return false
	return player.position.distance_to(_pet_seller.position) <= interact_radius_px


func is_near_pet(player: Node2D) -> bool:
	if player == null or _cottage_pet == null or not _cottage_pet.visible:
		return false
	return player.position.distance_to(_cottage_pet.position) <= interact_radius_px


func _ensure_tileset() -> void:
	var tileset: TileSet = null
	const BUILDER := preload("res://scripts/cottage/Artwork16TileSetBuilder.gd")
	if ResourceLoader.exists(BUILDER.TILESET_PATH):
		tileset = load(BUILDER.TILESET_PATH) as TileSet
	if tileset == null or tileset.get_source_count() == 0:
		tileset = _find_layer_tileset()
	if tileset == null or tileset.get_source_count() == 0 or not BUILDER.has_flower_animations(tileset):
		tileset = BUILDER.build_and_save()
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
