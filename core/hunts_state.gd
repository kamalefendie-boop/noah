class_name HuntsState
extends StatePart
## Часть мира погони по доносу (Hunts; #620). Откатывается вместе с миром.

const KEY: String = "hunts"

## Кто велел найти Ноя ("" — никто не ищет), за что (Hunts.THEFT, Hunts.CRIME), кого послал ("" — пока некого).
var boss: String = ""
var why: String = ""
var by: String = ""
## Кто донёс: за всё, что они знали, Ной и ответит.
var told: Array[String] = []
## С какого шага ищут: до него посланный только идёт за приказом; -1 — ещё не начали.
var from: int = -1
## До какого шага ищут; -1 — пока не найдут.
var until: int = -1
## Где это было — [x, y], туда посланный идёт сначала; пусто — неизвестно или уже ходил.
var at: Array = []
## Место, где Ной спит, уже проверено, с тех пор как его видели.
var bed: bool = false
## Ной видел, что за ним идут.
var seen: bool = false


## Часть погони в мире сейчас.
static func of() -> HuntsState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func clear() -> void:
	restore_from({})


func snapshot_into(out: Dictionary) -> void:
	if boss != "":
		out["hunt"] = {"boss": boss, "why": why, "by": by, "told": told.duplicate(),
				"from": from, "until": until, "at": at.duplicate(), "bed": bed, "seen": seen}


func restore_from(s: Dictionary) -> void:
	var h: Dictionary = s.get("hunt", {})
	boss = str(h.get("boss", ""))
	why = str(h.get("why", ""))
	by = str(h.get("by", ""))
	told = []
	for who: Variant in h.get("told", []):
		told.append(str(who))
	from = int(h.get("from", -1))
	until = int(h.get("until", -1))
	at = []
	for v: Variant in h.get("at", []):
		at.append(int(v))
	bed = bool(h.get("bed", false))
	seen = bool(h.get("seen", false))
