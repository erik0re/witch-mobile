class_name NpcSchedule
extends RefCounted
## Daily schedule helpers for ForestNpc.
##
## Slot dictionary fields:
## - start / end: "HH:MM" (end exclusive; overnight wrap OK when start > end)
## - action: "wander" | "stand" | "home"
## - offset: Vector2 world offset from home (stand/home)
## - trigger_id: optional; with fire_once, GameClock.try_fire_daily gates it
## - fire_once: bool — run only once per local calendar day when the window opens
##
## On scene enter, resolve the active slot and snap — don't replay the whole day.


static func active_slot(slots: Array, minute_of_day: int) -> Dictionary:
	if slots.is_empty():
		return {}
	## Last matching window wins so later overrides can refine the day.
	var best: Dictionary = {}
	for raw in slots:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var slot: Dictionary = raw
		if bool(slot.get("fire_once", false)):
			var tid := str(slot.get("trigger_id", ""))
			if not tid.is_empty() and GameClock.has_fired_daily(tid):
				continue
		var start_mod := GameClock.parse_hm(str(slot.get("start", "00:00")))
		var end_mod := GameClock.parse_hm(str(slot.get("end", "24:00")))
		if GameClock.is_mod_in_window(minute_of_day, start_mod, end_mod):
			best = slot
	return best


## In-town shop locals stay in the yard all day (start == end → always in window).
static func always_wander_schedule() -> Array[Dictionary]:
	return [
		{"start": "00:00", "end": "00:00", "action": "wander"},
	]


static func default_local_schedule() -> Array[Dictionary]:
	return always_wander_schedule()
