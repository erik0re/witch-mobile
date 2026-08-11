class_name ForestPlotManager
extends Node
## Forest Two home/shop plots. Plot data is always available for tree blocking /
## door logic; houses, signs, and locals stream in/out with their house chunk.

const TILE_PX := 16.0
## Legacy tile fallback before the house texture is scanned.
const DOOR_ZONE_SIZE := Vector2i(1, 1)
const SIGN_INTERACT_PX := 28.0
const SIGNPOST_SCALE := 1.0
const EAST_ENTRY_ZONE := Rect2i(399, 402, 2, 2)
const EAST_SPAWN_TILE := Vector2i(398, 403)
const MAX_VISITORS := 2
const VISITOR_SPAWN_MIN := 18.0
const VISITOR_SPAWN_MAX := 36.0
const VISITOR_BROWSE_MIN := 100.0
const VISITOR_BROWSE_MAX := 140.0
const SHOP_INTERIOR_HUB := "res://scenes/cottage/ShopInteriorHub.tscn"
const FOREST_TWO_HUB := "res://scenes/cottage/ForestTwoHub.tscn"
const ZONE_GUIDE_SCRIPT := preload("res://scenes/cottage/ForestZoneGuide.gd")
const FOREST_NPC_SCRIPT := preload("res://scenes/cottage/ForestNpc.gd")
const PET_SELLER_SCRIPT := preload("res://scenes/cottage/PetSeller.gd")

var _forest: Node2D
var _chunk_size_tiles: int = 10
var _plots: Array[Dictionary] = [] ## runtime plot records
var _door_was_inside: Dictionary = {} ## plot_id -> bool
var _visitors: Array[Node2D] = []
var _visitor_spawn_timer := 8.0
var _visitor_name_i := 0
var _pet_seller: Node2D
var _local_npcs: Array[Node2D] = []
var _chunk_loaded: Callable = Callable() ## (Vector2i) -> bool
## Amortize house/NPC/sign spawn so several plots finishing the same second don't hitch.
var _visual_spawn_queue: Array[Dictionary] = []


func setup(forest: Node2D, chunk_size_tiles: int = 10) -> void:
	_forest = forest
	_chunk_size_tiles = maxi(1, chunk_size_tiles)
	_plots.clear()
	_local_npcs.clear()
	_visitors.clear()
	_door_was_inside.clear()
	_visual_spawn_queue.clear()
	_pet_seller = null
	_build_plot_data()
	_sync_east_entry_guide()
	_visitor_spawn_timer = randf_range(6.0, 14.0)
	set_process(true)


func set_chunk_loaded_checker(cb: Callable) -> void:
	_chunk_loaded = cb


func rebind_chunk_size(chunk_size_tiles: int) -> void:
	_chunk_size_tiles = maxi(1, chunk_size_tiles)
	for plot in _plots:
		plot["house_chunk"] = _tile_to_chunk(plot["house_tile"] as Vector2i)


func get_pet_seller() -> Node2D:
	return _pet_seller if _pet_seller != null and is_instance_valid(_pet_seller) else null


func get_local_npcs() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for npc in _local_npcs:
		if npc != null and is_instance_valid(npc):
			alive.append(npc)
	_local_npcs = alive
	return _local_npcs


func get_visitors() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for v in _visitors:
		if v != null and is_instance_valid(v):
			alive.append(v)
	_visitors = alive
	return _visitors


func get_witch_stand_world() -> Vector2:
	for plot in _plots:
		if plot.get("id") == &"witch_shop":
			return plot.get("stand_world") as Vector2
	return Vector2(28.0, 422.0) * TILE_PX


func blocks_tree_at(cell: Vector2i) -> bool:
	for plot in _plots:
		var center: Vector2i = plot.get("center_tile") as Vector2i
		var r: int = int(plot.get("yard_radius_tiles"))
		var dx := cell.x - center.x
		var dy := cell.y - center.y
		if dx * dx + dy * dy <= (r + 1) * (r + 1):
			return true
	return false


