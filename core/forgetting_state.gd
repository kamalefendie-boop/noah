class_name ForgettingState
extends StatePart
## Часть мира забывания Молвы (Forgetting; #300). Откатывается вместе с миром.

const KEY: String = "forgetting"

## Поступки Ноя в этой жизни: поступок -> [сколько раз, шаг последнего].
var acts: Dictionary = {}


## Часть забывания в мире сейчас.
static func of() -> ForgettingState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not acts.is_empty():
		out["forget_acts"] = acts.duplicate(true)


func restore_from(s: Dictionary) -> void:
	acts = {}
	var src: Dictionary = s.get("forget_acts", {})
	for k: Variant in src:
		var a: Array = src[k]
		acts[str(k)] = [int(a[0]), int(a[1])]
