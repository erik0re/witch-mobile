class_name ForestNpc
extends Node2D

## Simple animated idle NPC with a short talk line.

const SHADOW_SEGMENTS := 20
const SPRITE_HEIGHT_PX := 28.0
const IDLE_FPS := 5.0
const IDLE_CYCLE: Array[int] = [0, 1, 2, 3, 2, 1]

@export var speaker_name := "NPC"
@export var talk_line := "Hi!"
@export var idle_textures: Array[Texture2D] = []

var _feet_shadow: Polygon2D
var _sprite: Sprite2D
var _portrait: ImageTexture
var _frame_index := 0
var _frame_timer := 0.0
var _atlases: Array[AtlasTexture] = []
var _region := Rect2i()


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_visual()
	_portrait = _make_portrait_texture()
	set_process(true)


func get_speaker_name() -> String:
	return speaker_name


func get_talk_line() -> String:
	return talk_line


func get_portrait_texture() -> Texture2D:
	return _portrait


func _build_visual() -> void:
	_feet_shadow = Polygon2D.new()
	_feet_shadow.name = "FeetShadow"
	_feet_shadow.z_index = -1
	_feet_shadow.antialiased = true
	add_child(_feet_shadow)
	_update_feet_shadow()

	_sprite = Sprite2D.new()
	_sprite.name = "IdleSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	if idle_textures.is_empty():
		return
	_region = SpriteRegionUtil.opaque_region(idle_textures[0])
	_atlases.clear()
	for tex in idle_textures:
		if tex == null:
			continue
		_atlases.append(SpriteRegionUtil.make_atlas(tex, _region))
	if _atlases.is_empty():
		return
	SpriteRegionUtil.setup_feet_anchored_sprite(_sprite, idle_textures[0], SPRITE_HEIGHT_PX, _region)
	_sprite.texture = _atlases[0]


func _process(delta: float) -> void:
	if _atlases.is_empty():
		return
	if _atlases.size() == 1:
		if _sprite.texture != _atlases[0]:
			_sprite.texture = _atlases[0]
		return
	var frame_duration := 1.0 / IDLE_FPS
	_frame_timer += delta
	if _frame_timer < frame_duration:
		return
	_frame_timer = fmod(_frame_timer, frame_duration)
	_frame_index = (_frame_index + 1) % IDLE_CYCLE.size()
	var tex_i: int = IDLE_CYCLE[_frame_index]
	if tex_i >= 0 and tex_i < _atlases.size():
		_sprite.texture = _atlases[tex_i]


func _update_feet_shadow() -> void:
	if _feet_shadow == null:
		return
	var radius_x := SPRITE_HEIGHT_PX * 0.157
	var radius_y := SPRITE_HEIGHT_PX * 0.04
	_feet_shadow.position = Vector2.ZERO
	_feet_shadow.polygon = _ellipse(radius_x, radius_y)
	_feet_shadow.color = Color(0.0, 0.0, 0.0, 0.42)


func _ellipse(radius_x: float, radius_y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(SHADOW_SEGMENTS)
	for i in SHADOW_SEGMENTS:
		var angle := TAU * float(i) / float(SHADOW_SEGMENTS)
		points[i] = Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return points


func _make_portrait_texture() -> ImageTexture:
	if idle_textures.is_empty() or idle_textures[0] == null:
		return ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))
	var src := idle_textures[0].get_image()
	if src == null or src.is_empty():
		return ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))
	src = src.duplicate()
	src.convert(Image.FORMAT_RGBA8)
	var region := SpriteRegionUtil.opaque_region(idle_textures[0])
	var head_h := maxi(int(float(region.size.y) * 0.55), 12)
	var head := Rect2i(region.position.x, region.position.y, region.size.x, mini(head_h, region.size.y))
	var cropped := src.get_region(head)
	var size := 64
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.45, 0.55, 0.42, 1.0))
	var scale := minf(float(size) / float(cropped.get_width()), float(size) / float(cropped.get_height()))
	var dw := maxi(int(round(float(cropped.get_width()) * scale)), 1)
	var dh := maxi(int(round(float(cropped.get_height()) * scale)), 1)
	var ox := (size - dw) / 2
	var oy := (size - dh) / 2
	for y in dh:
		for x in dw:
			var sx := clampi(int(float(x) / scale), 0, cropped.get_width() - 1)
			var sy := clampi(int(float(y) / scale), 0, cropped.get_height() - 1)
			var c := cropped.get_pixel(sx, sy)
			if c.a < 0.05:
				continue
			out.set_pixel(ox + x, oy + y, c)
	return ImageTexture.create_from_image(out)