func scatter_chunk(chunk: Vector2i, _chunk_size: int = 0) -> void:
	for plot in _plots:
		if bool(plot.get("loaded", false)):
			continue
		if (plot.get("house_chunk") as Vector2i) != chunk:
			continue
		if _visual_spawn_queue.has(plot):
			continue
		_visual_spawn_queue.append(plot)


func clear_chunk(chunk: Vector2i) -> void:
	var kept: Array[Dictionary] = []
	for plot in _visual_spawn_queue:
		if (plot.get("house_chunk") as Vector2i) != chunk:
			kept.append(plot)
	_visual_spawn_queue = kept
	for plot in _plots:
		if not bool(plot.get("loaded", false)):
			continue
		if (plot.get("house_chunk") as Vector2i) != chunk:
			continue
		_despawn_plot_visuals(plot)


func _process(delta: float) -> void:
	if _forest == null or Engine.is_editor_hint():
		return
	if "_transitioning" in _forest and bool(_forest.get("_transitioning")):
		return
	if not _visual_spawn_queue.is_empty():
		var plot: Dictionary = _visual_spawn_queue.pop_front()
		if not bool(plot.get("loaded", false)):
			_spawn_plot_visuals(plot)
	_check_door_zones()
	_tick_visitors(delta)


func get_near_sign_residents(player: Node2D) -> Dictionary:
	if player == null:
		return {}
	var best: Dictionary = {}
	var best_d := SIGN_INTERACT_PX
	for plot in _plots:
		if not bool(plot.get("loaded", false)):
			continue
		var sign_node: Node2D = plot.get("sign") as Node2D
		if sign_node == null or not is_instance_valid(sign_node):
			continue
		var d := player.position.distance_to(sign_node.position)
		if d <= best_d:
			best_d = d
			best = {
				"title": str(plot.get("display_name", "Home")),
				"body": str(plot.get("residents_text", "")),
			}
	return best


func is_near_sign(player: Node2D) -> bool:
	return not get_near_sign_residents(player).is_empty()


func _build_plot_data() -> void:
	## Data only — no Node2D houses/NPCs yet (those stream with the house chunk).
	## Door pixel scans wait until the plot's chunk loads.
	for def in ForestPlotCatalog.all_plots():
		var size: ForestPlotCatalog.YardSize = def["yard_size"]
		var center: Vector2i = def["center_tile"]
		var radius_tiles: int = ForestPlotCatalog.YARD_RADIUS_TILES[size]
		var house_tile := center + Vector2i(0, -2)
		var locals: Array = def["locals"] as Array
		var plot := {
			"id": def["id"],
			"display_name": def["display_name"],
			"home_variant": str(def.get("home_variant", "one_room_home")),
			"interior_hub": str(def.get("interior_hub", SHOP_INTERIOR_HUB)),
			"interior_spawn": def.get("interior_spawn", Vector2i(8, 8)) as Vector2i,
			"center_tile": center,
			"yard_radius_tiles": radius_tiles,
			"yard_radius_px": ForestPlotCatalog.yard_radius_px(size),
			"house_tile": house_tile,
			"house_chunk": _tile_to_chunk(house_tile),
			"house_texture": def["house_texture"],
			"door_zone": Rect2i(house_tile.x, house_tile.y, DOOR_ZONE_SIZE.x, DOOR_ZONE_SIZE.y),
			"door_zone_world": Rect2(),
			"return_tile": Vector2i(house_tile.x, house_tile.y + 1),
			"stand_world": _tile_center(center),
			"locals": locals,
			"residents_text": _resident_names(locals),
			"sign_tile": house_tile + Vector2i(3, 1),
			"loaded": false,
			## Locals stay spawned for the session; only house/sign stream with chunks.
			"locals_spawned": false,
			"house": null,
			"door_guide": null,
			"sign": null,
			"npc_nodes": [],
		}
		_plots.append(plot)
		_door_was_inside[def["id"]] = false


