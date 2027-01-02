class_name Tuning
extends RefCounted
## Числа подгонки мира вне боя — data/tuning.json (аудит В5, #113): общие для всех арок, без запасных
## значений в коде — нет числа, ошибка загрузки. Ставит их в те модули, которые ими пользуются (они
## там — static var). Бой — Combat.load_tuning (data/combat.json); свет и шум — senses.json арки.

const FILE: String = "res://data/tuning.json"


static func load_arc(errors: Array[String]) -> void:
	var d: Dictionary = ArcData.load_json(FILE)
	Rules.NEAR_CELLS = _i(d, "near_cells", errors)
	Actions.FOLLOW_DISTANCE = _i(d, "follow_distance", errors)
	Actions.FOLLOW_PICK = _i(d, "follow_pick", errors)
	Actions.STONE_RANGE = _i(d, "stone_range", errors)
	Actions.STONE_NOISE = _i(d, "stone_noise", errors)
	Actions.STONE_CONE = _i(d, "stone_cone", errors)
	Actions.STONE_TURN = _i(d, "stone_turn", errors)
	if Actions.STONE_CONE <= 0 or Actions.STONE_CONE > 180 or Actions.STONE_TURN < 0 or Actions.STONE_TURN > 90:
		errors.append("tuning.json: stone_cone — от 1 до 180 градусов, stone_turn — от 0 до 90")
	Schedules.SEARCH_TURN_STEPS = _i(d, "search_turn_steps", errors)
	Catches.COLLECT_MINUTES = _i(d, "collect_minutes", errors)
	Hunts.MINUTES = _i(d, "hunt_minutes", errors)
	Hunts.CALL_MINUTES = _i(d, "hunt_call_minutes", errors)
	Dialogues.LIE_EXPOSE_MINUTES = _i(d, "lie_expose_minutes", errors)
	Perception.HEAR_FULL = _i(d, "hear_full", errors)
	Perception.HEAR_FRAGMENT = _i(d, "hear_fragment", errors)
	Perception.HEAR_BONUS_EAVESDROP = _i(d, "hear_bonus_eavesdrop", errors)
	Perception.SHOUT = _i(d, "shout", errors)
	Orders.CALL_MINUTES = _i(d, "order_call_minutes", errors)
	Perception.LOUD = _i(d, "loud", errors)
	Perception.JUMPY_NEAR = _i(d, "jumpy_near", errors)
	Perception.ALERT_MINUTES = _i(d, "alert_minutes", errors)
	Perception.INVESTIGATE_MINUTES = _i(d, "investigate_minutes", errors)
	CloseCalls.NEAR = _i(d, "threat_near", errors)
	CloseCalls.FAR = _i(d, "threat_far", errors)
	CloseCalls.CLEAR_MINUTES = _i(d, "threat_clear_minutes", errors)
	CloseCalls.HOLD_MINUTES = _i(d, "threat_hold_minutes", errors)
	CloseCalls.LEAD_MINUTES = _i(d, "threat_lead_minutes", errors)
	CloseCalls.LEFT_MINUTES = _i(d, "threat_left_minutes", errors)
	if CloseCalls.FAR < CloseCalls.NEAR:
		errors.append("tuning.json: threat_far не меньше threat_near")


static func _i(d: Dictionary, k: String, errors: Array[String]) -> int:
	var v: Variant = d.get(k)
	if not (v is int or v is float) or int(v) != v or int(v) <= 0:
		errors.append("tuning.json: %s — нужно целое больше нуля" % k)
		return 1
	return int(v)
