class_name PetStatsPanel
extends TextureRect
## Panel that unfolds under a pet's cell (My Pets list, pet card): one row per
## job (PetLevels.JOBS) with its level, XP bar, and the bonus that level gives.
## As wide as CellList's cell art, with no top edge (it hangs off the cell's
## bottom border). Call `update()` to refresh the numbers.

const INK := Color8(51, 47, 6)
const PAPER := Color8(138, 130, 78)
const WELL := Color8(164, 193, 107)
const XP_FILL := Color8(96, 128, 52)
## Art pixels.
const ROW_H := 20
const LABEL_RECT := Rect2i(3, 1, 30, 7)
const BAR_RECT := Rect2i(34, 3, 20, 3)
const BONUS_RECT := Rect2i(3, 7, 52, 6)
## XP left until the next level ("Max level" at the top).
const NEXT_RECT := Rect2i(3, 13, 52, 6)
const LABEL_FONT_SIZE := 16
const BONUS_FONT_SIZE := 14

static var _art: Texture2D

var pet_uid := ""
var pixel_scale := 1
var _levels: Array[Label] = []
var _bonuses: Array[Label] = []
var _nexts: Array[Label] = []
var _fills: Array[ColorRect] = []


static func create(uid: String, scale: int) -> PetStatsPanel:
	var panel := PetStatsPanel.new()
	panel.pet_uid = uid
	panel.pixel_scale = scale
	panel._build()
	return panel


func _build() -> void:
	name = "Stats"
	texture = art()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	custom_minimum_size = Vector2(texture.get_size()) * pixel_scale
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in PetLevels.JOBS.size():
		var top := Vector2i(0, i * ROW_H)
		var level := CellList.make_label("Level%d" % i, "", LABEL_FONT_SIZE)
		_place(level, Rect2i(LABEL_RECT.position + top, LABEL_RECT.size))
		add_child(level)
		_levels.append(level)
		var fill := ColorRect.new()
		fill.name = "Xp%d" % i
		fill.color = XP_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fill)
		_fills.append(fill)
		var bonus := CellList.make_label("Bonus%d" % i, "", BONUS_FONT_SIZE)
		_place(bonus, Rect2i(BONUS_RECT.position + top, BONUS_RECT.size))
		add_child(bonus)
		_bonuses.append(bonus)
		var next := CellList.make_label("Next%d" % i, "", BONUS_FONT_SIZE)
		_place(next, Rect2i(NEXT_RECT.position + top, NEXT_RECT.size))
		add_child(next)
		_nexts.append(next)
	update()


func update() -> void:
	for i in PetLevels.JOBS.size():
		var job := PetLevels.JOBS[i]
		var xp := GameState.get_pet_job_xp(pet_uid, job)
		var level := PetLevels.level_for(xp)
		_levels[i].text = "%s Lv %d" % [PetLevels.job_name(job), level]
		_bonuses[i].text = bonus_text(pet_uid, job)
		var need := PetLevels.xp_to_next(level)
		var into := PetLevels.xp_into_level(xp)
		_nexts[i].text = "Max level" if need <= 0 else "%d XP to Lv %d" % [need - into, level + 1]
		var ratio := 1.0 if need <= 0 else clampf(float(into) / float(need), 0.0, 1.0)
		var bar := _bar_rect(i)
		_place(_fills[i], Rect2i(bar.position, bar.size))
		_fills[i].size.x *= ratio
		_fills[i].visible = ratio > 0.0


## The bonus `job`'s level gives pet `uid`, e.g. "Gather radius +10%". Farming
## shows harvest speed (1 / harvest time multiplier), the rate pets harvest at.
static func bonus_text(uid: String, job: String) -> String:
	if job == IdleSim.JOB_FORAGING:
		return "Gather radius +%s%%" % _percent(PetLevels.gather_radius_mult(uid) - 1.0)
	if job == IdleSim.JOB_FARM:
		return "Harvest speed +%s%%" % _percent(1.0 / PetLevels.harvest_time_mult(uid) - 1.0)
	if job == IdleSim.JOB_SHOP:
		return "Walk speed +%s%%" % _percent(PetLevels.walk_speed_mult(uid) - 1.0)
	if job == IdleSim.JOB_CRAFTING:
		return "Craft speed +%s%%" % _percent(1.0 / PetLevels.drying_time_mult(uid) - 1.0)
	if job == IdleSim.JOB_BEEKEEPING:
		return "Hive speed +%s%%" % _percent(1.0 / PetLevels.beekeeping_time_mult(uid) - 1.0)
	return ""


## "10" or "2.5" (whole percents drop the ".0").
static func _percent(fraction: float) -> String:
	var value := snappedf(fraction * 100.0, 0.1)
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 1)


static func _bar_rect(row: int) -> Rect2i:
	return Rect2i(BAR_RECT.position + Vector2i(0, row * ROW_H), BAR_RECT.size)


static func art() -> Texture2D:
	if _art != null:
		return _art
	var w := CellList.CELL_TEX.get_width()
	var h := ROW_H * PetLevels.JOBS.size() + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	img.fill_rect(Rect2i(0, 0, 1, h), INK)
	img.fill_rect(Rect2i(w - 1, 0, 1, h), INK)
	img.fill_rect(Rect2i(0, h - 1, w, 1), INK)
	for i in PetLevels.JOBS.size():
		if i > 0:
			img.fill_rect(Rect2i(2, i * ROW_H, w - 4, 1), INK)
		var bar := _bar_rect(i)
		img.fill_rect(bar.grow(1), INK)
		img.fill_rect(bar, WELL)
	_art = ImageTexture.create_from_image(img)
	return _art


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * pixel_scale)
	control.size = Vector2(art_rect.size * pixel_scale)