func _spawn_plot_visuals(plot: Dictionary) -> void:
	if bool(plot.get("loaded", false)):
		return
	var house_tex: Texture2D = plot["house_texture"] as Texture2D
	var house_tile: Vector2i = plot["house_tile"] as Vector2i
	var feet_world := _tile_center(house_tile)
	var door_world := ForestHouseProp.door_entry_zone_world(house_tex, feet_world)
	plot["door_zone_world"] = door_world
	## Keep a tile rect for return/sign placement near the door sill.
	var door_tile := Vector2i(
		int(floor(door_world.get_center().x / TILE_PX)),
		int(floor(door_world.end.y / TILE_PX)),
	)
	plot["door_zone"] = Rect2i(door_tile.x, door_tile.y, 1, 1)
	plot["return_tile"] = Vector2i(door_tile.x, door_tile.y + 1)
	plot["sign_tile"] = Vector2i(door_tile.x + 1, door_tile.y + 1)
	var house := _spawn_house(house_tex, house_tile, String(plot["id"]))
	var guide := _spawn_door_guide_world(door_world, String(plot["display_name"]))
	var sign_node := _spawn_signpost(plot["sign_tile"] as Vector2i, String(plot["id"]))
	plot["house"] = house
	plot["door_guide"] = guide
	plot["sign"] = sign_node
	if not bool(plot.get("locals_spawned", false)):
		var npc_nodes: Array[Node2D] = []
		_spawn_locals_for_plot(plot, plot["locals"] as Array, npc_nodes)
		plot["npc_nodes"] = npc_nodes
		plot["locals_spawned"] = true
	else:
		## Keep alive locals; drop stale refs.
		var alive: Array[Node2D] = []
		for npc_v in plot.get("npc_nodes", []) as Array:
			var npc: Node2D = npc_v as Node2D
			if npc != null and is_instance_valid(npc):
				alive.append(npc)
		plot["npc_nodes"] = alive
	plot["loaded"] = true
	if _forest != null and _forest.has_method("_refresh_talkable_npcs"):
		_forest.call("_refresh_talkable_npcs")
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")


func _despawn_plot_visuals(plot: Dictionary) -> void:
	if not bool(plot.get("loaded", false)):
		return
	## Unload house/sign only. Locals stay in the world so they never pop away
	## when the player walks a bit and the house chunk streams out.
	for key in ["house", "door_guide", "sign"]:
		var node: Node2D = plot.get(key) as Node2D
		if node != null and is_instance_valid(node):
			node.queue_free()
		plot[key] = null
	plot["loaded"] = false
	_door_was_inside[plot["id"]] = false
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")


func _resident_names(locals: Array) -> String:
	var names: PackedStringArray = PackedStringArray()
	for info_v in locals:
		var info: Dictionary = info_v as Dictionary
		names.append(str(info.get("name", "Someone")))
	if names.is_empty():
		return "Nobody lives here."
	if names.size() == 1:
		return "%s lives here." % names[0]
	if names.size() == 2:
		return "%s and %s live here." % [names[0], names[1]]
	var head := ", ".join(names.slice(0, names.size() - 1))
	return "%s, and %s live here." % [head, names[names.size() - 1]]


func _spawn_signpost(tile: Vector2i, plot_id: String) -> Node2D:
	var root := Node2D.new()
	root.name = "Sign_%s" % plot_id
	root.position = _tile_center(tile)
	root.z_index = 5
	root.y_sort_enabled = false
	var tex := WoodlandUi.signpost_texture()
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = tex
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(SIGNPOST_SCALE, SIGNPOST_SCALE)
	var tw := float(tex.get_width()) * SIGNPOST_SCALE if tex != null else 22.0
	var th := float(tex.get_height()) * SIGNPOST_SCALE if tex != null else 18.0
	sprite.position = Vector2(-tw * 0.5, -th)
	root.add_child(sprite)
	_forest.add_child(root)
	return root


