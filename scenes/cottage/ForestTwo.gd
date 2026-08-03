@tool
extends Node2D

## Second forest map — streamed from a packed authored store for fast scene loads.
## Play uses res://assets/home/craftpix/forest_two_authored.res (TileMapLayers stay empty).
## Edit workflow (headless Godot --path . -s ...):
##   1) res://tools/load_forest_two_authored_cli.gd  — unpack into this scene to paint
##   2) paint in the editor
##   3) res://tools/bake_forest_two_authored_cli.gd — bake pack + clear scene tile data
@export var map_size_tiles: Vector2i = Vector2i(400, 400)
## Modular chunk edge length in tiles (must match the baked authored pack).
@export_range(4, 64, 1) var chunk_size_tiles: int = 10
## Square world measured in chunks (world tiles = chunk_size_tiles * world_chunk_count).
@export_range(4, 128, 1) var world_chunk_count: int = 40
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
## When false, bounds only draw in the editor. Parent `_draw` sits behind tiles — use the overlay.
@export var show_map_bounds_in_game: bool = true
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
## Extra talkable villager elsewhere in the field.
@export var forest_npc_tile: Vector2i = Vector2i(15, 7)
@export var interact_radius_px: float = 40.0

## Procedural filler under authored ground (base green + sin stripes + seeded grass).
@export var filler_ground_seed: float = 17.0

const TILE_SIZE := 16
const FOREST_HOME_HUB := "res://scenes/cottage/CottageHub.tscn"
const PET_SELLER_SCRIPT := preload("res://scenes/cottage/PetSeller.gd")
const FOREST_NPC_SCRIPT := preload("res://scenes/cottage/ForestNpc.gd")
const COTTAGE_PET_SCRIPT := preload("res://scenes/cottage/CottagePet.gd")
const CHUNK_STREAMER_SCRIPT := preload("res://scenes/cottage/ForestChunkStreamer.gd")
const FILLER_GROUND_SCRIPT := preload("res://scripts/cottage/ForestFillerGround.gd")
const FLOWER_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestFlowerScatter.gd")
const BOUNDS_OVERLAY_SCRIPT := preload("res://scenes/cottage/ForestMapBoundsOverlay.gd")

var _transitioning := false
var _was_in_return_zone := false
var _pet_seller: Node2D
var _forest_npcs: Array[Node2D] = []
var _cottage_pets: Array[Node2D] = []
var _pet_root: Node2D
var _chunk_streamer: ForestChunkStreamer
var _filler_ground: ForestFillerGround
var _flower_scatter: ForestFlowerScatter
var _bounds_overlay: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_tileset()
	_apply_nearest_filter()
	_sync_return_guide()
	_ensure_bounds_overlay()
	if Engine.is_editor_hint():
		## Keep editor placement — do not zero position (lets you pan the map while painting).
		scale = Vector2.ONE
		_refresh_bounds_overlay()
		var parent := get_parent() as Control
		if parent and not parent.resized.is_connected(_fit_to_parent):
			parent.resized.connect(_fit_to_parent)
		return
	## Headless bake tools set this so tiles decode without starting streamer/pets.
	if bool(get_meta("forest_bake_mode", false)):
		return
	map_size_tiles = Vector2i(chunk_size_tiles * world_chunk_count, chunk_size_tiles * world_chunk_count)
	var hub := get_parent() as Control
	if hub and not hub.resized.is_connected(_fit_to_parent):
		hub.resized.connect(_fit_to_parent)
	_apply_pending_spawn()
	_sync_return_zone_state_from_player()
	_setup_pet_system()
	_setup_filler_ground()
	_setup_flower_scatter()
	_setup_chunk_streamer()
	_refresh_bounds_overlay()


func _setup_filler_ground() -> void:
	var existing := get_node_or_null("FillerGround") as ForestFillerGround
	if existing != null:
		_filler_ground = existing
	else:
		_filler_ground = FILLER_GROUND_SCRIPT.new() as ForestFillerGround
		_filler_ground.name = "FillerGround"
		add_child(_filler_ground)
		move_child(_filler_ground, 0)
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


