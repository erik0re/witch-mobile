@tool
extends Node2D

## Second forest map — streamed from a packed authored store for fast scene loads.
## Play uses res://assets/home/craftpix/forest_two_authored.res (TileMapLayers stay empty).
## Edit workflow (headless Godot --path . -s ...):
##   1) res://tools/load_forest_two_authored_cli.gd  — unpack into this scene to paint
##   2) paint in the editor
##   3) res://tools/bake_forest_two_authored_cli.gd — bake pack + clear scene tile data
@export var map_size_tiles: Vector2i = Vector2i(400, 800)
## Modular chunk edge length in tiles (must match the baked authored pack).
@export_range(4, 64, 1) var chunk_size_tiles: int = 10
## World size in chunks (tiles = chunk_size_tiles * world_chunks). Tall 40×80 = two 400×400 blocks.
@export var world_chunks: Vector2i = Vector2i(40, 80)
@export_range(24.0, 96.0, 1.0) var screen_tile_size: float = 48.0
@export var bottom_ui_reserve: float = 120.0
@export var show_map_bounds: bool = true
## When false, bounds only draw in the editor. Parent `_draw` sits behind tiles — use the overlay.
@export var show_map_bounds_in_game: bool = true
@export var map_bounds_color: Color = Color(1.0, 0.92, 0.35, 0.9)
@export var map_bounds_fill: Color = Color(1.0, 0.92, 0.35, 0.07)

## Teal return rectangle on the left. Walk into it to go back to Forest Home.
## Sits in the lower 400×400 block (Y offset +400 from the northern expansion).
@export var show_return_zone: bool = true
@export var return_zone_tiles: Rect2i = Rect2i(-1, 402, 2, 2)
@export var return_zone_color: Color = Color(0.15, 0.78, 0.72, 1.0)
@export var return_zone_fill: Color = Color(0.15, 0.78, 0.72, 0.45)
## Spawn back in Forest Home — must sit OUTSIDE Forest Home's exit zone.
@export var forest_home_spawn_tile: Vector2i = Vector2i(15, 2)

## Owned pets hang out in the witch-shop yard.
@export var pet_spawn_tile: Vector2i = Vector2i(30, 426)
## Ambient tinted pets wander the pet-ranch yard (not owned).
@export var ambient_pet_tile: Vector2i = Vector2i(52, 458)
@export_range(2, 16, 1) var ambient_pet_count: int = 6
@export var interact_radius_px: float = 40.0
## Purple east-edge zone — visitor spawn (mirror of west Forest Home return).
@export var show_east_entry_zone: bool = true
@export var east_entry_zone_tiles: Rect2i = Rect2i(399, 402, 2, 2)

## Procedural filler under authored ground (base green + sin stripes + seeded grass).
@export var filler_ground_seed: float = 17.0

const TILE_SIZE := 16
const FOREST_HOME_HUB := "res://scenes/cottage/CottageHub.tscn"
const COTTAGE_PET_SCRIPT := preload("res://scenes/cottage/CottagePet.gd")
const CHUNK_STREAMER_SCRIPT := preload("res://scenes/cottage/ForestChunkStreamer.gd")
const FILLER_GROUND_SCRIPT := preload("res://scripts/cottage/ForestFillerGround.gd")
const FLOWER_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestFlowerScatter.gd")
const TREE_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestTreeScatter.gd")
const EDGE_BUSH_SCATTER_SCRIPT := preload("res://scripts/cottage/ForestEdgeBushScatter.gd")
const WIND_SCRIPT := preload("res://scripts/cottage/ForestWind.gd")
const NAVIGATION_SCRIPT := preload("res://scripts/cottage/ForestNavigation.gd")
const BOUNDS_OVERLAY_SCRIPT := preload("res://scenes/cottage/ForestMapBoundsOverlay.gd")
const PLOT_MANAGER_SCRIPT := preload("res://scripts/cottage/ForestPlotManager.gd")
const DECOR_MANAGER_SCRIPT := preload("res://scenes/cottage/ForestDecorManager.gd")
const FARM_TILLAGE_SCRIPT := preload("res://scripts/cottage/FarmPlotTillage.gd")

