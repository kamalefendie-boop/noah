class_name EmbersState
extends StatePart
## Часть мира тлеющих вещей и дыма вне боя (Embers; #637). Откатывается вместе с миром.

const KEY: String = "embers"

## Вещь -> шаг, когда её угли погаснут. Только то, что сейчас при Ное или лежит на земле.
var out_at: Dictionary = {}
## Дым на земле: [[x, y, до какого шага]]. Мира не меняет: видимость и слух его не знают, это показ.
var smoke: Array = []


## Часть тлеющих вещей в мире сейчас.
static func of() -> EmbersState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not out_at.is_empty():
		out["embers"] = out_at.duplicate()
	if not smoke.is_empty():
		out["ground_smoke"] = smoke.duplicate(true)


func restore_from(s: Dictionary) -> void:
	out_at = int_values(s.get("embers", {}))
	smoke = []
	for row: Variant in s.get("ground_smoke", []):
		var r: Array = row
		smoke.append([int(r[0]), int(r[1]), int(r[2])])
