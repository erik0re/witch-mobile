class_name ForestHouseProp
extends RefCounted
## Feet-anchored house sprite with opaque tile-row collision.
## Same y-sort band as trees/player so you can walk behind or in front.
##
## Door prompts: edit DOOR_CELL_ANCHORS and DOOR_PROMPT_RADIUS_PX.

const STUMP_HOUSE_PATH := "res://assets/home/craftpix/sprites/stump_house.png"

const WORLD_Y_SORT_Z := 5
const HOUSE_GROUP := &"forest_house"
const TILE_PX := TileMath.TILE_PX
const ALPHA := 0.04
const HOUSE_SHADER: Shader = preload("res://shaders/house_bottom_fade.gdshader")
## How far north of the feet the 3/4 base is painted (opaque skirt / flare).
## Collision columns in this band drop to the ground line so you can't walk under the art.
const BASE_COLLISION_EXTRA_NORTH := {
	"stump_house.png": 36,
	"acorn_house.png": 56,
}

## House sheets are 16px atlas cells (320×320 → cells 0–19).
const HOUSE_ATLAS_CELL_PX := 16
## How close the player must stand to a door anchor for the Go in button.
const DOOR_PROMPT_RADIUS_PX := 32.0
## cell is atlas (x, y); fractional x/y allowed (e.g. 5.5). v: "top" | "middle" | "bottom".
## Horizontal is always the middle of the cell.
const DOOR_CELL_ANCHORS := {
	"hobbit_house_1.png": {"cell": Vector2(5.5, 18), "v": "top"},
	"hobbit_house_2.png": {"cell": Vector2(5.5, 18), "v": "middle"},
	"hobbit_house_3.png": {"cell": Vector2(7, 18), "v": "middle"},
	"stump_house.png": {"cell": Vector2(5.5, 18), "v": "middle"},
	"acorn_house.png": {"cell": Vector2(4.75, 18), "v": "bottom"},
	"mushroom_house.png": {"cell": Vector2(5, 18), "v": "middle"},
}

static var _outline_material: ShaderMaterial


static func spawn(
	forest: Node2D,
	tex: Texture2D,
	feet_world: Vector2,
	house_name: String = "House",
) -> Node2D:
	if forest == null or tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex)
	var display_h := float(region.size.y) if region.size.y > 0 else float(tex.get_height())

	var root := Node2D.new()
	root.name = house_name
	root.position = feet_world
	root.z_index = WORLD_Y_SORT_Z
	root.y_sort_enabled = false
	root.add_to_group(String(HOUSE_GROUP))
	root.set_meta("ignore_wind", true)
	root.set_meta("house_texture", tex)
	root.set_meta("visual_feet_world", feet_world)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.z_as_relative = true
	sprite.z_index = 0
	SpriteRegionUtil.setup_feet_anchored_sprite(sprite, tex, display_h, region, true)
	sprite.material = _house_outline_material()
	root.add_child(sprite)

	root.set_meta("house_polygons", _build_row_collision_polygons(tex, region, display_h))
	root.set_meta("door_anchor_world", door_anchor_world(tex, feet_world))
	root.set_meta("door_prompt_radius", DOOR_PROMPT_RADIUS_PX)

	forest.add_child(root)
	return root


## Moves a spawned house to new feet. Its collision polygons are feet-local.
static func move(root: Node2D, feet_world: Vector2) -> void:
	root.position = feet_world
	root.set_meta("visual_feet_world", feet_world)
	root.set_meta("door_anchor_world", door_anchor_world(root.get_meta("house_texture") as Texture2D, feet_world))


static func door_anchor_world(tex: Texture2D, feet_world: Vector2) -> Vector2:
	if tex == null:
		return feet_world
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size.x < 1 or region.size.y < 1:
		return feet_world
	var layout := _feet_layout(tex, region, float(region.size.y))
	var local := _texture_point_to_local(
		_door_anchor_tex_px(tex), region, layout.x, layout.y
	)
	return feet_world + local