var _transitioning := false
var _was_in_return_zone := false
var _pet_seller: Node2D
var _forest_npcs: Array[Node2D] = []
var _cottage_pets: Array[Node2D] = []
var _ambient_pets: Array[Node2D] = []
var _pet_root: Node2D
var _ambient_root: Node2D
var _chunk_streamer: ForestChunkStreamer
var _filler_ground: ForestFillerGround
var _flower_scatter: ForestFlowerScatter
var _tree_scatter: ForestTreeScatter
var _edge_bush_scatter: ForestEdgeBushScatter
var _wind: ForestWind
var _navigation: ForestNavigation
var _bounds_overlay: Node2D
var _plot_manager: ForestPlotManager
var _decor_manager: ForestDecorManager
var _farm_tillage: FarmPlotTillage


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
	map_size_tiles = Vector2i(
		chunk_size_tiles * maxi(1, world_chunks.x),
		chunk_size_tiles * maxi(1, world_chunks.y),
	)
	var hub := get_parent() as Control
	if hub and not hub.resized.is_connected(_fit_to_parent):
		hub.resized.connect(_fit_to_parent)
	_apply_pending_spawn()
	_sync_return_zone_state_from_player()
	_setup_settlement()
	_setup_decor()
	_setup_filler_ground()
	_setup_flower_scatter()
	_setup_tree_scatter()
	_setup_edge_bush_scatter()
	_setup_wind()
	_setup_navigation()
	_setup_chunk_streamer()
	_setup_farm_tillage()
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


func _setup_tree_scatter() -> void:
	var existing := get_node_or_null("TreeScatterCtrl") as ForestTreeScatter
	if existing != null:
		_tree_scatter = existing
	else:
		_tree_scatter = TREE_SCATTER_SCRIPT.new() as ForestTreeScatter
		_tree_scatter.name = "TreeScatterCtrl"
		add_child(_tree_scatter)
	_tree_scatter.configure(self, filler_ground_seed)


func _setup_edge_bush_scatter() -> void:
	var existing := get_node_or_null("EdgeBushScatterCtrl") as ForestEdgeBushScatter
	if existing != null:
		_edge_bush_scatter = existing
	else:
		_edge_bush_scatter = EDGE_BUSH_SCATTER_SCRIPT.new() as ForestEdgeBushScatter
		_edge_bush_scatter.name = "EdgeBushScatterCtrl"
		add_child(_edge_bush_scatter)
	_edge_bush_scatter.configure(self, filler_ground_seed)
	_edge_bush_scatter.set_gap_rects([return_zone_tiles, east_entry_zone_tiles])


func _setup_wind() -> void:
	var existing := get_node_or_null("ForestWind") as ForestWind
	if existing != null:
		_wind = existing
	else:
		_wind = WIND_SCRIPT.new() as ForestWind
		_wind.name = "ForestWind"
		add_child(_wind)
	_wind.configure(self)


func _setup_navigation() -> void:
	var existing := get_node_or_null("ForestNavigation") as ForestNavigation
	if existing != null:
		_navigation = existing
	else:
		_navigation = NAVIGATION_SCRIPT.new() as ForestNavigation
		_navigation.name = "ForestNavigation"
		add_child(_navigation)


func _setup_chunk_streamer() -> void:
	var player := get_node_or_null("Player") as Node2D
	_chunk_streamer = CHUNK_STREAMER_SCRIPT.new() as ForestChunkStreamer
	_chunk_streamer.name = "ChunkStreamer"
	add_child(_chunk_streamer)
	_chunk_streamer.setup(self, player, TILE_SIZE)
	## Keep player clamp in sync with the expanded world.
	if player != null and player.has_method("refresh_map_bounds"):
		player.refresh_map_bounds()
	if _navigation != null:
		_navigation.configure(
			self,
			Callable(_chunk_streamer, "get_loaded_chunks"),
			chunk_size_tiles,
			float(TILE_SIZE),
		)


func _setup_farm_tillage() -> void:
	var existing := get_node_or_null("FarmPlotTillage") as FarmPlotTillage
	if existing != null:
		_farm_tillage = existing
	else:
		_farm_tillage = FARM_TILLAGE_SCRIPT.new() as FarmPlotTillage
		add_child(_farm_tillage)
	## Stream visuals with chunks; GameState keeps till progress across unload.
	_farm_tillage.setup(self, "forest_two", chunk_size_tiles)
	if _chunk_streamer != null:
		for chunk in _chunk_streamer.get_loaded_chunks():
			_farm_tillage.scatter_chunk(chunk, chunk_size_tiles)


