extends SceneTree

## Run from terminal:
## Godot_v4.x.exe --headless --path . -s res://tools/ensure_artwork16_extra_sources_cli.gd


func _init() -> void:
	var tileset := Artwork16TileSetBuilder.ensure_additional_sources(null, true)
	print(
		"Ensured extra atlas sources on %s (source count=%d)"
		% [Artwork16TileSetBuilder.TILESET_PATH, tileset.get_source_count() if tileset else 0]
	)
	quit()
