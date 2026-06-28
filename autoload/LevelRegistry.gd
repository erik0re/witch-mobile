extends Node

var locations: Array[LocationDefinition] = []
var levels_by_id: Dictionary = {}


func _ready() -> void:
	_load_resources("res://data/levels/", _register_level)
	_load_resources("res://data/locations/", _register_location)


func _load_resources(dir_path: String, callback: Callable) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource := load(dir_path.path_join(file_name))
			if resource != null:
				callback.call(resource)
		file_name = dir.get_next()
	dir.list_dir_end()


func _register_level(level: LevelDefinition) -> void:
	if level.id.is_empty():
		return
	levels_by_id[level.id] = level


func _register_location(location: LocationDefinition) -> void:
	if location.id.is_empty():
		return
	locations.append(location)


func get_location(location_id: String) -> LocationDefinition:
	for location in locations:
		if location.id == location_id:
			return location
	return null


func get_level(level_id: String) -> LevelDefinition:
	return levels_by_id.get(level_id, null)
