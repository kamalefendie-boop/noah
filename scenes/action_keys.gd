class_name ActionKeys
extends RefCounted
## Цифры и удержание относятся только к вводу игрока. В запись попадает готовая команда.

const HOLD_MS: int = 600
const FIXED: Dictionary = {
	"auto": 1, "cache": 2, "hide": 3, "unhide": 3,
	"follow": 4, "unfollow": 4, "stone": 5,
	"crest": 1, "chide": 2, "cfree": 3, "cgrab:free": 1, "cgrab:hold": 2, "cdodge:no": 1,
}

var id: String = ""
var key: int = 0
var _start: int = 0
var _bar: ColorRect


static func irreversible(action: String) -> bool:
	if action.begins_with("b:"):
		return action.get_slice(":", 1) in ["stab", "attack"]
	var data: Dictionary = Actions.actions.get(action.get_slice(Actions.DOSE_SEP, 0), {})
	if str(data.get("deed", "")) != "":
		return true
	for effect: Dictionary in data.get("effects", []):
		if effect["k"] == "kill":
			return true
	return false


## Сначала резервируем цифры для постоянных приёмов. Порядок отбора первых пяти не меняем.
## Когда все пять необратимы, последняя доступна только удержанием мыши.
static func assign(list: Array[Dictionary]) -> void:
	var free: Array[int] = [1, 2, 3, 4, 5]
	for entry: Dictionary in list:
		var action: String = str(entry["id"])
		entry["hold"] = irreversible(action)
		entry["key"] = 0
		var fixed: int = int(FIXED.get(action.get_slice(":", 1) if action.begins_with("b:") else action, 0))
		if free.has(fixed):
			entry["key"] = fixed
			free.erase(fixed)
	for entry: Dictionary in list:
		if int(entry["key"]) != 0:
			continue
		for digit: int in free:
			if digit != 1 or not entry["hold"]:
				entry["key"] = digit
				break
		free.erase(int(entry["key"]))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["key"]) > 0 and (int(b["key"]) == 0 or int(a["key"]) < int(b["key"])))


func begin(action: String, digit: int, bar: ColorRect) -> void:
	cancel()
	id = action
	key = digit  # 0 — мышь
	_start = Time.get_ticks_msec()
	_bar = bar


func cancel() -> void:
	if is_instance_valid(_bar):
		_bar.anchor_right = 0
	_bar = null
	id = ""
	key = 0


func advance(now: int) -> String:
	if id == "":
		return ""
	if not is_instance_valid(_bar) or not _bar.is_visible_in_tree():
		cancel()
		return ""
	_bar.anchor_right = clampf(float(now - _start) / HOLD_MS, 0.0, 1.0)
	if now - _start < HOLD_MS:
		return ""
	var confirmed: String = id
	cancel()
	return confirmed
