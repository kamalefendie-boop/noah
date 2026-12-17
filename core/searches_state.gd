class_name SearchesState
extends StatePart
## Часть мира обыска без поимки (Searches; #297). Откатывается вместе с миром.

const KEY: String = "searches"

## Кто сейчас идёт к Ною требовать карманы ("" — никто), с каким поводом и до какого шага идёт.
## Повод держится и пока открыто окно обыска (WorldState.catch_offer хранит только кто и что).
var by: String = ""
var why: String = ""
var until: int = 0
## Отдых: человек -> шаг, раньше которого он снова не обыскивает.
var rest: Dictionary = {}


## Часть обыска в мире сейчас.
static func of() -> SearchesState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if by != "" or why != "":
		out["search_by"] = [by, why, until]
	if not rest.is_empty():
		out["search_rest"] = rest.duplicate()


func restore_from(s: Dictionary) -> void:
	by = ""
	why = ""
	until = 0
	var cur: Array = s.get("search_by", [])
	if cur.size() == 3:
		by = str(cur[0])
		why = str(cur[1])
		until = int(cur[2])
	rest = int_values(s.get("search_rest", {}))