func _spawn_locals_for_plot(plot: Dictionary, locals: Array, out_nodes: Array[Node2D]) -> void:
	var center: Vector2 = plot["stand_world"]
	var radius: float = float(plot["yard_radius_px"])
	var n := locals.size()
	for i in n:
		var info: Dictionary = locals[i]
		var ang := TAU * (float(i) + 0.25) / float(maxi(n, 1))
		var offset := Vector2(cos(ang), sin(ang)) * minf(radius * 0.35, 48.0)
		var npc: ForestNpc
		if bool(info.get("pet_seller", false)):
			npc = PET_SELLER_SCRIPT.new() as ForestNpc
			npc.name = "PetSeller"
			_pet_seller = npc
		else:
			npc = FOREST_NPC_SCRIPT.new() as ForestNpc
			npc.name = "NPC_%s" % str(info.get("name", "Local"))
			npc.speaker_name = str(info.get("name", "Local"))
			npc.talk_line = str(info.get("line", "Hi!"))
			npc.appearance_seed = int(hash(str(info.get("name", "Local"))))
			if info.has("hair_style"):
				npc.forced_hair_style = int(info["hair_style"])
		npc.position = center + offset
		if bool(info.get("decor_seller", false)):
			npc.set_meta("decor_seller", true)
		_forest.add_child(npc)
		npc.call("configure_local_home", center, radius)
		var schedule: Variant = info.get("schedule", [])
		if schedule is Array and not (schedule as Array).is_empty() and npc.has_method("set_daily_schedule"):
			npc.call("set_daily_schedule", schedule)
		_local_npcs.append(npc)
		out_nodes.append(npc)


func _spawn_house(tex: Texture2D, house_tile: Vector2i, plot_id: String) -> Node2D:
	## Feet-anchored sprite + wide base stump (same y-sort band as trees/player).
	return ForestHouseProp.spawn(
		_forest,
		tex,
		_tile_center(house_tile),
		"House_%s" % plot_id,
	)


func _spawn_door_guide_world(door_zone_world: Rect2, label: String) -> Node2D:
	var guide := Node2D.new()
	guide.name = "DoorZone_%s" % label.replace(" ", "")
	guide.set_script(ZONE_GUIDE_SCRIPT)
	guide.z_index = 100
	guide.z_as_relative = false
	_forest.add_child(guide)
	if guide.has_method("set_zone_world_rect"):
		guide.call("set_zone_world_rect", door_zone_world)
	if "outline_color" in guide:
		guide.set("outline_color", Color(0.85, 0.55, 0.2, 1.0))
	if "fill_color" in guide:
		guide.set("fill_color", Color(0.85, 0.55, 0.2, 0.4))
	if "show_guide" in guide:
		guide.set("show_guide", true)
	return guide


func _sync_east_entry_guide() -> void:
	var guide := _forest.get_node_or_null("EastEntryZoneGuide") as Node2D
	if guide == null:
		guide = Node2D.new()
		guide.name = "EastEntryZoneGuide"
		guide.set_script(ZONE_GUIDE_SCRIPT)
		guide.z_index = 100
		guide.z_as_relative = false
		_forest.add_child(guide)
	if guide.has_method("set_zone_rect"):
		guide.call("set_zone_rect", EAST_ENTRY_ZONE)
	if "outline_color" in guide:
		guide.set("outline_color", Color(0.55, 0.4, 0.75, 1.0))
	if "fill_color" in guide:
		guide.set("fill_color", Color(0.55, 0.4, 0.75, 0.4))
	if "show_guide" in guide:
		guide.set("show_guide", true)
	if "tile_size" in guide:
		guide.set("tile_size", int(TILE_PX))


