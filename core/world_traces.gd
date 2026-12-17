class_name WorldTraces
extends RefCounted
## Следы в мире (Отклик, #123): «тип изменения → след», список общий для арок (data/traces.json).
## Следов нет в состоянии мира: они выводятся из журнала изменений (ResponsesState.of().changes), поэтому
## откатываются вместе с миром и одинаковы при том же вводе. Системы сюжет не видят: в списке
## только типы изменений, состояния предметов и места вида «лежанка», «клетка», «предмет».
##
## Поля следа: type (тип изменения), at — где лежит: cell (клетка изменения), bed (место сна
## человека who по распорядку), object (предмет окружения); label — подпись; необязательные:
## state — только для place_changed (новое состояние предмета), after_minutes — появится не сразу,
## for_minutes — сколько держится (нет — до конца жизни).

const DATA_PATH: String = "res://data/traces.json"
const PLACES: Array[String] = ["cell", "bed", "object"]
const FIELDS: Array[String] = ["type", "at", "label", "state", "after_minutes", "for_minutes"]

static var _rules: Array[Dictionary] = []
## Подмена списка в тестах (null — файл).
static var overlay: Variant = null


static func load_data(errors: Array[String]) -> void:
	_rules = []
	var d: Variant = overlay
	if d == null:
		d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
	if not d is Dictionary or not (d as Dictionary).get("traces") is Array:
		errors.append("traces.json: нужен список traces")
		return
	for raw: Variant in (d as Dictionary)["traces"]:
		var rule: Dictionary = _compile(raw, errors)
		if not rule.is_empty():
			_rules.append(rule)


static func _compile(raw: Variant, errors: Array[String]) -> Dictionary:
	if not raw is Dictionary:
		errors.append("traces.json: след должен быть объектом")
		return {}
	var r: Dictionary = raw
	var at: String = "traces.json (%s → %s)" % [r.get("type", "?"), r.get("label", "?")]
	for key: Variant in r:
		if not FIELDS.has(str(key)):
			errors.append("%s: неизвестное поле «%s»" % [at, key])
			return {}
	var type: String = str(r.get("type", ""))
	if not StateSchema.CHANGE_TYPES.has(type) or not PLACES.has(str(r.get("at", ""))):
		errors.append("%s: нужны type из типов изменений и at (%s)" % [at, "/".join(PLACES)])
		return {}
	if not r.get("label") is String or str(r["label"]).is_empty():
		errors.append("%s: нужна непустая подпись label" % at)
		return {}
	if r.has("state") and (type != "place_changed" or not r["state"] is String):
		errors.append("%s: state — строка и только у place_changed" % at)
		return {}
	var minutes: Array[int] = []
	for key: String in ["after_minutes", "for_minutes"]:
		var v: Variant = r.get(key, 0)
		if not (v is int or v is float) or int(v) != v or int(v) < 0 or (key == "for_minutes" and r.has(key) and int(v) == 0):
			errors.append("%s: %s — целое число минут (for_minutes больше нуля)" % [at, key])
			return {}
		minutes.append(int(v))
	return {"type": type, "at": str(r["at"]), "label": str(r["label"]), "state": str(r.get("state", "")),
			"after": minutes[0] * Clock.STEPS_PER_MINUTE, "for": minutes[1] * Clock.STEPS_PER_MINUTE}


## Следы на шаг мира: [{cell, label, type, step}] в порядке журнала, без повторов на одной клетке.
static func current() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for ch: Dictionary in ResponsesState.of().changes:
		for rule: Dictionary in _rules:
			if rule.type != ch["type"]:
				continue
			var p: Dictionary = ch["participants"]
			if rule.state != "" and str(p.get("state", "")) != rule.state:
				continue
			var from: int = int(ch["step"]) + int(rule.after)
			if WorldState.step < from or (int(rule["for"]) > 0 and WorldState.step >= from + int(rule["for"])):
				continue
			var cell: Vector2i = _place(str(rule.at), p)
			var key: String = "%d,%d:%s" % [cell.x, cell.y, rule.label]
			if cell.x < 0 or seen.has(key):
				continue
			seen[key] = true
			out.append({"cell": cell, "label": rule.label, "type": rule.type, "step": int(ch["step"])})
	return out


static func _place(at: String, p: Dictionary) -> Vector2i:
	match at:
		"cell":
			return Responses.cell_from(str(p.get("cell", "")))
		"bed":
			return bed_of(str(p.get("who", "")))
		"object":
			var id: String = str(p.get("object", ""))
			return Actions.object_cells.get(id, Vector2i(-1, -1))
	return Vector2i(-1, -1)


## Место сна человека — первая запись распорядка «sleep». Нет — (-1, -1).
static func bed_of(who: String) -> Vector2i:
	for e: Dictionary in Schedules.entries.get(who, []):
		if str(e.get("do", "")) == "sleep":
			return Schedules.target_cell(who, e)
	return Vector2i(-1, -1)
