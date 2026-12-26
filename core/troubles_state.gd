class_name TroublesState
extends StatePart
## Часть мира бед, которые сами приходят к Ною (Troubles; #680). Откатывается вместе с миром.

const KEY: String = "troubles"
const NOWHERE: Array[int] = [-1, -1]

## Беда, которая идёт сейчас: её код ("" — никакая), люди {роль: код}, шаг сценария.
var id: String = ""
var cast: Dictionary = {}
var node: String = ""
## Когда кончается шаг сценария (шаг мира).
var until: int = -1
## Место, у которого Ною велено стоять.
var spot: Array[int] = NOWHERE.duplicate()
## Где тот, кто ищет, в последний раз знал о Ное; место, где Ной спит, уже проверено.
var last: Array[int] = NOWHERE.duplicate()
var bed: bool = false
## Ной слышал, в чём дело; видел, что идут к нему; пострадал.
var heard: bool = false
var seen: bool = false
var hurt: bool = false
## Что ещё знает или взял: saw — видел сам, got — забрал краденое.
var marks: Array[String] = []
## Следующая беда: код и шаг, когда начнётся.
var next_id: String = ""
var next_at: int = -1
## О ней друг уже предупредил.
var warned: bool = false
## Раньше этого шага новая не придёт.
var free: int = 0
## Код -> сколько раз приходила; код -> сколько раз некому было начать.
var times: Dictionary = {}
var missed: Dictionary = {}
## Вернутся ещё раз: [{at, id, cast}].
var again: Array[Dictionary] = []


static func of() -> TroublesState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


## Беда кончилась: что было — в times и again.
func clear_now() -> void:
	id = ""
	cast = {}
	node = ""
	until = -1
	spot = NOWHERE.duplicate()
	last = NOWHERE.duplicate()
	bed = false
	heard = false
	seen = false
	hurt = false
	marks = []


func snapshot_into(out: Dictionary) -> void:
	if id == "" and next_id == "" and free == 0 and times.is_empty():
		return  # беды не включены или ещё не приходили: снимки прежние
	out[KEY] = {"id": id, "cast": cast.duplicate(), "node": node, "until": until, "spot": spot.duplicate(),
			"last": last.duplicate(), "bed": bed, "heard": heard, "seen": seen, "hurt": hurt, "marks": marks.duplicate(),
			"next_id": next_id, "next_at": next_at, "warned": warned, "free": free, "times": times.duplicate(),
			"missed": missed.duplicate(), "again": again.duplicate(true)}


func restore_from(s: Dictionary) -> void:
	var t: Dictionary = s.get(KEY, {})
	id = str(t.get("id", ""))
	cast = StatePart.str_values(t.get("cast", {}))
	node = str(t.get("node", ""))
	until = int(t.get("until", -1))
	spot = _cell(t.get("spot", NOWHERE))
	last = _cell(t.get("last", NOWHERE))
	bed = bool(t.get("bed", false))
	heard = bool(t.get("heard", false))
	seen = bool(t.get("seen", false))
	hurt = bool(t.get("hurt", false))
	marks.assign(t.get("marks", []))
	next_id = str(t.get("next_id", ""))
	next_at = int(t.get("next_at", -1))
	warned = bool(t.get("warned", false))
	free = int(t.get("free", 0))
	times = StatePart.int_values(t.get("times", {}))
	missed = StatePart.int_values(t.get("missed", {}))
	again = []
	for a: Dictionary in t.get("again", []):
		again.append({"at": int(a["at"]), "id": str(a["id"]), "cast": StatePart.str_values(a["cast"])})


static func _cell(v: Array) -> Array[int]:
	return [int(v[0]), int(v[1])]
