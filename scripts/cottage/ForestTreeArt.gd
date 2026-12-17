class_name ForestTreeArt
extends RefCounted
## Layered forest tree art for décor trees: shared shadow + trunk, one of six
## canopy color tops.

const PIXEL_OUTLINE_FILL := preload("res://shaders/pixel_outline_fill_material.tres")

const SHADOW_TEX: Texture2D = preload("res://assets/home/craftpix/sprites/trees_v2/shadow.png")
const TRUNK_TEX: Texture2D = preload("res://assets/home/craftpix/sprites/trees_v2/trunk.png")
const TOP_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/trees_v2/top_1.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_2.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_3.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_4.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_5.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_6.png"),
]

## Trunk texture-pixel anchors (full 256 canvas). Measured from opaque art.
## Canopy sits on the upper branch cluster; shadow pins under the stump.
const TRUNK_CANOPY_ANCHOR_PX := Vector2(113.0, 110.0)
const TRUNK_SHADOW_ANCHOR_PX := Vector2(115.0, 197.0)
## Point on the canopy texture that rests on TRUNK_CANOPY_ANCHOR_PX (visual center).
const TOP_ATTACH_PX := Vector2(219.5, 202.0)
## Point on the shadow texture that sits on TRUNK_SHADOW_ANCHOR_PX (blob centroid).
const SHADOW_ATTACH_PX := Vector2(121.0, 184.0)

## Shared cropped atlases for shadow/trunk/tops (built once).
static var _part_cache: Dictionary = {}


static func _get_part(tex: Texture2D, rim_pad: int = 0) -> Dictionary:
	var key := "%s:%d" % [tex.resource_path if tex != null else "", rim_pad]
	if _part_cache.has(key):
		return _part_cache[key] as Dictionary
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size == Vector2i.ZERO and tex != null:
		region = Rect2i(0, 0, tex.get_width(), tex.get_height())
	region = SpriteRegionUtil.padded_region(tex, region, rim_pad)
	var atlas := SpriteRegionUtil.make_atlas(tex, region) if tex != null else null
	var bottom := SpriteRegionUtil.opaque_bottom_row(tex, region) if tex != null else 0
	var part := {
		"tex": tex,
		"region": region,
		"atlas": atlas,
		"bottom_row": bottom,
	}
	_part_cache[key] = part
	return part


## Shadow + trunk + canopy of color type_i, stump feet at the local origin.
## Null if type_i is out of range.
static func build_tree(type_i: int, scale_factor: float, flip: bool, shadow_alpha: float = 1.0) -> Node2D:
	if type_i < 0 or type_i >= TOP_TEXTURES.size():
		return null
	var trunk_part := _get_part(TRUNK_TEX)
	var top_part := _get_part(TOP_TEXTURES[type_i], 1)
	var shadow_part := _get_part(SHADOW_TEX)
	if trunk_part["atlas"] == null or top_part["atlas"] == null:
		return null
	var flip_sign := -1.0 if flip else 1.0

	var root := Node2D.new()
	root.y_sort_enabled = false

	## Local space: stump feet at (0,0). Anchors convert trunk tex → local px.
	var trunk_feet_tex := TRUNK_SHADOW_ANCHOR_PX
	var canopy_local := _tex_to_local(TRUNK_CANOPY_ANCHOR_PX, trunk_feet_tex, scale_factor, flip_sign)
	var shadow_local := _tex_to_local(TRUNK_SHADOW_ANCHOR_PX, trunk_feet_tex, scale_factor, flip_sign)

	if shadow_part["atlas"] != null:
		var shadow := _make_layer_sprite("Shadow", shadow_part, scale_factor, flip)
		shadow.z_index = -1
		shadow.modulate = Color(1.0, 1.0, 1.0, shadow_alpha)
		shadow.position = _sprite_pos_for_attach(
			shadow_part, SHADOW_ATTACH_PX, shadow_local, scale_factor, flip_sign
		)
		root.add_child(shadow)

	var trunk := _make_layer_sprite("Trunk", trunk_part, scale_factor, flip)
	trunk.z_index = 0
	trunk.position = _sprite_pos_for_attach(
		trunk_part, trunk_feet_tex, Vector2.ZERO, scale_factor, flip_sign
	)
	root.add_child(trunk)

	## Markers so canopy/shadow anchors are visible while debugging a tree instance.
	var canopy_marker := Marker2D.new()
	canopy_marker.name = "CanopyAnchor"
	canopy_marker.position = canopy_local
	root.add_child(canopy_marker)
	var shadow_marker := Marker2D.new()
	shadow_marker.name = "ShadowAnchor"
	shadow_marker.position = shadow_local
	root.add_child(shadow_marker)

	var top := _make_layer_sprite("Top", top_part, scale_factor, flip)
	top.z_index = 1
	top.material = PIXEL_OUTLINE_FILL
	top.position = _sprite_pos_for_attach(
		top_part, TOP_ATTACH_PX, canopy_local, scale_factor, flip_sign
	)
	root.add_child(top)
	return root


static func _make_layer_sprite(layer_name: String, part: Dictionary, scale_factor: float, flip: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.y_sort_enabled = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.texture = part["atlas"] as AtlasTexture
	sprite.scale = Vector2(scale_factor, scale_factor)
	sprite.flip_h = flip
	return sprite


static func _tex_to_local(tex_px: Vector2, feet_tex: Vector2, scale_factor: float, flip_sign: float) -> Vector2:
	## Convert a full-texture pixel to root-local pixels (feet at origin).
	return Vector2((tex_px.x - feet_tex.x) * scale_factor * flip_sign, (tex_px.y - feet_tex.y) * scale_factor)


static func _sprite_pos_for_attach(
	part: Dictionary,
	attach_tex_px: Vector2,
	anchor_local: Vector2,
	scale_factor: float,
	flip_sign: float,
) -> Vector2:
	## Place sprite so attach_tex_px lands on anchor_local in root space.
	var region: Rect2i = part["region"] as Rect2i
	var ax := attach_tex_px.x - float(region.position.x)
	var ay := attach_tex_px.y - float(region.position.y)
	if flip_sign < 0.0:
		## flip_h mirrors around the left edge of the atlas draw rect.
		ax = float(region.size.x) - ax
	return Vector2(
		anchor_local.x - ax * scale_factor,
		anchor_local.y - ay * scale_factor,
	)
