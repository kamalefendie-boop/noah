class_name OrdersState
extends StatePart
## Часть мира приказов, которые ищут Ноя (Orders; #756). Откатывается вместе с миром.

const KEY: String = "orders"

## Кто сейчас ищет Ноя с приказом, по порядку: {id — событие, until — докуда ищет, call — когда крикнет снова,
## last — где видел Ноя в последний раз, bed — у подстилки уже смотрел, heard — Ной знает, что его зовут}.
var calls: Array[Dictionary] = []


static func of() -> OrdersState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func clear() -> void:
	calls = []


func snapshot_into(out: Dictionary) -> void:
	if not calls.is_empty():
		out["order_calls"] = calls.duplicate(true)


func restore_from(s: Dictionary) -> void:
	calls = []
	for raw: Variant in s.get("order_calls", []):
		var c: Dictionary = raw
		var last: Array[int] = []
		last.assign((c["last"] as Array).map(func(v: Variant) -> int: return int(v)))
		calls.append({"id": str(c["id"]), "until": int(c["until"]), "call": int(c["call"]), "last": last,
				"bed": bool(c["bed"]), "heard": bool(c["heard"])})
