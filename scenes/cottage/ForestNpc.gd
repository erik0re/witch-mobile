class_name ForestNpc
extends Node2D

## Layered human NPC that idles, then wanders a short distance every few seconds.

const SHADOW_SEGMENTS := 20
const SPRITE_HEIGHT_PX := 28.0
const WANDER_SPEED := 34.0
const WANDER_RADIUS := 36.0
const IDLE_MIN := 2.0
const IDLE_MAX := 4.5
const WALK_STOP_DIST := 1.5

@export var speaker_name := "NPC"
@export var talk_line := "Hi!"
@export var appearance_seed := 0

var _feet_shadow: Polygon2D
var _character: LayeredCharacterSprite
var _appearance: CharacterAppearance
var _portrait: ImageTexture
var _home := Vector2.ZERO
var _target := Vector2.ZERO
var _moving := false
var _idle_timer := 0.0
var _human_pose := CharacterPartCatalog.FACING_HUMAN_FRONT
var _map_size_tiles := Vector2i(20, 24)
var _tile_size := 16
var _wander_enabled := true


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_refresh_map_bounds()
	_build_visual()
	_portrait = _make_portrait_texture()
	_idle_timer = randf_range(IDLE_MIN * 0.4, IDLE_MAX)
	call_deferred("_capture_home")
	set_physics_process(true)


func _capture_home() -> void:
	_home = position
	_refresh_map_bounds()


func get_speaker_name() -> String:
	return speaker_name


func get_talk_line() -> String:
	return talk_line


func get_portrait_texture() -> Texture2D:
	return _portrait


func set_wander_enabled(enabled: bool) -> void:
	_wander_enabled = enabled
	if not enabled and _moving:
		_stop_walk()


func _build_visual() -> void:
	_feet_shadow = Polygon2D.new()
	_feet_shadow.name = "FeetShadow"
	_feet_shadow.z_index = -1
	_feet_shadow.antialiased = true
	add_child(_feet_shadow)

	## Shared player pipeline: LayeredCharacterSprite + baked face/scalp anchors.
	CharacterPartCatalog.reload_anchor_store()
	CharacterPartCatalog.use_face_anchors = true
	_appearance = make_appearance_from_seed(appearance_seed if appearance_seed != 0 else hash(speaker_name))
	_character = LayeredCharacterSprite.new()
	_character.name = "LayeredCharacterSprite"
	add_child(_character)
	_character.setup(_appearance)
	_character.set_sprite_height(SPRITE_HEIGHT_PX)
	_character.set_walk_speed_scale(0.7)
	_character.set_ground_shadow_enabled(false)
	_character.set_human_state(_human_pose, "idle")
	_character.set_walking(false)
	_update_feet_shadow(false)


