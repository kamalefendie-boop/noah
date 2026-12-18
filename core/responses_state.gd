class_name ResponsesState
extends StatePart
## Часть мира Отклика (Responses, WorldTraces, Rescues; #123). Откатывается вместе с миром.

const KEY: String = "responses"

## Изменения этой жизни: [{step, type, participants, response, speaker}] (типы — StateSchema.CHANGE_TYPES).
var changes: Array[Dictionary] = []
## Шаги ответов с ограничением частоты: ответ -> шаг.
var response_steps: Dictionary = {}
## Отложенные ответы (after, #123): [{at, response, type, participants, speaker}] по порядку постановки.
var responses_later: Array[Dictionary] = []


## Часть Отклика в мире сейчас.
static func of() -> ResponsesState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not changes.is_empty():
		out["changes"] = changes.duplicate(true)
	if not response_steps.is_empty():
		out["response_steps"] = response_steps.duplicate()
	if not responses_later.is_empty():
		out["responses_later"] = responses_later.duplicate(true)


func restore_from(s: Dictionary) -> void:
	changes.clear()
	if s.get("changes") is Array:
		for entry: Variant in s.changes:
			if entry is Dictionary and entry.get("type") in StateSchema.CHANGE_TYPES and entry.get("participants") is Dictionary:
				changes.append({"step": int(entry.get("step", 0)), "type": entry.type,
						"participants": entry.participants.duplicate(true), "response": str(entry.get("response", "")),
						"speaker": str(entry.get("speaker", ""))})
	response_steps = int_values(s.get("response_steps", {}))
	responses_later.clear()
	if s.get("responses_later") is Array:
		for entry: Variant in s.responses_later:
			if entry is Dictionary and entry.get("participants") is Dictionary:
				responses_later.append({"at": int(entry.get("at", 0)), "response": str(entry.get("response", "")),
						"type": str(entry.get("type", "")), "participants": str_values(entry.participants),
						"speaker": str(entry.get("speaker", ""))})