static func _house_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = HOUSE_SHADER
		_outline_material.set_shader_parameter("fade_rows", 0.0)
	return _outline_material


static func _texture_path(tex: Texture2D) -> String:
	return "" if tex == null else tex.resource_path


static func _base_collision_extra_north(tex: Texture2D) -> int:
	return int(BASE_COLLISION_EXTRA_NORTH.get(_texture_path(tex).get_file(), 0))


static func _feet_layout(tex: Texture2D, region: Rect2i, display_h: float) -> Vector2:
	## (scale_factor, feet_local_y) matching the feet-anchored sprite.
	var scale_factor := display_h / float(region.size.y)
	var feet_row := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	var feet_local_y := float(feet_row - region.position.y + 1) * scale_factor
	return Vector2(scale_factor, feet_local_y)


static func _build_row_collision_polygons(
	tex: Texture2D,
	region: Rect2i,
	display_h: float,
) -> Array:
	var out: Array = []
	if tex == null or region.size.x < 1 or region.size.y < 1:
		return out
	var image := tex.get_image()
	if image == null or image.is_empty():
		return out
	if image.is_compressed():
		image.decompress()

	var feet_row := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	var extra_north := _base_collision_extra_north(tex)
	var tile_y0: int
	var tile_y1: int
	if extra_north > 0:
		## Pixel-accurate skirt: every opaque column from the feet up through the flare.
		tile_y1 = feet_row
		tile_y0 = feet_row - extra_north
	else:
		var bottom_tile_y := int(floor(float(feet_row) / float(TILE_PX))) * TILE_PX
		tile_y0 = bottom_tile_y
		tile_y1 = bottom_tile_y + TILE_PX - 1
	tile_y0 = clampi(tile_y0, region.position.y, region.position.y + region.size.y - 1)
	tile_y1 = clampi(tile_y1, region.position.y, region.position.y + region.size.y - 1)
	if tile_y1 < tile_y0:
		return out

	var layout := _feet_layout(tex, region, display_h)
	if extra_north > 0:
		return _build_column_collision_polygons(image, region, layout, tile_y0, tile_y1)

	var run_x0 := -1
	var x_end := region.position.x + region.size.x
	for x in range(region.position.x, x_end + 1):
		var solid := false
		if x < x_end:
			for y in range(tile_y0, tile_y1 + 1):
				if image.get_pixel(x, y).a > ALPHA:
					solid = true
					break
		if solid:
			if run_x0 < 0:
				run_x0 = x
		elif run_x0 >= 0:
			var poly := _run_to_local_poly(
				run_x0, x - 1, tile_y0, tile_y1, image, region, layout.x, layout.y
			)
			if poly.size() >= 3:
				out.append(poly)
			run_x0 = -1
	return out


static func _build_column_collision_polygons(
	image: Image,
	region: Rect2i,
	layout: Vector2,
	y0: int,
	y1: int,
) -> Array:
	var out: Array = []
	var run_x0 := -1
	var run_oy0 := 0
	var run_oy1 := 0
	var x_end := region.position.x + region.size.x
	for x in range(region.position.x, x_end + 1):
		var oy0 := y1 + 1
		var oy1 := y0 - 1
		if x < x_end:
			for y in range(y0, y1 + 1):
				if image.get_pixel(x, y).a > ALPHA:
					oy0 = mini(oy0, y)
					oy1 = maxi(oy1, y)
		## 3/4 art paints the side flares above the feet. Drop every solid
		## column to the ground line so you can't walk under the drawn base.
		if oy1 >= oy0:
			oy1 = y1
		var solid := oy1 >= oy0
		if solid and run_x0 >= 0 and oy0 == run_oy0 and oy1 == run_oy1:
			continue
		if run_x0 >= 0:
			var poly := _rect_to_local_poly(
				run_x0, x - 1, run_oy0, run_oy1, region, layout.x, layout.y
			)
			if poly.size() >= 3:
				out.append(poly)
			run_x0 = -1
		if solid:
			run_x0 = x
			run_oy0 = oy0
			run_oy1 = oy1
	return out


