class_name DramaState
extends StatePart
## Часть мира Драматурга (Drama; #128). Откатывается вместе с миром.

const KEY: String = "drama"

## План цикла — {cycle, notice, plan [[шаг, кусок]], held [куски], done [куски]}; пусто — не начинал.
var drama: Dictionary = {}


## Часть Драматурга в мире сейчас.
static func of() -> DramaState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not drama.is_empty():
		out["drama"] = drama.duplicate(true)


func restore_from(s: Dictionary) -> void:
	drama = {}
	var src_drama: Variant = s.get("drama", {})
	if src_drama is Dictionary and not (src_drama as Dictionary).is_empty():
		var sd: Dictionary = src_drama
		var plan: Array = []
		for p: Variant in sd.get("plan", []):
			plan.append([int((p as Array)[0]), str((p as Array)[1])])
		var held: Array = []
		for h: Variant in sd.get("held", []):
			held.append(str(h))
		var done: Array = []
		for d: Variant in sd.get("done", []):
			done.append(str(d))
		drama = {"cycle": int(sd.get("cycle", -1)), "notice": int(sd.get("notice", 0)), "plan": plan,
				"held": held, "done": done}
