class_name OccupancyState
extends StatePart
## Часть мира «одна клетка — один человек» (Occupancy; #400). Откатывается вместе с миром.

const KEY: String = "occupancy"

## Кто стоит перед занятой клеткой: кто (код человека или noah) -> с какого шага ждёт.
var waits: Dictionary = {}
## Кому Ной загородил единственный проход (#495): код человека -> шаг, когда тот попросил отойти.
var asked: Dictionary = {}


static func of() -> OccupancyState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not waits.is_empty():
		out["occupancy_waits"] = waits.duplicate()
	if not asked.is_empty():
		out["occupancy_asked"] = asked.duplicate()


func restore_from(s: Dictionary) -> void:
	waits = int_values(s.get("occupancy_waits", {}))
	asked = int_values(s.get("occupancy_asked", {}))
