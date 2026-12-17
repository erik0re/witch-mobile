class_name CircleBuffs
extends RefCounted
## A summoning circle placed at home charges, then grants one random buff.
## Charge and buff lengths are wall-clock seconds, so they keep going while
## the game is closed. A buff speeds that job (or the whole game) by 2x.

const CHARGE_SECONDS := 600.0
const BUFF_SECONDS := 60.0
const CYCLE_SECONDS := CHARGE_SECONDS + BUFF_SECONDS
const MULTIPLIER := 2.0

const SPEED := "speed"
const FORAGE := "forage"
const WORKSHOP := "workshop"
const APIARY := "apiary"
const MINE := "mine"
const FARM := "farm"
const SHOP := "shop"


static func ids() -> Array[String]:
	return [SPEED, FORAGE, WORKSHOP, APIARY, MINE, FARM, SHOP]


static func random_id() -> String:
	var all := ids()
	return all[randi() % all.size()]


static func title_of(id: String) -> String:
	match id:
		SPEED:
			return "2× game speed"
		FORAGE:
			return "2× foraging"
		WORKSHOP:
			return "2× workshop"
		APIARY:
			return "2× ranch"
		MINE:
			return "2× mining"
		FARM:
			return "2× farming"
		SHOP:
			return "2× shop"
		_:
			return ""


static func description_of(id: String) -> String:
	match id:
		SPEED:
			return "The whole game runs twice as fast for one minute, including every job while you are away."
		FORAGE:
			return "Your pet gathers herbs and walks the forest path twice as fast."
		WORKSHOP:
			return "Drying, teas, candles, and jars finish in half the time."
		APIARY:
			return "Tending and ranch waits take half as long, so honey, wax, and eggs come twice as fast."
		MINE:
			return "Your pet digs and walks the mine path twice as fast."
		FARM:
			return "Your pet plants, waters, and harvests twice as fast."
		SHOP:
			return "Each sale pays twice as much gold."
		_:
			return ""


static func affects(buff_id: String, kind: String) -> bool:
	return buff_id == SPEED or buff_id == kind


## Work credited between `start` and `end`. Any matching buff counts double.
## Overlapping buffs do not stack past 2×.
static func work_between(start: float, end: float, kind: String, windows: Array) -> float:
	if end <= start:
		return 0.0
	var edges: Array[float] = [start, end]
	for entry in windows:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var window: Dictionary = entry
		if not affects(str(window.get("id", "")), kind):
			continue
		var w_start := float(window.get("start", 0.0))
		var w_end := float(window.get("end", 0.0))
		var a := clampf(w_start, start, end)
		var b := clampf(w_end, start, end)
		if b > a:
			edges.append(a)
			edges.append(b)
	edges.sort()
	var work := 0.0
	var t := start
	var i := 0
	while i < edges.size():
		var edge: float = edges[i]
		if edge > t:
			work += (edge - t) * _pace_at(t, kind, windows)
			t = edge
		i += 1
	if end > t:
		work += (end - t) * _pace_at(t, kind, windows)
	return work


## Wall-clock time when `duration` of work, starting at `start`, is finished.
static func ready_wall(start: float, duration: float, kind: String, windows: Array) -> float:
	if duration <= 0.0:
		return start
	var edges: Array[float] = []
	for entry in windows:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var window: Dictionary = entry
		if not affects(str(window.get("id", "")), kind):
			continue
		var w_end := float(window.get("end", 0.0))
		if w_end <= start:
			continue
		edges.append(maxf(float(window.get("start", 0.0)), start))
		edges.append(w_end)
	edges.sort()
	var t := start
	var left := duration
	var i := 0
	while i < edges.size() and left > 0.00001:
		var edge: float = edges[i]
		if edge > t:
			var pace := _pace_at(t, kind, windows)
			var room := (edge - t) * pace
			if room >= left:
				return t + left / pace
			left -= room
			t = edge
		i += 1
	return t + left


static func _pace_at(at: float, kind: String, windows: Array) -> float:
	for entry in windows:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var window: Dictionary = entry
		if not affects(str(window.get("id", "")), kind):
			continue
		var w_start := float(window.get("start", 0.0))
		var w_end := float(window.get("end", 0.0))
		if at >= w_start and at < w_end:
			return MULTIPLIER
	return 1.0
