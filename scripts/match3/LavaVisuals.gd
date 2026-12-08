class_name LavaVisuals
extends RefCounted

## Grow each micro past its grid slot so soft blob edges can overlap neighbors.
const BLOB_SCALE := 1.55
const OVERLAY_SCALE := 1.08
const OVERLAY_ATLAS_RECT := Rect2(0, 116, 91, 76)
const SCREEN_BORDER_PATH := "res://assets/adventure/lava/screen_border_wood.png"
const LAVA_TEXTURE_PATH := "res://assets/adventure/lava/lava_texture.png"
const LAVA_OVERLAY_PATH := "res://assets/adventure/lava/lava_overlay.png"
const WATER_SHADER_PATH := "res://shaders/lava_water_overlay.gdshader"
const BLOB_SHADER_PATH := "res://shaders/lava_blob.gdshader"
const SHEET_SHADER_PATH := "res://shaders/lava_sheet.gdshader"
const LADDER_FRAME_COUNT := 10
const ROCK_BG_COLOR := Color(29.0 / 255.0, 38.0 / 255.0, 43.0 / 255.0)

static var _overlay_texture: Texture2D
static var _fill_texture: Texture2D
static var _water_shader: Shader
static var _blob_shader: Shader
static var _sheet_shader: Shader
static var _shared_water_material: ShaderMaterial
static var _shared_blob_material: ShaderMaterial
static var _shared_sheet_material: ShaderMaterial
static var _ladder_frames: Array[Texture2D] = []


static func screen_border_texture() -> Texture2D:
	return load(SCREEN_BORDER_PATH) as Texture2D


static func lava_fill_texture() -> Texture2D:
	if _fill_texture != null:
		return _fill_texture
	_fill_texture = load(LAVA_TEXTURE_PATH) as Texture2D
	return _fill_texture


static func overlay_texture() -> Texture2D:
	if _overlay_texture != null:
		return _overlay_texture
	var full := load(LAVA_OVERLAY_PATH) as Texture2D
	if full == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = full
	atlas.region = OVERLAY_ATLAS_RECT
	atlas.filter_clip = false
	_overlay_texture = atlas
	return _overlay_texture


static func water_shader() -> Shader:
	if _water_shader != null:
		return _water_shader
	_water_shader = load(WATER_SHADER_PATH) as Shader
	return _water_shader


static func blob_shader() -> Shader:
	if _blob_shader != null:
		return _blob_shader
	_blob_shader = load(BLOB_SHADER_PATH) as Shader
	return _blob_shader


static func sheet_shader() -> Shader:
	if _sheet_shader != null:
		return _sheet_shader
	_sheet_shader = load(SHEET_SHADER_PATH) as Shader
	return _sheet_shader


static func shared_water_material() -> ShaderMaterial:
	if _shared_water_material != null:
		return _shared_water_material
	var shader := water_shader()
	if shader == null:
		return null
	_shared_water_material = ShaderMaterial.new()
	_shared_water_material.shader = shader
	return _shared_water_material


static func shared_blob_material() -> ShaderMaterial:
	if _shared_blob_material != null:
		return _shared_blob_material
	var shader := blob_shader()
	if shader == null:
		return null
	_shared_blob_material = ShaderMaterial.new()
	_shared_blob_material.shader = shader
	return _shared_blob_material


static func shared_sheet_material() -> ShaderMaterial:
	if _shared_sheet_material != null:
		return _shared_sheet_material
	var shader := sheet_shader()
	if shader == null:
		return null
	_shared_sheet_material = ShaderMaterial.new()
	_shared_sheet_material.shader = shader
	return _shared_sheet_material


static func expanded_rect(home: Rect2, scale: float = BLOB_SCALE) -> Rect2:
	var size := home.size * scale
	if size.x < 1.0 or size.y < 1.0:
		size = Vector2.ONE
	var pos := home.position + (home.size - size) * 0.5
	return Rect2(pos, size)


static func style_lava_cell(micro: ColorRect) -> void:
	if micro == null:
		return
	var blob_mat := shared_blob_material()
	if blob_mat != null:
		micro.material = blob_mat
	attach_lava_overlay(micro)


static func layout_lava_cell(micro: ColorRect, home: Rect2) -> void:
	if micro == null:
		return
	var drawn := expanded_rect(home)
	micro.position = drawn.position
	micro.size = drawn.size
	if micro.material == null:
		style_lava_cell(micro)
	else:
		layout_lava_overlay(micro)


static func attach_lava_overlay(micro: ColorRect) -> TextureRect:
	if micro == null:
		return null
	var existing := micro.get_node_or_null("LavaOverlay") as TextureRect
	if existing != null:
		layout_lava_overlay(micro)
		return existing
	var tex := overlay_texture()
	if tex == null:
		return null
	var overlay := TextureRect.new()
	overlay.name = "LavaOverlay"
	overlay.texture = tex
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.stretch_mode = TextureRect.STRETCH_SCALE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := shared_water_material()
	if mat != null:
		overlay.material = mat
	micro.add_child(overlay)
	layout_lava_overlay(micro)
	return overlay


static func layout_lava_overlay(micro: ColorRect) -> void:
	if micro == null:
		return
	var overlay := micro.get_node_or_null("LavaOverlay") as TextureRect
	if overlay == null:
		return
	var size := micro.size * OVERLAY_SCALE
	if size.x < 1.0 or size.y < 1.0:
		size = Vector2.ONE
	overlay.size = size
	overlay.position = (micro.size - size) * 0.5
	overlay.visible = true


static func ensure_screen_border(root: Control) -> void:
	if root == null:
		return
	var background := root.get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = ROCK_BG_COLOR
	var play_frame := root.find_child("PlayFrame", true, false) as PanelContainer
	if play_frame != null:
		var misplaced := play_frame.get_node_or_null("LavaScreenBorder")
		if misplaced != null:
			misplaced.queue_free()
		play_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var play_margin := root.find_child("PlayMargin", true, false) as MarginContainer
	if play_margin != null:
		play_margin.add_theme_constant_override("margin_left", 0)
		play_margin.add_theme_constant_override("margin_top", 0)
		play_margin.add_theme_constant_override("margin_right", 0)
		play_margin.add_theme_constant_override("margin_bottom", 0)
	var layer := root.get_node_or_null("LavaScreenBorderLayer") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "LavaScreenBorderLayer"
		root.add_child(layer)
	## Below HUD (94), header (95), encyclopedia (98), and pause (100).
	layer.layer = 90
	var border := layer.get_node_or_null("LavaScreenBorder") as TextureRect
	var tex := screen_border_texture()
	if tex == null:
		return
	if border == null:
		border = TextureRect.new()
		border.name = "LavaScreenBorder"
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		border.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		border.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		border.stretch_mode = TextureRect.STRETCH_SCALE
		border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(border)
	else:
		border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.texture = tex
	border.visible = true


static func ladder_frames() -> Array[Texture2D]:
	if not _ladder_frames.is_empty():
		return _ladder_frames
	var frames: Array[Texture2D] = []
	for i in range(1, LADDER_FRAME_COUNT + 1):
		var path := "res://assets/adventure/lava/ladder_%02d.png" % i
		var tex := load(path) as Texture2D
		if tex != null:
			frames.append(tex)
	_ladder_frames = frames
	return _ladder_frames
