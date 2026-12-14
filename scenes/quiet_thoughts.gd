class_name QuietThoughts
extends RefCounted
## Только показ. Сравниваем соседние состояния на видимых шагах, не меняя мир и голову.
## При загрузке и возврате заново запоминаем состояние, не объявляя его изменением.

var _hungry: bool
var _tired: int
var _poison: int
var _half_at: int
var _open: Dictionary = {}
var _stage: int
var _scars: Array[String] = []


func reset() -> void:
	_hungry = Body.hungry()
	_tired = Body.tiredness()
	_poison = WorldState.noah_poison
	# У старых сохранений середина неизвестна. Уже прошедшую не объявляем заново.
	_half_at = WorldState.poison_half_step if WorldState.poison_half_step > WorldState.step else 0
	_open = _open_leads()
	_stage = Development.stage_index()
	_scars = Head.scars.duplicate()


func update() -> void:
	var hungry: bool = Body.hungry()
	if hungry and not _hungry and not Thoughts.has_kind("hunger"):
		_body("hunger")
	_hungry = hungry
	var tired: int = Body.tiredness()
	if tired > _tired:
		_body("collapsing" if tired == Body.COLLAPSING else "sleepy")
	_tired = tired
	var deadline: int = WorldState.noah_poison
	if deadline != _poison:
		if deadline > 0 and _poison == 0:
			_body("poison")
		_half_at = WorldState.poison_half_step
		_poison = deadline
	if _half_at > 0 and WorldState.step >= _half_at and WorldState.step < deadline:
		_half_at = 0
		_body("poison_half")
	var now: Dictionary = _open_leads()
	for id: String in _open:
		if not now.has(id):
			Thoughts.push("lead_closed", str(_open[id]))
	for id: String in now:
		if not _open.has(id):
			Thoughts.push("lead_open", str(now[id]))
	_open = now


func _body(kind: String) -> void:
	Thoughts.push(kind, Thoughts.body_text(kind))


## open_leads() сама обновляет Head. Для показа читаем уже отмеченные зацепки.
func _open_leads() -> Dictionary:
	var result: Dictionary = {}
	for lead: Dictionary in Knowledge.leads:
		var id: String = str(lead["id"])
		if Head.lead_order.has(id) and not Rules.check(lead["closes"]):
			result[id] = lead["text"]
	return result


## Возврат и одна самая важная мысль показываются вместе. Если карт нет,
## оставляем и слова о смерти, иначе они уже были над картами.
func after_return(candidates: Array[Dictionary], words: String, cards: bool) -> void:
	var freshest: String = ""
	for id: String in _open:
		if freshest.is_empty() or int(Head.lead_order[id]) > int(Head.lead_order[freshest]):
			freshest = id
	var line: String = words.get_slice("\n", words.count("\n")) if cards else words
	var choices: Array[Dictionary] = candidates.duplicate(true)
	if not freshest.is_empty():
		choices.append({"kind": "lead_open", "text": _open[freshest]})
	for choice: Dictionary in choices:
		if not line.is_empty():
			choice["text"] = line + "\n" + str(choice["text"])
	choices.append({"kind": "return", "text": line})
	Thoughts.after_return(choices)


## Вызывается до reset(), пока можно сравнить состояние до и после смерти.
func card_changes() -> String:
	var parts: Array[String] = []
	if Development.stage_index() != _stage:
		parts.append("Стадия — " + str(Development.stage()["label"]))
	for scar: Dictionary in Development.scar_list():
		if not _scars.has(str(scar["id"])):
			parts.append("Шрам — " + str(scar["name"]))
	return "  ·  ".join(parts)
