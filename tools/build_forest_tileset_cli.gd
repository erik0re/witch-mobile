extends SceneTree

## Run from terminal:
## Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/build_forest_tileset_cli.gd

func _init() -> void:
	ForestTileSetBuilder.build_and_save()
	print("Saved forest tileset to ", ForestTileSetBuilder.TILESET_PATH)
	quit()
