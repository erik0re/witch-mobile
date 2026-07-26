extends SceneTree

## Run from terminal:
## Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/build_artwork16_tileset_cli.gd


func _init() -> void:
	Artwork16TileSetBuilder.build_and_save()
	print("Saved artwork16 tileset to ", Artwork16TileSetBuilder.TILESET_PATH)
	quit()
