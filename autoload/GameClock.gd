extends Node
## Device-local wall clock (player timezone). Drives forest UI, day periods,
## and NPC schedule windows. Does not invent a separate game calendar.
##
## Persist (optional, via GameState):
## - daily one-shot trigger ids for "today" (see try_fire_daily)
## Do NOT save hour/minute — always re-read the device on boot/focus.
## Schedule definitions live in content data (ForestPlotCatalog), not the save.

signal minute_changed(hour: int, minute: int, minute_of_day: int)
signal hour_changed(hour: int)
signal period_changed(period: StringName)

const PERIOD_DAWN := &"dawn"
const PERIOD_DAY := &"day"
const PERIOD_DUSK := &"dusk"
const PERIOD_NIGHT := &"night"

## Inclusive minute-of-day windows (device local).
const DAWN_START := 5 * 60 ## 05:00
const DAY_START := 8 * 60 ## 08:00
const DUSK_START := 18 * 60 ## 18:00
const NIGHT_START := 21 * 60 ## 21:00

var year: int = 0
var month: int = 0
var day: int = 0
var weekday: int = 0 ## 0 = Sunday (Godot Time)
var hour: int = 0
var minute: int = 0
var second: int = 0

var _last_minute_of_day: int = -1
var _last_hour: int = -1
var _period: StringName = &""
var _daily_key: String = ""
var _fired_daily: Dictionary = {} ## trigger_id -> true (session + mirrored from GameState)


func _ready() -> void:
	_load_daily_fired()
	_sync_from_system(true)
	set_process(true)


func _process(_delta: float) -> void:
	_sync_from_system(false)


func _notification(what: int) -> void:
	## Catch phone sleep / alt-tab so schedules catch up without waiting a tick.
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_IN
		or what == NOTIFICATION_WM_WINDOW_FOCUS_IN
		or what == NOTIFICATION_APPLICATION_RESUMED
	):
		_sync_from_system(false)


func minute_of_day() -> int:
	return hour * 60 + minute


func period() -> StringName:
	return _period


func is_daytime() -> bool:
	return _period == PERIOD_DAY or _period == PERIOD_DAWN


func format_hm(use_24h: bool = true) -> String:
	if use_24h:
		return "%02d:%02d" % [hour, minute]
	var h12 := hour % 12
	if h12 == 0:
		h12 = 12
	var suffix := "AM" if hour < 12 else "PM"
	return "%d:%02d %s" % [h12, minute, suffix]


func format_period_label() -> String:
	match _period:
		PERIOD_DAWN:
			return "Dawn"
		PERIOD_DUSK:
			return "Dusk"
		PERIOD_NIGHT:
			return "Night"
		_:
			return "Day"


func format_hud() -> String:
	return "%s · %s" % [format_hm(true), format_period_label()]


## True if minute_of_day is in [start, end). Overnight windows (start > end) wrap midnight.
func is_in_window(start_mod: int, end_mod: int) -> bool:
	return is_mod_in_window(minute_of_day(), start_mod, end_mod)


## Prefer calling on the GameClock autoload (not as a static type call).
func is_mod_in_window(mod: int, start_mod: int, end_mod: int) -> bool:
	var m := posmod(mod, 24 * 60)
	var s := posmod(start_mod, 24 * 60)
	var e := posmod(end_mod, 24 * 60)
	if s == e:
		return true
	if s < e:
		return m >= s and m < e
	return m >= s or m < e


func parse_hm(text: String) -> int:
	var parts := text.strip_edges().split(":")
	if parts.size() < 2:
		return 0
	var h := clampi(int(parts[0]), 0, 23)
	var m := clampi(int(parts[1]), 0, 59)
	return h * 60 + m


func has_fired_daily(trigger_id: String) -> bool:
	if trigger_id.is_empty():
		return false
	_roll_daily_bucket()
	return _fired_daily.has(trigger_id)


## Edge-trigger helper: returns true once per local calendar day per id.
func try_fire_daily(trigger_id: String) -> bool:
	if trigger_id.is_empty():
		return false
	_roll_daily_bucket()
	if _fired_daily.has(trigger_id):
		return false
	_fired_daily[trigger_id] = true
	_save_daily_fired()
	return true


func _sync_from_system(force_emit: bool) -> void:
	var dt := Time.get_datetime_dict_from_system()
	year = int(dt.get("year", 0))
	month = int(dt.get("month", 0))
	day = int(dt.get("day", 0))
	weekday = int(dt.get("weekday", 0))
	hour = int(dt.get("hour", 0))
	minute = int(dt.get("minute", 0))
	second = int(dt.get("second", 0))

	var mod := minute_of_day()
	if not force_emit and mod == _last_minute_of_day:
		return

	var prev_hour := _last_hour
	_last_minute_of_day = mod
	_last_hour = hour
	_roll_daily_bucket()

	var next_period := _period_for_mod(mod)
	var period_changed_flag := next_period != _period
	_period = next_period

	minute_changed.emit(hour, minute, mod)
	if force_emit or hour != prev_hour:
		hour_changed.emit(hour)
	if force_emit or period_changed_flag:
		period_changed.emit(_period)


func _period_for_mod(mod: int) -> StringName:
	if mod >= NIGHT_START or mod < DAWN_START:
		return PERIOD_NIGHT
	if mod < DAY_START:
		return PERIOD_DAWN
	if mod < DUSK_START:
		return PERIOD_DAY
	return PERIOD_DUSK


func _roll_daily_bucket() -> void:
	var key := "%04d-%02d-%02d" % [year, month, day]
	if key == _daily_key:
		return
	_daily_key = key
	_fired_daily.clear()
	_save_daily_fired()


func _load_daily_fired() -> void:
	_daily_key = GameState.schedule_daily_key
	_fired_daily.clear()
	for id in GameState.schedule_fired_ids:
		_fired_daily[str(id)] = true


func _save_daily_fired() -> void:
	GameState.schedule_daily_key = _daily_key
	var ids: Array[String] = []
	for id in _fired_daily.keys():
		ids.append(str(id))
	GameState.schedule_fired_ids = ids
	GameState.save()
