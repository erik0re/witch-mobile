extends SceneTree
## Verify runtime eye/hair placement equals baked anchor - content center
## for every baked state (no catalog nudge path when anchors exist).
##
## Godot_v4.x.exe --headless --path . -s res://tools/verify_character_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")

const STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "idle", "anim": "idle", "frames": 9},
	{"pose": "front", "stride": "front", "anim": "walk", "frames": 14},
	{"pose": "back", "stride": "idle", "anim": "idle", "frames": 9},
	{"pose": "back", "stride": "back", "anim": "walk", "frames": 14},
	{"pose": "se", "stride": "idle", "anim": "idle", "frames": 8},
	{"pose": "sw", "stride": "idle", "anim": "idle", "frames": 8},
	{"pose": "se", "stride": "side_r", "anim": "walk", "frames": 19},
	{"pose": "sw", "stride": "side_l", "anim": "walk", "frames": 19},
]

const HAIR_STYLE_INDICES: Array[int] = [0, 1, 2, 3]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	CATALOG.reload_anchor_store()
	CATALOG.use_face_anchors = true
	var failures := 0
	var checked := 0
	var body := "short"
	for bangs_index in HAIR_STYLE_INDICES:
		var appearance := CharacterAppearance.from_dict({
			"art_style": "human",
			"body_type": body,
			"bangs": bangs_index,
		})
		var style: int = CATALOG.human_hair_style_id(appearance)
		for state in STATES:
			var pose: String = state.pose
			var stride: String = state.stride
			var anim: String = state.anim
			var frames: int = int(state.frames)
			if stride == "idle":
				frames = CATALOG.human_idle_frame_count(pose, appearance)
			elif stride != "idle":
				frames = CATALOG.human_frame_count(
					CATALOG.ANIM_WALK, stride, pose, appearance
				)
			for frame in range(1, frames + 1):
				## Eyes (style-independent; check once when bangs=0).
				## Back views have no face sheets.
				if bangs_index == 0 and pose != "back":
					var face: Vector2 = CATALOG.human_face_anchor(
						appearance, pose, stride, frame
					)
					var eye: Vector2 = CATALOG.human_eye_content_center(
						appearance, pose, stride, frame
					)
					if not face.is_finite() or not eye.is_finite():
						print("MISSING face %s %s/%s frame %d" % [body, pose, stride, frame])
						failures += 1
					else:
						var eye_expected := face - eye
						var eye_got: Vector2 = CATALOG.side_clothing_layer_offset(
							appearance, pose, frame, "eyes_rest", anim, stride
						)
						checked += 1
						if not eye_got.is_equal_approx(eye_expected):
							failures += 1
							print(
								"FAIL eye %s %s/%s frame %d: expected=%s got=%s"
								% [body, pose, stride, frame, eye_expected, eye_got]
							)
				## Hair / scalp
				var scalp: Vector2 = CATALOG.human_scalp_anchor(
					appearance, pose, stride, frame
				)
				var hair: Vector2 = CATALOG.human_hair_content_center(
					appearance, pose, stride
				)
				if not scalp.is_finite() or not hair.is_finite():
					print(
						"MISSING scalp %s %s/%s frame %d style %d"
						% [body, pose, stride, frame, style]
					)
					failures += 1
					continue
				var hair_expected := scalp - hair
				var hair_got: Vector2 = CATALOG.side_clothing_layer_offset(
					appearance, pose, frame, "hair_top_medium", anim, stride
				)
				checked += 1
				## Zero-seed bake → runtime offset should be ~0 (scalp == hair center).
				var ok := (
					hair_got.is_equal_approx(hair_expected)
					and hair_got.is_equal_approx(Vector2.ZERO)
				)
				if not ok:
					failures += 1
					print(
						"FAIL hair %s %s/%s frame %d style %d: expected=%s got=%s"
						% [body, pose, stride, frame, style, hair_expected, hair_got]
					)
				elif frame == 1 and stride == "idle":
					print(
						"PASS hair %s %s/%s style %d: offset=%s"
						% [body, pose, stride, style, hair_got]
					)
	print("verify_character_anchors: %d checked, %d failures" % [checked, failures])
	quit(1 if failures > 0 else 0)