func notify_nav_obstacles_changed() -> void:
	if _navigation != null:
		_navigation.mark_dirty()


func begin_scene_transition() -> void:
	_transitioning = true


func await_initial_load() -> void:
	## Keep the black screen up until the bootstrap ring (not just the center) has trees.
	if _chunk_streamer == null or _tree_scatter == null:
		return
	var center := _chunk_streamer.get_current_chunk()
	var bootstrap_r := ForestChunkStreamer.BOOTSTRAP_RADIUS_CHUNKS
	var ring: Array[Vector2i] = []
	for dy in range(-bootstrap_r, bootstrap_r + 1):
		for dx in range(-bootstrap_r, bootstrap_r + 1):
			var c := center + Vector2i(dx, dy)
			if _chunk_streamer.is_chunk_in_world(c):
				ring.append(c)
	var guard := 180
	while guard > 0:
		var ready := true
		for c in ring:
			if not _chunk_streamer.is_chunk_loaded(c):
				ready = false
				break
		if ready:
			break
		await get_tree().process_frame
		guard -= 1
	for c in ring:
		await _tree_scatter.await_chunk_spawns(c)


func blocks_tree_at_cell(cell: Vector2i) -> bool:
	return _plot_manager != null and _plot_manager.blocks_tree_at(cell)


func is_near_plot_sign(player: Node2D) -> bool:
	return _plot_manager != null and _plot_manager.is_near_sign(player)


func get_near_plot_sign_info(player: Node2D) -> Dictionary:
	if _plot_manager == null:
		return {}
	return _plot_manager.get_near_sign_residents(player)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_refresh_bounds_overlay()
		_sync_return_guide()
		return
	if _transitioning:
		return
	_check_return_zone()
	_refresh_talkable_npcs()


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
			player.apply_spawn_tile(Vector2i(3, 408))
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


func _setup_settlement() -> void:
	## Plot records only — houses/NPCs stream in with their house chunk.
	_plot_manager = PLOT_MANAGER_SCRIPT.new() as ForestPlotManager
	_plot_manager.name = "PlotManager"
	add_child(_plot_manager)
	_plot_manager.setup(self, chunk_size_tiles)
	_pet_seller = null
	_forest_npcs.clear()

	var pet_root := Node2D.new()
	pet_root.name = "CottagePets"
	add_child(pet_root)
	_pet_root = pet_root
	var ambient_root := Node2D.new()
	ambient_root.name = "AmbientPets"
	add_child(ambient_root)
	_ambient_root = ambient_root


func _setup_decor() -> void:
	var existing := get_node_or_null("DecorManager") as ForestDecorManager
	if existing != null:
		_decor_manager = existing
	else:
		_decor_manager = DECOR_MANAGER_SCRIPT.new() as ForestDecorManager
		_decor_manager.name = "DecorManager"
		add_child(_decor_manager)
	_decor_manager.setup(self)


func get_decor_manager() -> ForestDecorManager:
	return _decor_manager


func _refresh_talkable_npcs() -> void:
	_forest_npcs.clear()
	if _plot_manager == null:
		return
	for npc in _plot_manager.get_local_npcs():
		if npc != null and is_instance_valid(npc):
			_forest_npcs.append(npc)
	for npc in _plot_manager.get_visitors():
		if npc != null and is_instance_valid(npc):
			_forest_npcs.append(npc)
	_pet_seller = _plot_manager.get_pet_seller()


func on_forest_chunk_loaded(chunk: Vector2i) -> void:
	if _farm_tillage != null:
		_farm_tillage.scatter_chunk(chunk, chunk_size_tiles)
	if _tile_to_chunk(pet_spawn_tile) == chunk:
		refresh_pet_from_save()
	if _tile_to_chunk(ambient_pet_tile) == chunk:
		_spawn_ambient_pets()
	_refresh_talkable_npcs()
	notify_nav_obstacles_changed()


func on_forest_chunk_unloaded(chunk: Vector2i) -> void:
	if _farm_tillage != null:
		_farm_tillage.clear_chunk(chunk, chunk_size_tiles)
	if _tile_to_chunk(pet_spawn_tile) == chunk:
		_clear_pet_nodes()
	if _tile_to_chunk(ambient_pet_tile) == chunk:
		_clear_ambient_pets()
	_refresh_talkable_npcs()
	notify_nav_obstacles_changed()


