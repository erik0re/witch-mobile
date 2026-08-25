extends SceneTree
## Godot_v4.x.exe --headless --path . -s res://tools/verify_pet_sprites_cli.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var pets: Array[String] = [PetCatalog.PET_CAT, PetCatalog.PET_TOAD]
	pets.append_array(PetCatalog.DARKING_PETS)
	for pet_id in pets:
		var frames := PetCatalog.sprite_frames(pet_id)
		var icon := PetCatalog.icon_texture(pet_id, 28)
		print(
			"pet=%s frames=%s icon=%s"
			% [pet_id, frames != null, icon != null]
		)
		if frames != null:
			for anim in frames.get_animation_names():
				print("  anim=%s frames=%d loop=%s" % [
					anim,
					frames.get_frame_count(anim),
					frames.get_animation_loop(anim),
				])
	var pet := CottagePet.new()
	root.add_child(pet)
	pet.setup(PetCatalog.PET_CAT, Vector2(80, 80), "TestCat", "uid1")
	var anim := pet.get_node("AnimSprite") as AnimatedSprite2D
	var ball := pet.get_node("BallSprite") as Sprite2D
	print("cat anim visible=%s playing=%s anim=%s" % [anim.visible, anim.is_playing(), anim.animation])
	pet.setup(PetCatalog.PET_TOAD, Vector2(100, 80), "TestToad", "uid2")
	print("toad anim=%s ball=%s" % [anim.animation, ball.visible])
	pet.setup(PetCatalog.PET_DARKING_2, Vector2(140, 80), "TestDarking", "uid4")
	var darking := pet.get_node_or_null("DarkingSprite")
	print("darking visible=%s ball=%s anim=%s" % [
		darking != null and darking.visible, ball.visible, anim.visible
	])
	quit()
