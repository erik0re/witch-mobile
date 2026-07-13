extends SceneTree

## Run from terminal:
## Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/build_artwork16_tileset_cli.gd

const BUILDER := preload("res://scripts/cottage/Artwork16TileSetBuilder.gd")

func _init() -> void:
	BUILDER.build_and_save()
	print("Saved artwork16 tileset to ", BUILDER.TILESET_PATH)
	quit()
