extends SceneTree
## Bake Forest Two TileMapLayers into a packed authored store, then strip tile
## data from the play scene so transitions stay fast.
##
## Godot_v4.x.exe --headless --path . -s res://tools/bake_forest_two_authored_cli.gd
##
## Edit workflow:
## 1) tools/load_forest_two_authored_cli.gd  (paint in editor)
## 2) tools/bake_forest_two_authored_cli.gd  (pack + clear scene)

const SCENE_PATH := "res://scenes/cottage/ForestTwo.tscn"
const SCENE_BAKE_SRC := "res://scenes/cottage/_ForestTwoBakeSrc.tscn"
const STORE_SCRIPT := preload("res://scripts/cottage/ForestAuthoredStore.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var load_path := SCENE_PATH
	if ResourceLoader.exists(SCENE_BAKE_SRC):
		load_path = SCENE_BAKE_SRC
	var packed := ResourceLoader.load(load_path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		push_error("bake_forest_two_authored: failed to load %s" % load_path)
		quit()
		return
	print("bake_forest_two_authored: loading tiles from %s" % load_path)
	var forest := packed.instantiate() as Node2D
	if forest == null:
		push_error("bake_forest_two_authored: root is not Node2D")
		quit()
		return
	## Lets ForestTwo._ensure_tileset run (needed to decode tile_map_data) without streaming.
	forest.set_meta("forest_bake_mode", true)
	root.add_child(forest)
	var probe := 0
	for child in forest.get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			var used := layer.get_used_cells().size()
			probe += used
			print(
				"  layer %s: used=%d tile_map_data_bytes=%d"
				% [layer.name, used, layer.tile_map_data.size()]
			)
	print("bake_forest_two_authored: probed %d used cells before bake" % probe)
	var store = STORE_SCRIPT.bake_from_forest(forest)
	if int(store.cell_count) <= 0:
		push_error(
			"bake_forest_two_authored: 0 cells found — refusing to overwrite pack/scene. "
			+ "Restore ForestTwo.tscn (or _ForestTwoBakeSrc.tscn) that still has painted tiles."
		)
		quit()
		return
	## Keep a full painted copy before strip so a bad bake can never erase the only source.
	if not _backup_painted_source(load_path):
		push_error("bake_forest_two_authored: failed to backup painted source to %s" % SCENE_BAKE_SRC)
		quit()
		return
	_backup_existing_pack()
	var err: Error = store.save()
	if err != OK:
		push_error("bake_forest_two_authored: save failed (%s)" % err)
		quit()
		return
	print(
		"Baked %s (%d cells, %d chunks, chunk_size=%d, world_chunks=%d)"
		% [
			STORE_SCRIPT.STORE_PATH,
			store.cell_count,
			store.chunks.size(),
			store.chunk_size_tiles,
			store.world_chunk_count,
		]
	)
	if not _strip_tile_map_data_in_scene_file(SCENE_PATH):
		push_error("bake_forest_two_authored: failed to strip tile_map_data in %s" % SCENE_PATH)
		quit()
		return
	print("Stripped tile_map_data from %s" % SCENE_PATH)
	print("Painted backup kept at %s (safe to delete after verifying play)" % SCENE_BAKE_SRC)
	quit()


func _backup_painted_source(load_path: String) -> bool:
	var src_abs := ProjectSettings.globalize_path(load_path)
	var dst_abs := ProjectSettings.globalize_path(SCENE_BAKE_SRC)
	if src_abs == dst_abs:
		return FileAccess.file_exists(dst_abs)
	var raw := FileAccess.get_file_as_string(src_abs)
	if raw.is_empty():
		return false
	var f := FileAccess.open(dst_abs, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.close()
	print("bake_forest_two_authored: wrote painted backup %s (%d bytes)" % [SCENE_BAKE_SRC, raw.length()])
	return true


func _backup_existing_pack() -> void:
	var pack_abs := ProjectSettings.globalize_path(STORE_SCRIPT.STORE_PATH)
	if not FileAccess.file_exists(pack_abs):
		return
	var bak_path := STORE_SCRIPT.STORE_PATH + ".bak"
	var bak_abs := ProjectSettings.globalize_path(bak_path)
	var bytes := FileAccess.get_file_as_bytes(pack_abs)
	if bytes.is_empty():
		return
	var f := FileAccess.open(bak_abs, FileAccess.WRITE)
	if f == null:
		push_warning("bake_forest_two_authored: could not write %s" % bak_path)
		return
	f.store_buffer(bytes)
	f.close()
	print("bake_forest_two_authored: previous pack backed up to %s" % bak_path)


func _strip_tile_map_data_in_scene_file(path: String) -> bool:
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return false
	var raw := FileAccess.get_file_as_string(abs_path)
	if raw.is_empty():
		return false
	var replaced := _replace_packed_byte_arrays(raw)
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(replaced)
	f.close()
	return true


func _replace_packed_byte_arrays(raw: String) -> String:
	var out := ""
	var search_from := 0
	var marker := "tile_map_data = PackedByteArray(\""
	while true:
		var start := raw.find(marker, search_from)
		if start < 0:
			out += raw.substr(search_from)
			break
		out += raw.substr(search_from, start - search_from)
		out += "tile_map_data = PackedByteArray()"
		var data_start := start + marker.length()
		var end_quote := raw.find("\")", data_start)
		if end_quote < 0:
			out += raw.substr(start)
			break
		search_from = end_quote + 2
	return out
