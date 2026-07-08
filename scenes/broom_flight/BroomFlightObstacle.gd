class_name BroomFlightObstacle
extends StaticBody2D

const TEX_SHORT := preload("res://assets/broom_flight/obstacle_short.png")
const TEX_MEDIUM := preload("res://assets/broom_flight/obstacle_medium.png")
const TEX_TALL := preload("res://assets/broom_flight/obstacle_tall.png")

const REGION_SHORT := Rect2i(270, 0, 25, 77)
const REGION_MEDIUM := Rect2i(270, 0, 25, 107)
const REGION_TALL := Rect2i(270, 0, 25, 137)
const OBSTACLE_SCALE := 2.5

enum Kind { SHORT, MEDIUM, TALL }
enum Placement { FLOOR, CEILING }

var _passed := false
var _width := 0.0

signal passed(obstacle: BroomFlightObstacle)


static func texture_for_kind(kind: Kind) -> Texture2D:
	match kind:
		Kind.SHORT:
			return TEX_SHORT
		Kind.MEDIUM:
			return TEX_MEDIUM
		_:
			return TEX_TALL


static func region_for_kind(kind: Kind) -> Rect2i:
	match kind:
		Kind.SHORT:
			return REGION_SHORT
		Kind.MEDIUM:
			return REGION_MEDIUM
		_:
			return REGION_TALL


func setup_sprite(kind: Kind, placement: Placement, play_height: float) -> void:
	var region := region_for_kind(kind)
	var scaled_size := _scaled_size(region)
	_width = scaled_size.x
	var body_rect := _body_rect_for_placement(placement, scaled_size, play_height)
	_add_sprite(placement, body_rect, region, texture_for_kind(kind))
	_add_collision_rect(body_rect)


func setup_pair(
	top_kind: Kind,
	bottom_kind: Kind,
	gap_center: float,
	gap_size: float,
	play_height: float,
) -> void:
	var top_region := region_for_kind(top_kind)
	var bottom_region := region_for_kind(bottom_kind)
	var top_size := _scaled_size(top_region)
	var bottom_size := _scaled_size(bottom_region)
	_width = maxf(top_size.x, bottom_size.x)

	var gap_top := gap_center - gap_size * 0.5
	var gap_bottom := gap_center + gap_size * 0.5
	var top_height := minf(top_size.y, gap_top)
	var bottom_height := minf(bottom_size.y, play_height - gap_bottom)
	top_height = maxf(top_height, 1.0)
	bottom_height = maxf(bottom_height, 1.0)

	var top_rect := Rect2(0.0, 0.0, top_size.x, top_height)
	var bottom_rect := Rect2(0.0, play_height - bottom_height, bottom_size.x, bottom_height)

	_add_sprite(Placement.CEILING, top_rect, top_region, texture_for_kind(top_kind))
	_add_sprite(Placement.FLOOR, bottom_rect, bottom_region, texture_for_kind(bottom_kind))
	_add_collision_rect(top_rect)
	_add_collision_rect(bottom_rect)


func _scaled_size(region: Rect2i) -> Vector2:
	return Vector2(region.size) * OBSTACLE_SCALE


func _body_rect_for_placement(placement: Placement, scaled_size: Vector2, play_height: float) -> Rect2:
	if placement == Placement.CEILING:
		return Rect2(0.0, 0.0, scaled_size.x, scaled_size.y)
	return Rect2(0.0, play_height - scaled_size.y, scaled_size.x, scaled_size.y)


func _add_sprite(
	placement: Placement,
	body_rect: Rect2,
	atlas_region: Rect2i,
	texture: Texture2D,
) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = atlas_region
	var sprite := Sprite2D.new()
	sprite.texture = atlas
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	var scale_x := body_rect.size.x / float(atlas_region.size.x)
	var scale_y := body_rect.size.y / float(atlas_region.size.y)
	sprite.scale = Vector2(scale_x, scale_y)

	if placement == Placement.CEILING:
		# Top edge of sprite locked to top of play area.
		sprite.position = Vector2(body_rect.position.x, 0.0)
		sprite.flip_v = false
	else:
		# Bottom edge of sprite locked to bottom of play area.
		sprite.flip_v = true
		sprite.position = Vector2(body_rect.position.x, body_rect.position.y)
	add_child(sprite)


func _add_collision_rect(rect: Rect2) -> void:
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	shape_node.shape = shape
	shape_node.position = rect.position + rect.size * 0.5
	add_child(shape_node)


func try_mark_passed(player_x: float) -> void:
	if _passed:
		return
	if player_x > position.x + _width:
		_passed = true
		passed.emit(self)
