extends SceneTree
## Quick smoke test: empty ForestTwo scene + authored pack load path.
## Godot_v4.x.exe --headless --path . -s res://tools/verify_forest_two_authored_cli.gd

const SCENE_PATH := "res://scenes/cottage/ForestTwo.tscn"
const STORE_SCRIPT := preload("res://scripts/cottage/ForestAuthoredStore.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var store = STORE_SCRIPT.load_store()
	var t_store := Time.get_ticks_msec()
	if store == null:
		push_error("verify: missing authored pack")
		quit()
		return
	print(
		"verify: pack ok cells=%d chunks=%d load_ms=%d"
		% [int(store.cell_count), (store.chunks as Dictionary).size(), t_store - t0]
	)
	var packed := ResourceLoader.load(SCENE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var t_scene := Time.get_ticks_msec()
	if packed == null:
		push_error("verify: failed to load scene")
		quit()
		return
	print("verify: scene load_ms=%d" % [t_scene - t_store])
	var forest := packed.instantiate() as Node2D
	if forest == null:
		push_error("verify: bad root")
		quit()
		return
	## Instantiating without adding to tree skips streamer; still confirms scene is tile-empty.
	var used := 0
	for child in forest.get_children():
		if child is TileMapLayer:
			used += (child as TileMapLayer).get_used_cells().size()
	print("verify: scene tile cells before streamer=%d (want 0)" % used)
	forest.free()
	print("verify: ok total_ms=%d" % [Time.get_ticks_msec() - t0])
	quit()
