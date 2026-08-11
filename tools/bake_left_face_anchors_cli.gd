extends SceneTree
## Rebake face anchors for left-facing states only (SW idle + side_l walk).
## Merges into the existing human_anchors.tres. Zero seed / art centers only.
## Prefer the full bake (bake_character_anchors_cli.gd) after side art changes.
##
## Godot_v4.x.exe --headless --path . -s res://tools/bake_left_face_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")
const STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")

const STATES: Array[Dictionary] = [
	{"pose": "sw", "stride": "idle", "frames": 8},
	{"pose": "sw", "stride": "side_l", "frames": 19},
]

const BODY_TYPES: Array[String] = ["short"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var store = STORE_SCRIPT.load_store()
	if store == null:
		store = STORE_SCRIPT.new()
		print("No existing store — creating new.")
	else:
		print("Loaded existing store; updating left face anchors only.")

	var face_baked := 0
	var skipped := 0
	CATALOG.use_face_anchors = false
	CATALOG.clear_texture_cache()

	for body: String in BODY_TYPES:
		var appearance := CharacterAppearance.from_dict({
			"art_style": "human",
			"body_type": body,
		})
		var root := CATALOG.asset_root(appearance)
		for state in STATES:
			var pose: String = state.pose
			var stride: String = state.stride
			var frames: int = int(state.frames)
			if stride == "idle":
				frames = CATALOG.human_idle_frame_count(pose, appearance)
			else:
				frames = CATALOG.human_frame_count(
					CATALOG.ANIM_WALK, stride, pose, appearance
				)
			var head_side: String = CATALOG.human_head_sheet_side(pose, stride)
			var head_anim: String = CATALOG.human_head_anim(stride)
			for frame in range(1, frames + 1):
				var head_frame := 1 if stride != "idle" else frame
				var eyes_path := "%s%s/%s/frame_%d/eyes_rest.png" % [
					root, head_side, head_anim, head_frame,
				]
				if not ResourceLoader.exists(eyes_path):
					print("  skip face %s %s/%s frame %d (missing art)" % [body, pose, stride, frame])
					skipped += 1
					continue
				var eyes := load(eyes_path) as Texture2D
				var eye_bounds: Vector4i = CATALOG.texture_content_bounds(eyes)
				if eye_bounds.z < eye_bounds.x:
					print("  skip face %s %s/%s frame %d (empty art)" % [body, pose, stride, frame])
					skipped += 1
					continue
				var face := Vector2(
					float(eye_bounds.x + eye_bounds.z + 1) * 0.5,
					float(eye_bounds.y + eye_bounds.w + 1) * 0.5,
				)
				store.set_face_anchor(body, pose, stride, frame, face)
				face_baked += 1
				print("  face %s %s/%s frame %d: %s" % [body, pose, stride, frame, face])

	CATALOG.use_face_anchors = true
	if face_baked == 0:
		push_error("bake_left_face_anchors: nothing baked — refusing to save.")
		quit()
		return
	var err: Error = store.save()
	if err != OK:
		push_error("bake_left_face_anchors: save failed (%s)" % err)
		quit()
		return
	print(
		"Baked %d left face anchors (%d skipped) -> %s"
		% [face_baked, skipped, STORE_SCRIPT.STORE_PATH]
	)
	quit()