static func _rect_to_local_poly(
	x0: int,
	x1: int,
	y0: int,
	y1: int,
	region: Rect2i,
	scale_factor: float,
	feet_local_y: float,
) -> PackedVector2Array:
	var tl := _texture_point_to_local(Vector2(float(x0), float(y0)), region, scale_factor, feet_local_y)
	var br := _texture_point_to_local(
		Vector2(float(x1) + 1.0, float(y1) + 1.0),
		region,
		scale_factor,
		feet_local_y,
	)
	return PackedVector2Array([
		Vector2(tl.x, tl.y),
		Vector2(br.x, tl.y),
		Vector2(br.x, br.y),
		Vector2(tl.x, br.y),
	])


static func _run_to_local_poly(
	x0: int,
	x1: int,
	y0: int,
	y1: int,
	image: Image,
	region: Rect2i,
	scale_factor: float,
	feet_local_y: float,
) -> PackedVector2Array:
	var opaque_y0 := y1
	var opaque_y1 := y0
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			if image.get_pixel(x, y).a > ALPHA:
				opaque_y0 = mini(opaque_y0, y)
				opaque_y1 = maxi(opaque_y1, y)
	if opaque_y1 < opaque_y0:
		return PackedVector2Array()
	var tl := _texture_point_to_local(Vector2(float(x0), float(opaque_y0)), region, scale_factor, feet_local_y)
	var br := _texture_point_to_local(
		Vector2(float(x1) + 1.0, float(opaque_y1) + 1.0),
		region,
		scale_factor,
		feet_local_y,
	)
	return PackedVector2Array([
		Vector2(tl.x, tl.y),
		Vector2(br.x, tl.y),
		Vector2(br.x, br.y),
		Vector2(tl.x, br.y),
	])


static func _door_cell_def(tex: Texture2D) -> Dictionary:
	var def: Variant = DOOR_CELL_ANCHORS.get(_texture_path(tex).get_file(), null)
	return def as Dictionary if def is Dictionary else {}


static func _authored_door_cell(tex: Texture2D) -> Vector2:
	var cell_v: Variant = _door_cell_def(tex).get("cell", Vector2.INF)
	if cell_v is Vector2:
		return cell_v as Vector2
	if cell_v is Vector2i:
		return Vector2(cell_v as Vector2i)
	return Vector2.INF


static func _door_anchor_tex_px(tex: Texture2D) -> Vector2:
	var def := _door_cell_def(tex)
	var cell := _authored_door_cell(tex)
	if not def.is_empty() and cell != Vector2.INF:
		return _cell_anchor_tex_px(cell, str(def.get("v", "middle")))
	## Unlisted house: center of the opaque bottom edge.
	var region := SpriteRegionUtil.opaque_region(tex)
	return Vector2(
		float(region.position.x) + float(region.size.x) * 0.5,
		float(region.position.y + region.size.y),
	)


static func _cell_anchor_tex_px(cell: Vector2, v_align: String) -> Vector2:
	var origin := Vector2(cell.x * float(HOUSE_ATLAS_CELL_PX), cell.y * float(HOUSE_ATLAS_CELL_PX))
	var mid_x := origin.x + float(HOUSE_ATLAS_CELL_PX) * 0.5
	match v_align:
		"top":
			return Vector2(mid_x, origin.y)
		"bottom":
			return Vector2(mid_x, origin.y + float(HOUSE_ATLAS_CELL_PX))
		_:
			return Vector2(mid_x, origin.y + float(HOUSE_ATLAS_CELL_PX) * 0.5)


static func _texture_point_to_local(
	tex_pt: Vector2,
	region: Rect2i,
	scale_factor: float,
	feet_local_y: float,
) -> Vector2:
	## Matches SpriteRegionUtil.setup_feet_anchored_sprite placement.
	var atlas := (tex_pt - Vector2(region.position)) * scale_factor
	return Vector2(
		atlas.x - float(region.size.x) * scale_factor * 0.5,
		atlas.y - feet_local_y,
	)
