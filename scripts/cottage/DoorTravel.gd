class_name DoorTravel
extends RefCounted
## Resolves DoorLinkCatalog ends and performs the scene handoff.

## Runtime overlays. Key: "link_id|a"
static var _world_triggers: Dictionary = {}
static var _world_anchors: Dictionary = {} ## { "pos": Vector2, "radius": float }
static var _spawn_overrides: Dictionary = {}


static func set_world_trigger(link_id: StringName, end_key: String, rect: Rect2) -> void:
	_world_triggers[_end_key(link_id, end_key)] = rect


static func set_world_anchor(link_id: StringName, end_key: String, pos: Vector2, radius: float) -> void:
	_world_anchors[_end_key(link_id, end_key)] = {"pos": pos, "radius": radius}


static func set_spawn_override(link_id: StringName, end_key: String, tile: Vector2i) -> void:
	_spawn_overrides[_end_key(link_id, end_key)] = tile


static func scene_id_of(map: Node) -> StringName:
	if map != null and map.has_method("door_scene_id"):
		return map.call("door_scene_id") as StringName
	return &""


static func probe(scene_id: StringName, world_pos: Vector2, tile_px: int = TileMath.TILE_PX) -> Dictionary:
	if scene_id == &"":
		return {}
	var restrict := scene_id == &"shop_interior"
	var active := StringName(GameState.active_door_link_id)
	for rec in DoorLinkCatalog.all_links():
		var link_id: StringName = rec.get("id") as StringName
		if restrict and active != &"" and link_id != active:
			continue
		for end_key in ["a", "b"]:
			var end: Dictionary = rec.get(end_key, {}) as Dictionary
			if end.get("scene") != scene_id:
				continue
			if _player_in_end(link_id, end_key, end, world_pos, tile_px):
				return {"link_id": link_id, "from_end": end_key}
	return {}


static func go(link_id: StringName, from_end: String) -> void:
	var dest_key := DoorLinkCatalog.other_end_key(from_end)
	var dest := DoorLinkCatalog.end_data(link_id, dest_key)
	if dest.is_empty():
		return
	var rec := DoorLinkCatalog.link(link_id)
	var hub := str(dest.get("hub", "")).strip_edges()
	if hub.is_empty():
		return
	var spawn: Vector2i = dest.get("spawn_tile", Vector2i.ZERO) as Vector2i
	var override_v: Variant = _spawn_overrides.get(_end_key(link_id, dest_key), null)
	if override_v is Vector2i:
		spawn = override_v as Vector2i
	GameState.active_door_link_id = String(link_id)
	GameState.door_ignore_until_exit = true
	GameState.set_pending_spawn(spawn)
	GameState.set_pending_facing(int(dest.get("facing", CottagePlayer.Facing.FORWARD)))
	var shop_name := str(rec.get("shop_name", ""))
	if not shop_name.is_empty() and dest_key == "b":
		GameState.set_pending_shop_name(shop_name)
	if str(rec.get("title", "")) == "Door":
		SceneManager.play_door()
	SceneManager.go_to(hub)


static func _player_in_end(
	link_id: StringName,
	end_key: String,
	end: Dictionary,
	world_pos: Vector2,
	tile_px: int,
) -> bool:
	var key := _end_key(link_id, end_key)
	var anchor_v: Variant = _world_anchors.get(key, null)
	if anchor_v is Dictionary:
		var anchor: Dictionary = anchor_v
		var pos: Vector2 = anchor.get("pos", Vector2.ZERO) as Vector2
		var radius := float(anchor.get("radius", 0.0))
		if radius > 0.0 and world_pos.distance_to(pos) <= radius:
			return true
		if radius > 0.0:
			return false
	var world_v: Variant = _world_triggers.get(key, null)
	if world_v is Rect2:
		var world := world_v as Rect2
		if world.size.x > 0.0 and world.size.y > 0.0:
			return world.has_point(world_pos)
	var tiles: Rect2i = end.get("trigger_tiles", Rect2i()) as Rect2i
	if tiles.size.x <= 0 or tiles.size.y <= 0:
		return false
	return tiles.has_point(TileMath.world_to_tile(world_pos, tile_px))


static func _end_key(link_id: StringName, end_key: String) -> String:
	return "%s|%s" % [String(link_id), end_key]
