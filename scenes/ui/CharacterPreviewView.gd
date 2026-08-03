class_name CharacterPreviewView
extends Control

const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")

var _layers: Dictionary = {}
var _tint_layers: Dictionary = {}
var _use_shader_tint := true


func _ready() -> void:
	_use_shader_tint = _shader_tint_available()
	_build_layers()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func apply_appearance(appearance: CharacterAppearance) -> void:
	if _layers.is_empty():
		_build_layers()
	var layer_data_list := CharacterPartCatalog.resolve_preview_layers(appearance)
	var crop := Rect2i()
	if appearance != null and appearance.is_human():
		crop = _union_content_crop(layer_data_list)
	var active_ids: Dictionary = {}
	for layer_index in layer_data_list.size():
		var layer_data = layer_data_list[layer_index]
		var layer_id: String = layer_data.id
		active_ids[layer_id] = true
		var layer: TextureRect = _layers.get(layer_id)
		if layer == null:
			continue
		layer.z_index = layer_index
		var texture: Texture2D = layer_data.texture
		if texture != null and crop.size.x > 0 and crop.size.y > 0:
			texture = _atlas_region(texture, crop)
		layer.texture = texture
		layer.visible = texture != null
		var tint: Color = layer_data.tint
		if not _tint_layers.has(layer_id):
			continue
		if _use_shader_tint:
			var tint_material: ShaderMaterial = layer.material as ShaderMaterial
			if tint_material != null and tint_material.shader != null:
				tint_material.set_shader_parameter("tint_color", tint)
			else:
				layer.self_modulate = tint
		else:
			layer.self_modulate = tint
	for layer_id: String in _layers:
		if not active_ids.has(layer_id):
			(_layers[layer_id] as TextureRect).visible = false


func _union_content_crop(layer_data_list: Array) -> Rect2i:
	var min_x := 9999
	var min_y := 9999
	var max_x := -1
	var max_y := -1
	for layer_data in layer_data_list:
		var texture: Texture2D = layer_data.texture
		if texture == null:
			continue
		var bounds := CharacterPartCatalog.texture_content_bounds(texture)
		if bounds.z < bounds.x:
			continue
		min_x = mini(min_x, bounds.x)
		min_y = mini(min_y, bounds.y)
		max_x = maxi(max_x, bounds.z)
		max_y = maxi(max_y, bounds.w)
	if max_x < min_x:
		return Rect2i()
	# Keep a little margin so crops don't feel clipped.
	min_x = maxi(min_x - 1, 0)
	min_y = maxi(min_y - 1, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _atlas_region(texture: Texture2D, region: Rect2i) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(region)
	atlas.filter_clip = true
	return atlas


func _shader_tint_available() -> bool:
	if FILL_TINT_MATERIAL == null:
		return false
	var shader: Shader = FILL_TINT_MATERIAL.shader
	return shader != null


func _build_layers() -> void:
	var valid_ids: Dictionary = {}
	for spec in CharacterPartCatalog.ALL_LAYER_SPECS:
		valid_ids[spec.id] = true
	for child in get_children():
		if child is TextureRect and not valid_ids.has(child.name):
			child.queue_free()
			_layers.erase(child.name)
			_tint_layers.erase(child.name)

	for layer_index in CharacterPartCatalog.ALL_LAYER_SPECS.size():
		var spec = CharacterPartCatalog.ALL_LAYER_SPECS[layer_index]
		var layer_id: String = spec.id
		if _layers.has(layer_id):
			_layers[layer_id].z_index = layer_index
			continue
		var layer := TextureRect.new()
		layer.name = layer_id
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.offset_left = 0.0
		layer.offset_top = 0.0
		layer.offset_right = 0.0
		layer.offset_bottom = 0.0
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tint_key: String = spec.get("tint", "")
		if not tint_key.is_empty():
			_tint_layers[layer_id] = true
			if _use_shader_tint:
				var tint_material: ShaderMaterial = FILL_TINT_MATERIAL.duplicate()
				if tint_material.shader != null:
					tint_material.set_shader_parameter("tint_color", Color.WHITE)
					layer.material = tint_material
				else:
					_use_shader_tint = false
					layer.self_modulate = Color.WHITE
			else:
				layer.self_modulate = Color.WHITE
		add_child(layer)
		layer.z_index = layer_index
		_layers[layer_id] = layer
