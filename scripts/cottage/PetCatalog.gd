class_name PetCatalog
extends RefCounted

const PET_TOAD := "toad"
const PET_CROW := "crow"
const PET_CAT := "cat"

const ALL_PETS: Array[String] = [PET_TOAD, PET_CROW, PET_CAT]


static func display_name(pet_id: String) -> String:
	match pet_id:
		PET_TOAD:
			return "Toad"
		PET_CROW:
			return "Crow"
		PET_CAT:
			return "Cat"
		_:
			return "Pet"


static func body_color(pet_id: String) -> Color:
	match pet_id:
		PET_TOAD:
			return Color(0.28, 0.72, 0.34)
		PET_CROW:
			return Color(0.12, 0.12, 0.14)
		PET_CAT:
			return Color(0.92, 0.55, 0.22)
		_:
			return Color(0.7, 0.7, 0.7)


static func is_valid(pet_id: String) -> bool:
	return pet_id in ALL_PETS


static func make_ball_texture(color: Color, diameter: int = 28) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(diameter * 0.5, diameter * 0.5)
	var radius := diameter * 0.5 - 0.5
	for y in range(diameter):
		for x in range(diameter):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			if d <= radius:
				var shade := 1.0 - clampf((d / radius) * 0.22, 0.0, 0.22)
				var highlight := 1.0
				if d < radius * 0.45 and x + y < diameter:
					highlight = 1.12
				img.set_pixel(x, y, Color(color.r * shade * highlight, color.g * shade * highlight, color.b * shade * highlight, 1.0))
	return ImageTexture.create_from_image(img)