func _setup_chunk_streamer() -> void:
	var player := get_node_or_null("Player") as Node2D
	_chunk_streamer = CHUNK_STREAMER_SCRIPT.new() as ForestChunkStreamer
	_chunk_streamer.name = "ChunkStreamer"
	add_child(_chunk_streamer)
	_chunk_streamer.setup(self, player, TILE_SIZE)
	## Keep player clamp in sync with the expanded world.
	if player != null and player.has_method("refresh_map_bounds"):
		player.refresh_map_bounds()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_refresh_bounds_overlay()
		_sync_return_guide()
		return
	if _transitioning:
		return
	_check_return_zone()


func _ensure_bounds_overlay() -> void:
	_bounds_overlay = get_node_or_null("MapBoundsOverlay") as Node2D
	if _bounds_overlay == null:
		## Fallback if the scene node was deleted — keep play/editor drawing working.
		_bounds_overlay = Node2D.new()
		_bounds_overlay.name = "MapBoundsOverlay"
		_bounds_overlay.set_script(BOUNDS_OVERLAY_SCRIPT)
		add_child(_bounds_overlay)
		if Engine.is_editor_hint():
			_bounds_overlay.owner = get_tree().edited_scene_root if get_tree() else self
	_bounds_overlay.z_index = 200
	_bounds_overlay.z_as_relative = false


func _refresh_bounds_overlay() -> void:
	_ensure_bounds_overlay()
	if _bounds_overlay == null:
		return
	var visible_now := show_map_bounds and (Engine.is_editor_hint() or show_map_bounds_in_game)
	if "show_guide" in _bounds_overlay:
		_bounds_overlay.show_guide = visible_now
	_bounds_overlay.visible = visible_now
	if not visible_now:
		return
	if "tile_size" in _bounds_overlay:
		_bounds_overlay.tile_size = TILE_SIZE
	if "size_tiles" in _bounds_overlay:
		_bounds_overlay.size_tiles = map_size_tiles
	if "fill_color" in _bounds_overlay:
		_bounds_overlay.fill_color = map_bounds_fill
	if "outline_color" in _bounds_overlay:
		_bounds_overlay.outline_color = map_bounds_color
	_bounds_overlay.queue_redraw()


func _draw() -> void:
	## Bounds are drawn by MapBoundsOverlay above TileMapLayers.
	pass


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
	var seller: Node2D = PET_SELLER_SCRIPT.new()
	seller.name = "PetSeller"
	seller.position = tile_to_world_center(pet_seller_tile)
	add_child(seller)
	_pet_seller = seller

	_forest_npcs.clear()
	_spawn_forest_npc("Ash", "Hi!", forest_npc_tile)
	_spawn_forest_npc("Mira", "Hi!", Vector2i(4, 5))
	_spawn_forest_npc("Lila", "Hi!", Vector2i(17, 11))
	_spawn_forest_npc("Ren", "Hi!", Vector2i(6, 18))
	_spawn_forest_npc("Nova", "Hi!", Vector2i(14, 16))
	_spawn_forest_npc("Elara", "Hi!", Vector2i(10, 4))

	var pet_root := Node2D.new()
	pet_root.name = "CottagePets"
	add_child(pet_root)
	_pet_root = pet_root
	refresh_pet_from_save()


func _spawn_forest_npc(npc_name: String, line: String, tile: Vector2i) -> void:
	var npc: ForestNpc = FOREST_NPC_SCRIPT.new() as ForestNpc
	npc.name = "NPC_%s" % npc_name
	npc.speaker_name = npc_name
	npc.talk_line = line
	npc.appearance_seed = int(hash(npc_name))
	npc.position = tile_to_world_center(tile)
	add_child(npc)
	_forest_npcs.append(npc)