func _tile_to_chunk(tile: Vector2i) -> Vector2i:
	var size := float(maxi(1, chunk_size_tiles))
	return Vector2i(int(floor(float(tile.x) / size)), int(floor(float(tile.y) / size)))


func refresh_pet_from_save() -> void:
	_clear_pet_nodes()
	var owned := GameState.get_owned_pets()
	if owned.is_empty() or _pet_root == null:
		return
	## Owned pets live by the witch shop — only while that chunk is loaded.
	if _chunk_streamer != null and not _chunk_streamer.is_chunk_loaded(_tile_to_chunk(pet_spawn_tile)):
		return
	var home := tile_to_world_center(pet_spawn_tile)
	var yard_r := ForestPlotCatalog.yard_radius_px(ForestPlotCatalog.YardSize.MEDIUM) * 0.7
	for i in owned.size():
		var entry: Dictionary = owned[i]
		var pet: CottagePet = COTTAGE_PET_SCRIPT.new() as CottagePet
		pet.name = "CottagePet_%d" % i
		_pet_root.add_child(pet)
		var offset := Vector2(
			float((i % 3) - 1) * float(TILE_SIZE) * 1.5,
			float(int(float(i) / 3.0)) * float(TILE_SIZE) * 1.5
		)
		pet.setup(
			str(entry.get("type", "")),
			home + offset,
			str(entry.get("name", "")),
			str(entry.get("uid", ""))
		)
		pet.configure_wander(home, yard_r)
		_cottage_pets.append(pet)


func _spawn_ambient_pets() -> void:
	_clear_ambient_pets()
	if _ambient_root == null:
		return
	if _chunk_streamer != null and not _chunk_streamer.is_chunk_loaded(_tile_to_chunk(ambient_pet_tile)):
		return
	var home := tile_to_world_center(ambient_pet_tile)
	var yard_r := ForestPlotCatalog.yard_radius_px(ForestPlotCatalog.YardSize.XL) * 0.55
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(ambient_pet_tile.x, ambient_pet_tile.y, int(filler_ground_seed) ^ 0xA71C))
	## Prefer sprite pets so color tints read clearly; sprinkle a crow ball.
	var roster: Array[String] = [
		PetCatalog.PET_CAT,
		PetCatalog.PET_TOAD,
		PetCatalog.PET_CAT,
		PetCatalog.PET_TOAD,
		PetCatalog.PET_CROW,
	]
	for i in ambient_pet_count:
		var pet: CottagePet = COTTAGE_PET_SCRIPT.new() as CottagePet
		pet.name = "AmbientPet_%d" % i
		_ambient_root.add_child(pet)
		var pet_type := roster[i % roster.size()]
		var ang := TAU * (float(i) + 0.35) / float(maxi(ambient_pet_count, 1))
		var dist := yard_r * rng.randf_range(0.2, 0.85)
		var spawn := home + Vector2(cos(ang), sin(ang)) * dist
		pet.setup(pet_type, spawn, "Visitor %s" % PetCatalog.display_name(pet_type), "ambient_%d" % i)
		pet.configure_wander(home, yard_r)
		pet.set_tint(_random_pet_tint(rng))
		_ambient_pets.append(pet)


func _random_pet_tint(rng: RandomNumberGenerator) -> Color:
	## Soft HSV washes — readable on cat/toad pixels without neon blowouts.
	var h := rng.randf()
	var s := rng.randf_range(0.22, 0.58)
	var v := rng.randf_range(0.82, 1.08)
	return Color.from_hsv(h, s, v)


func _clear_pet_nodes() -> void:
	for pet in _cottage_pets:
		if is_instance_valid(pet):
			pet.queue_free()
	_cottage_pets.clear()


func _clear_ambient_pets() -> void:
	for pet in _ambient_pets:
		if is_instance_valid(pet):
			pet.queue_free()
	_ambient_pets.clear()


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


func get_talkable_npcs() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for npc in _forest_npcs:
		if npc != null and is_instance_valid(npc):
			alive.append(npc)
	_forest_npcs = alive
	return _forest_npcs


func get_nearest_forest_npc(player: Node2D) -> Node2D:
	if player == null:
		return null
	var best: Node2D = null
	var best_d := interact_radius_px
	for npc in get_talkable_npcs():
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
