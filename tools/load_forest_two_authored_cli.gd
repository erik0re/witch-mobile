extends SceneTree
## Load the packed Forest Two authored store back into ForestTwo.tscn for editing.
## After painting, run bake_forest_two_authored_cli.gd again.
##
## Godot_v4.x.exe --headless --path . -s res://tools/load_forest_two_authored_cli.gd

const SCENE_PATH := "res://scenes/cottage/ForestTwo.tscn"
const STORE_SCRIPT := preload("res://scripts/cottage/ForestAuthoredStore.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var store = STORE_SCRIPT.load_store()
	if store == null:
		push_error("load_forest_two_authored: missing %s — bake first" % STORE_SCRIPT.STORE_PATH)
		quit()
		return
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("load_forest_two_authored: failed to load %s" % SCENE_PATH)
		quit()
		return
	## Avoid ForestTwo._ready while editing the packed tile data.
	var forest := packed.instantiate() as Node2D
	if forest == null:
		push_error("load_forest_two_authored: root is not Node2D")
		quit()
		return
	var layers: Dictionary = {}
	for child in forest.get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			layer.clear()
			layer.tile_map_data = PackedByteArray()
			layers[layer.name] = layer
	var placed := 0
	for chunk_key in store.chunks.keys():
		var parts := String(chunk_key).split(",")
		if parts.size() < 2:
			continue
		var chunk := Vector2i(int(parts[0]), int(parts[1]))
		for entry in store.iter_chunk_cells(chunk):
			var layer: TileMapLayer = layers.get(str(entry.layer))
			if layer == null:
				continue
			layer.set_cell(
				entry.cell as Vector2i,
				int(entry.source),
				entry.atlas as Vector2i,
				int(entry.alt)
			)
			placed += 1
	for entry in store.iter_out_of_world_cells():
		var layer: TileMapLayer = layers.get(str(entry.layer))
		if layer == null:
			continue
		layer.set_cell(
			entry.cell as Vector2i,
			int(entry.source),
			entry.atlas as Vector2i,
			int(entry.alt)
		)
		placed += 1
	var out := PackedScene.new()
	var err := out.pack(forest)
	if err != OK:
		push_error("load_forest_two_authored: pack scene failed (%s)" % err)
		forest.free()
		quit()
		return
	err = ResourceSaver.save(out, SCENE_PATH)
	if err != OK:
		push_error("load_forest_two_authored: save scene failed (%s)" % err)
		forest.free()
		quit()
		return
	print(
		"Loaded %d authored cells into %s from %s"
		% [placed, SCENE_PATH, STORE_SCRIPT.STORE_PATH]
	)
	forest.free()
	quit()
