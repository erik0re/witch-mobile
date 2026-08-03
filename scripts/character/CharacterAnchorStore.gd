class_name CharacterAnchorStore
extends Resource
## Baked per-frame anchor points for the layered human character.
##
## An anchor is a point in body-canvas texture pixels (32x64 space) that marks
## an anatomical spot on a specific body frame. Attachments (eyes, hair;
## clothes later) are placed relative to anchors instead of hand-tuned pixel
## nudges. Rebuild with tools/bake_character_anchors_cli.gd.
## Coverage: front + SE/SW idle and side-walk (short/tall); face + scalp.

const STORE_PATH := "res://assets/characters/anchors/human_anchors.tres"

## "body|pose|stride|frame" -> Vector2 face point in texture pixels.
## Face = midpoint of the eye line on that body frame.
@export var face: Dictionary = {}
## "body|pose|stride|frame|style" -> Vector2 scalp / hair attach point.
## Style is the 1-based hair style id (matches hair/N/ folders).
@export var scalp: Dictionary = {}


static func store_exists() -> bool:
	return ResourceLoader.exists(STORE_PATH)


static func load_store() -> Resource:
	if not store_exists():
		return null
	return load(STORE_PATH)


static func make_key(body_type: String, pose: String, stride: String, frame: int) -> String:
	return "%s|%s|%s|%d" % [body_type, pose, stride, frame]


static func make_scalp_key(
	body_type: String,
	pose: String,
	stride: String,
	frame: int,
	style: int,
) -> String:
	return "%s|%s|%s|%d|%d" % [body_type, pose, stride, frame, style]


func has_face_anchor(body_type: String, pose: String, stride: String, frame: int) -> bool:
	return face.has(make_key(body_type, pose, stride, frame))


## Returns Vector2.INF when no anchor is baked for this state.
func face_anchor(body_type: String, pose: String, stride: String, frame: int) -> Vector2:
	return face.get(make_key(body_type, pose, stride, frame), Vector2.INF) as Vector2


func set_face_anchor(body_type: String, pose: String, stride: String, frame: int, point: Vector2) -> void:
	face[make_key(body_type, pose, stride, frame)] = point


func has_scalp_anchor(
	body_type: String,
	pose: String,
	stride: String,
	frame: int,
	style: int,
) -> bool:
	return scalp.has(make_scalp_key(body_type, pose, stride, frame, style))


## Returns Vector2.INF when no scalp anchor is baked for this state/style.
func scalp_anchor(
	body_type: String,
	pose: String,
	stride: String,
	frame: int,
	style: int,
) -> Vector2:
	return scalp.get(make_scalp_key(body_type, pose, stride, frame, style), Vector2.INF) as Vector2


func set_scalp_anchor(
	body_type: String,
	pose: String,
	stride: String,
	frame: int,
	style: int,
	point: Vector2,
) -> void:
	scalp[make_scalp_key(body_type, pose, stride, frame, style)] = point


func save(path: String = STORE_PATH) -> Error:
	return ResourceSaver.save(self, path)
