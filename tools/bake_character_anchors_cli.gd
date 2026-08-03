extends SceneTree
## Bake face + scalp anchors for the layered human character.
##
## Face/scalp points in human_anchors.tres are the source of truth. Runtime
## places eyes as (face - eye center) and hair as (scalp - hair center) with
## no catalog nudge for states that have anchors.
##
## Seed values come from today's shipping placement (legacy offset path with
## anchors disabled). Edit points in human_anchors.tres by hand to tune;
## re-running this bake overwrites hand edits.
##
## Godot_v4.x.exe --headless --path . -s res://tools/bake_character_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")
const STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")

const STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "idle", "anim": "idle", "frames": 2},
	{"pose": "front", "stride": "front", "anim": "walk", "frames": 7},
	{"pose": "se", "stride": "idle", "anim": "idle", "frames": 2},
	{"pose": "sw", "stride": "idle", "anim": "idle", "frames": 2},
	{"pose": "se", "stride": "side_r", "anim": "walk", "frames": 7},
	{"pose": "sw", "stride": "side_l", "anim": "walk", "frames": 7},
]

const BODY_TYPES: Array[String] = ["short", "tall"]
## 0-based bangs_index values to bake scalp for (style folders 1–4).
const HAIR_STYLE_INDICES: Array[int] = [0, 1, 2, 3]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var store = STORE_SCRIPT.new()
	var face_baked := 0
	var scalp_baked := 0
	var skipped := 0
	## Seed from legacy placement; do not leave catalog anchors enabled while seeding.
	CATALOG.use_face_anchors = false
	for body: String in BODY_TYPES:
		var appearance := CharacterAppearance.from_dict({
			"art_style": "human",
			"body_type": body,
			"bangs": 0,
		})
		var root := CATALOG.asset_root(appearance)
		for state in STATES:
			var pose: String = state.pose
			var stride: String = state.stride
			var anim: String = state.anim
			var frames: int = int(state.frames)
			var head_side: String = CATALOG.human_head_sheet_side(pose, stride)
			var head_anim: String = CATALOG.human_head_anim(stride)
			for frame in range(1, frames + 1):
				var eyes_path := "%s%s/%s/frame_%d/eyes_rest.png" % [
					root, head_side, head_anim, frame,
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
				var eye_center := Vector2(
					float(eye_bounds.x + eye_bounds.z + 1) * 0.5,
					float(eye_bounds.y + eye_bounds.w + 1) * 0.5,
				)
				var eye_seed: Vector2 = CATALOG.side_clothing_layer_offset(
					appearance, pose, frame, "eyes_rest", anim, stride
				)
				var face := eye_center + eye_seed
				store.set_face_anchor(body, pose, stride, frame, face)
				face_baked += 1
				print(
					"  face %s %s/%s frame %d: eye=%s seed=%s -> %s"
					% [body, pose, stride, frame, eye_center, eye_seed, face]
				)
				for bangs_index in HAIR_STYLE_INDICES:
					appearance.bangs_index = bangs_index
					var style: int = CATALOG.human_hair_style_id(appearance)
					var hair_center: Vector2 = CATALOG.human_hair_content_center(
						appearance, pose, stride
					)
					if not hair_center.is_finite():
						print(
							"  skip scalp %s %s/%s frame %d style %d (missing hair)"
							% [body, pose, stride, frame, style]
						)
						skipped += 1
						continue
					var hair_seed: Vector2 = CATALOG.side_clothing_layer_offset(
						appearance, pose, frame, "hair_top_medium", anim, stride
					)
					var scalp := hair_center + hair_seed
					store.set_scalp_anchor(body, pose, stride, frame, style, scalp)
					scalp_baked += 1
					print(
						"  scalp %s %s/%s frame %d style %d: hair=%s seed=%s -> %s"
						% [body, pose, stride, frame, style, hair_center, hair_seed, scalp]
					)
	CATALOG.use_face_anchors = true
	if face_baked == 0 and scalp_baked == 0:
		push_error("bake_character_anchors: nothing baked — refusing to save.")
		quit()
		return
	var dir := ProjectSettings.globalize_path(STORE_SCRIPT.STORE_PATH).get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var err: Error = store.save()
	if err != OK:
		push_error("bake_character_anchors: save failed (%s)" % err)
		quit()
		return
	print(
		"Baked %d face + %d scalp anchors (%d skipped) -> %s"
		% [face_baked, scalp_baked, skipped, STORE_SCRIPT.STORE_PATH]
	)
	quit()
