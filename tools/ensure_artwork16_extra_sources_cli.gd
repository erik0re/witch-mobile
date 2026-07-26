extends SceneTree

## Adds interior / house prop atlas sources to the existing tileset.
## Does NOT rebuild sheets 0–8 (preserves hand-tuned y-sort data).
##
## Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/ensure_artwork16_extra_sources_cli.gd


func _init() -> void:
	var tileset := Artwork16TileSetBuilder.ensure_additional_sources()
	var count := 0 if tileset == null else tileset.get_source_count()
	print("Tileset sources: ", count, " @ ", Artwork16TileSetBuilder.TILESET_PATH)
	quit()
