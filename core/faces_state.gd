class_name FacesState
extends StatePart
## Часть мира Лиц (Relations, Roles, Designs; #125–#127). Откатывается вместе с миром.

const KEY: String = "faces"

## Отношения (#125, Relations): кто -> {к кому (noah или человек) -> {trust, fear}}, только изменённые.
var rel: Dictionary = {}
## Что человек видел за Ноем в этой жизни (#125): кто -> [поступок].
var knows_noah: Dictionary = {}
## Кражи, за которые ещё не наказали (#612, Thefts): [{item, knows: [кто]}] по порядку краж.
var thefts: Array[Dictionary] = []
## Молва (#125): сколько минут пара «a|b» пробыла вместе, пока одному есть что рассказать.
var talk: Dictionary = {}
## Доносы этой жизни (#125, шаг 3): кто -> поступок, за которым идёт, или «done».
var reports: Dictionary = {}
## Носители ролей, изменённые в этой жизни (#126): роль -> код ("" — пуста).
var role_holders: Dictionary = {}
## Смута (#126, шаг 2): роль -> шаг, когда кончится.
var unrest: Dictionary = {}
## Нити замыслов (#127): кто -> {stage, branch}.
var plans: Dictionary = {}


## Часть Лиц в мире сейчас.
static func of() -> FacesState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not rel.is_empty():
		out["rel"] = rel.duplicate(true)
	if not knows_noah.is_empty():
		out["knows_noah"] = knows_noah.duplicate(true)
	if not thefts.is_empty():
		out["thefts"] = thefts.duplicate(true)
	if not talk.is_empty():
		out["talk"] = talk.duplicate()
	if not reports.is_empty():
		out["reports"] = reports.duplicate()
	if not role_holders.is_empty():
		out["role_holders"] = role_holders.duplicate()
	if not unrest.is_empty():
		out["unrest"] = unrest.duplicate()
	if not plans.is_empty():
		out["plans"] = plans.duplicate(true)


func restore_from(s: Dictionary) -> void:
	rel = {}
	var src_rel: Dictionary = s.get("rel", {})
	for who: Variant in src_rel:
		var mine: Dictionary = {}
		for other: Variant in src_rel[who]:
			mine[str(other)] = int_values(src_rel[who][other])
		rel[str(who)] = mine
	knows_noah = {}
	var src_kn: Dictionary = s.get("knows_noah", {})
	for who: Variant in src_kn:
		var acts: Array = []
		for a: Variant in src_kn[who]:
			acts.append(str(a))
		knows_noah[str(who)] = acts
	thefts = []
	for t: Variant in s.get("thefts", []):
		var who_knows: Array[String] = []
		for who: Variant in (t as Dictionary)["knows"]:
			who_knows.append(str(who))
		thefts.append({"item": str((t as Dictionary)["item"]), "knows": who_knows})
	talk = int_values(s.get("talk", {}))
	reports = str_values(s.get("reports", {}))
	role_holders = str_values(s.get("role_holders", {}))
	unrest = int_values(s.get("unrest", {}))
	plans = {}
	var src_plans: Dictionary = s.get("plans", {})
	for who: Variant in src_plans:
		var pv: Dictionary = src_plans[who]
		plans[str(who)] = {"stage": str(pv.get("stage", "")), "branch": str(pv.get("branch", "main"))}