func _check_door_zones() -> void:
	var player := _forest.get_node_or_null("Player") as Node2D
	if player == null:
		return
	for plot in _plots:
		if not bool(plot.get("loaded", false)):
			continue
		var id: StringName = plot["id"]
		var zone_world: Rect2 = plot.get("door_zone_world", Rect2()) as Rect2
		var inside := false
		if zone_world.size.x > 0.0 and zone_world.size.y > 0.0:
			inside = zone_world.has_point(player.position)
		else:
			var tile := Vector2i(
				int(floor(player.position.x / TILE_PX)),
				int(floor(player.position.y / TILE_PX)),
			)
			inside = (plot["door_zone"] as Rect2i).has_point(tile)
		var was: bool = bool(_door_was_inside.get(id, false))
		_door_was_inside[id] = inside
		if inside and not was:
			_enter_shop(plot)
			return


func _enter_shop(plot: Dictionary) -> void:
	if _forest.has_method("begin_scene_transition"):
		_forest.call("begin_scene_transition")
	GameState.set_pending_return(FOREST_TWO_HUB, plot["return_tile"] as Vector2i)
	GameState.set_pending_shop_name(str(plot.get("display_name", "Shop")))
	var spawn := Vector2i(8, 8)
	if plot.has("interior_spawn"):
		spawn = plot["interior_spawn"] as Vector2i
	GameState.set_pending_spawn(spawn)
	GameState.set_pending_facing(CottagePlayer.Facing.BACKWARD)
	var hub := str(plot.get("interior_hub", SHOP_INTERIOR_HUB)).strip_edges()
	if hub.is_empty():
		hub = SHOP_INTERIOR_HUB
	SceneManager.go_to(hub)


func _tick_visitors(delta: float) -> void:
	var alive: Array[Node2D] = []
	for v in _visitors:
		if v != null and is_instance_valid(v):
			alive.append(v)
	_visitors = alive
	if not _is_tile_chunk_loaded(EAST_SPAWN_TILE):
		return
	if not ForestPlotCatalog.visitors_allowed_now():
		return
	_visitor_spawn_timer -= delta
	if _visitor_spawn_timer <= 0.0:
		_visitor_spawn_timer = randf_range(VISITOR_SPAWN_MIN, VISITOR_SPAWN_MAX)
		if _visitors.size() < MAX_VISITORS:
			_spawn_visitor()


func _spawn_visitor() -> void:
	if not _is_tile_chunk_loaded(EAST_SPAWN_TILE):
		return
	var roster := ForestPlotCatalog.out_of_town_roster()
	if roster.is_empty():
		return
	var info: Dictionary = roster[_visitor_name_i % roster.size()]
	_visitor_name_i += 1
	var npc: ForestNpc = FOREST_NPC_SCRIPT.new() as ForestNpc
	npc.name = "Visitor_%s" % str(info.get("name", "Guest"))
	npc.speaker_name = str(info.get("name", "Guest"))
	npc.talk_line = str(info.get("line", "Just visiting!"))
	npc.appearance_seed = int(hash(str(info.get("name", "Guest")) + str(Time.get_ticks_msec())))
	npc.position = _tile_center(EAST_SPAWN_TILE)
	_forest.add_child(npc)
	var browse := randf_range(VISITOR_BROWSE_MIN, VISITOR_BROWSE_MAX)
	npc.call(
		"begin_out_of_town_visit",
		get_witch_stand_world(),
		_tile_center(EAST_SPAWN_TILE),
		browse,
	)
	_visitors.append(npc)
	if _forest != null and _forest.has_method("_refresh_talkable_npcs"):
		_forest.call("_refresh_talkable_npcs")


func _is_tile_chunk_loaded(tile: Vector2i) -> bool:
	if _chunk_loaded.is_valid():
		return bool(_chunk_loaded.call(_tile_to_chunk(tile)))
	return true


func _tile_to_chunk(tile: Vector2i) -> Vector2i:
	var size := float(_chunk_size_tiles)
	return Vector2i(int(floor(float(tile.x) / size)), int(floor(float(tile.y) / size)))


func _tile_center(tile: Vector2i) -> Vector2:
	return Vector2(float(tile.x) + 0.5, float(tile.y) + 0.5) * TILE_PX