func refresh_pet_from_save() -> void:
	_clear_pet_nodes()
	var owned := GameState.get_owned_pets()
	if owned.is_empty() or _pet_root == null:
		return
	for i in owned.size():
		var entry: Dictionary = owned[i]
		var pet: CottagePet = COTTAGE_PET_SCRIPT.new() as CottagePet
		pet.name = "CottagePet_%d" % i
		_pet_root.add_child(pet)
		var offset := Vector2(
			float((i % 3) - 1) * float(TILE_SIZE) * 1.5,
			float(i / 3) * float(TILE_SIZE) * 1.5
		)
		pet.setup(
			str(entry.get("type", "")),
			tile_to_world_center(pet_spawn_tile) + offset,
			str(entry.get("name", "")),
			str(entry.get("uid", ""))
		)
		_cottage_pets.append(pet)


func _clear_pet_nodes() -> void:
	for pet in _cottage_pets:
		if is_instance_valid(pet):
			pet.queue_free()
	_cottage_pets.clear()


func adopt_pet(pet_type: String, pet_name: String) -> bool:
	if not GameState.adopt_pet(pet_type, pet_name):
		return false
	refresh_pet_from_save()
	return true


func trade_pet(uid: String, pet_type: String, pet_name: String) -> bool:
	if not GameState.trade_pet(uid, pet_type, pet_name):
		return false
	refresh_pet_from_save()
	return true


func get_pet_seller() -> Node2D:
	return _pet_seller


func get_forest_npc() -> Node2D:
	## Back-compat: first talkable villager.
	if _forest_npcs.is_empty():
		return null
	return _forest_npcs[0]


func get_nearest_forest_npc(player: Node2D) -> Node2D:
	if player == null:
		return null
	var best: Node2D = null
	var best_d := interact_radius_px
	for npc in _forest_npcs:
		if not is_instance_valid(npc):
			continue
		var d := player.position.distance_to(npc.position)
		if d <= best_d:
			best_d = d
			best = npc
	return best


func get_cottage_pet() -> Node2D:
	## Nearest visible pet, for simple interactions.
	for pet in _cottage_pets:
		if is_instance_valid(pet) and pet.visible:
			return pet
	return null


func get_cottage_pets() -> Array[Node2D]:
	return _cottage_pets.duplicate()


func is_near_seller(player: Node2D) -> bool:
	if player == null or _pet_seller == null:
		return false
	return player.position.distance_to(_pet_seller.position) <= interact_radius_px


func is_near_forest_npc(player: Node2D) -> bool:
	return get_nearest_forest_npc(player) != null


func set_npc_wander_enabled(enabled: bool) -> void:
	if _pet_seller != null and _pet_seller.has_method("set_wander_enabled"):
		_pet_seller.set_wander_enabled(enabled)
	for npc in _forest_npcs:
		if npc != null and is_instance_valid(npc) and npc.has_method("set_wander_enabled"):
			npc.set_wander_enabled(enabled)


func is_near_pet(player: Node2D) -> bool:
	return get_nearest_pet(player) != null


func get_nearest_pet(player: Node2D) -> Node2D:
	if player == null:
		return null
	var best: Node2D = null
	var best_d := interact_radius_px
	for pet in _cottage_pets:
		if not is_instance_valid(pet) or not pet.visible:
			continue
		var d := player.position.distance_to(pet.position)
		if d <= best_d:
			best_d = d
			best = pet
	return best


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
		## Append interior / house prop atlases if missing (safe; no wipe).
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
		_refresh_bounds_overlay()
		return
	var parent := get_parent() as Control
	if parent == null or parent.size.x <= 0.0:
		return
	var fit := screen_tile_size / float(TILE_SIZE)
	scale = Vector2(fit, fit)
	position = Vector2.ZERO
	_refresh_bounds_overlay()
	var player := get_node_or_null("Player")
	if player != null and player.has_method("refresh_map_bounds"):
		player.refresh_map_bounds()