static func make_appearance_from_seed(seed_value: int) -> CharacterAppearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else 1
	var appearance := CharacterAppearance.defaults()
	appearance.art_style = CharacterAppearance.ART_STYLE_HUMAN
	## Spread looks across the palette so villagers don't clone each other.
	appearance.set_index("body_type", 1 if rng.randf() < 0.4 else 0)
	appearance.set_index("skin_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("hair_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("eye_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	var hair_style := rng.randi_range(0, maxi(0, CharacterPartCatalog.HUMAN_HAIR_STYLE_COUNT - 1))
	appearance.set_index("bangs", hair_style)
	appearance.set_index("hair", hair_style)
	appearance.set_index("top", rng.randi())
	appearance.set_index("top_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("bottoms", rng.randi())
	appearance.set_index("bottoms_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("shoes_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	if rng.randf() < 0.35:
		appearance.set_index("hair_highlights", 1)
		appearance.set_index("hair_highlight_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	return appearance


func _physics_process(delta: float) -> void:
	if not _wander_enabled or _character == null:
		return
	if _moving:
		var to_target := _target - position
		var dist := to_target.length()
		if dist <= WALK_STOP_DIST:
			if ForestTileCollision.is_blocked(get_parent() as Node2D, _target):
				_stop_walk()
				return
			position = _target
			_stop_walk()
			return
		var step := to_target.normalized() * WANDER_SPEED * delta
		if step.length() > dist:
			step = to_target
		var map_root := get_parent() as Node2D
		var next := ForestTileCollision.resolve_move(map_root, position, step)
		if next.distance_squared_to(position) < 0.01:
			_stop_walk()
			return
		position = next
		_clamp_to_map()
		if ForestTileCollision.is_blocked(map_root, _target):
			## Give up on targets that landed inside collision.
			if position.distance_to(_target) < WANDER_RADIUS * 0.35:
				_stop_walk()
				return
		_apply_walk_direction(to_target)
		_update_feet_shadow(true)
		return

	_idle_timer -= delta
	if _idle_timer > 0.0:
		_update_feet_shadow(false)
		return
	_pick_wander_target()
	_moving = true
	_character.set_walking(true)
	_apply_walk_direction(_target - position)
	_update_feet_shadow(true)


func _stop_walk() -> void:
	_moving = false
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	if _character != null:
		_character.set_walking(false)
		_character.set_human_state(_human_pose, "idle")
	_update_feet_shadow(false)


func _pick_wander_target() -> void:
	var map_root := get_parent() as Node2D
	for _attempt in range(8):
		var angle := randf() * TAU
		var dist := randf_range(10.0, WANDER_RADIUS)
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if not ForestTileCollision.is_blocked(map_root, candidate):
			_target = candidate
			return
	_target = position


func _apply_walk_direction(direction: Vector2) -> void:
	if direction.length_squared() < 0.0001:
		return
	var abs_x := absf(direction.x)
	var abs_y := absf(direction.y)
	var stride := "front"
	if abs_x > abs_y:
		if direction.x < 0.0:
			_human_pose = CharacterPartCatalog.FACING_SW
			stride = "side_l"
		else:
			_human_pose = CharacterPartCatalog.FACING_SE
			stride = "side_r"
	elif direction.y < 0.0:
		_human_pose = CharacterPartCatalog.FACING_HUMAN_BACK
		stride = "back"
	else:
		_human_pose = CharacterPartCatalog.FACING_HUMAN_FRONT
		stride = "front"
	_character.set_human_state(_human_pose, stride)


func _refresh_map_bounds() -> void:
	var clearing := get_parent()
	if clearing == null:
		return
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())


func _clamp_to_map() -> void:
	position = _clamp_point(position)


func _clamp_point(point: Vector2) -> Vector2:
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := 10.0
	point.x = clampf(point.x, margin, map_w - margin)
	point.y = clampf(point.y, margin, map_h - margin)
	return point


func _update_feet_shadow(walking: bool) -> void:
	if _feet_shadow == null:
		return
	var radius_x := SPRITE_HEIGHT_PX * 0.157
	var radius_y := SPRITE_HEIGHT_PX * 0.04
	if walking and _character != null and _character.has_method("get_walk_frame"):
		var frame: int = _character.get_walk_frame()
		var step_weight := 1.0 if frame == 1 or frame == 3 else 0.35
		radius_x *= 1.0 + step_weight * 0.06
		radius_y *= 1.0 - step_weight * 0.04
	_feet_shadow.position = Vector2.ZERO
	_feet_shadow.polygon = _ellipse(radius_x, radius_y)
	_feet_shadow.color = Color(0.0, 0.0, 0.0, 0.48 if walking else 0.42)


func _ellipse(radius_x: float, radius_y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.resize(SHADOW_SEGMENTS)
	for i in SHADOW_SEGMENTS:
		var angle := TAU * float(i) / float(SHADOW_SEGMENTS)
		points[i] = Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return points


func _make_portrait_texture() -> ImageTexture:
	var size := 64
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.45, 0.55, 0.42, 1.0))
	if _appearance == null:
		return ImageTexture.create_from_image(out)
	var skin := CharacterColorPalettes.skin_color(_appearance.skin_color_index)
	var hair := CharacterColorPalettes.hair_color(_appearance.hair_color_index)
	var cx := size / 2
	var cy := size / 2 + 4
	## Hair dome.
	_fill_circle(out, cx, cy - 6, 22, hair)
	## Face.
	_fill_circle(out, cx, cy + 2, 16, skin)
	return ImageTexture.create_from_image(out)


func _fill_circle(image: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var r2 := radius * radius
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r2:
				image.set_pixel(x, y, color)
