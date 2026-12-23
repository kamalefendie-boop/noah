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
var _outcast: bool
var _catches: Dictionary = {}
var _things: Array[String] = []


func reset() -> void:
	_hungry = Body.hungry()
	_tired = Body.tiredness()
	_poison = WorldState.noah_poison
	# У старых сохранений середина неизвестна. Уже прошедшую не объявляем заново.
	_half_at = WorldState.poison_half_step if WorldState.poison_half_step > WorldState.step else 0
	_open = _open_leads()
	_stage = Growth.stage_index()
	_scars = Head.scars.duplicate()
	_outcast = Catches.is_outcast()
	_catches = _catch_counts()
	_things = _carried()


func update() -> void:
	var hungry: bool = Body.hungry()
	if hungry and not _hungry and not Thoughts.has_kind("hunger"):
		_body("hunger")
	_hungry = hungry
	var tired: int = Body.tiredness()
	if tired > _tired:
		_body("collapsing" if tired == Body.COLLAPSING else "sleepy")
	_tired = tired
	if Body.asleep():
		Thoughts.drop("collapsing")
		Thoughts.drop("sleepy")
	var deadline: int = WorldState.noah_poison
	if deadline != _poison:
		if deadline > 0 and _poison == 0:
			_body("poison")
		_half_at = WorldState.poison_half_step
		_poison = deadline
	if _half_at > 0 and WorldState.step >= _half_at and WorldState.step < deadline:
		_half_at = 0
		_body("poison_half")
	_after_catch()
	var now: Dictionary = _open_leads()
	for id: String in _open:
		if not now.has(id):
			Thoughts.push("lead_closed", str(_open[id]))
	for id: String in now:
		if not _open.has(id):
			Thoughts.push("lead_open", str(now[id]))
	_open = now


## Поимка: что отобрали и чем кончится следующая. Без этих слов порка и петля приходили без предупреждения (#537).
func _after_catch() -> void:
	var counts: Dictionary = _catch_counts()
	var by: String = ""
	for who: String in counts:
		if int(counts[who]) > int(_catches.get(who, 0)):
			by = who
	var things: Array[String] = _carried()
	if by != "":
		var words: PackedStringArray = []
		var lost: Array[String] = _things.duplicate()
		for item: String in things:
			lost.erase(item)
		if not lost.is_empty():
			var names: PackedStringArray = []
			for item: String in lost:
				var item_name: String = ArcData.item_name(item).to_lower()
				if not names.has(item_name):
					names.append(item_name)
			words.append(Thoughts.catch_text("lost").replace("{things}", ", ".join(names)))
		if Catches.is_outcast() and not _outcast:
			words.append(Thoughts.catch_text("outcast"))
		elif str(Catches.standing_with(by)["next"]) == "flog":
			words.append(Thoughts.catch_text("flog").replace("{name}", ArcData.npc_name(by)))
		Thoughts.push("catch", " ".join(words))
	_catches = counts
	_things = things
	_outcast = Catches.is_outcast()


func _catch_counts() -> Dictionary:
	var out: Dictionary = {}
	for who: String in WorldState.npcs:
		out[who] = int(WorldState.npcs[who]["catches"])
	return out


func _carried() -> Array[String]:
	var out: Array[String] = []
	for i: int in int(WorldState.items["knives"]):
		out.append(Combat.KNIFE_ITEM)
	if str(WorldState.items["hands"]) != "":
		out.append(str(WorldState.items["hands"]))
	for item: Variant in WorldState.items["pockets"]:
		out.append(str(item))
	return out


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


## При возврате оставляем причину и важное предупреждение. Зацепки ждут в журнале. Если карт нет,
## оставляем и слова о смерти, иначе они уже были над картами.
func after_return(candidates: Array[Dictionary], words: String, cards: bool) -> void:
	var line: String = words.get_slice("\n", words.count("\n")) if cards else words
	var choices: Array[Dictionary] = candidates.duplicate(true)
	for choice: Dictionary in choices:
		if not line.is_empty():
			choice["text"] = line + "\n" + str(choice["text"])
	choices.append({"kind": "return", "text": line})
	Thoughts.after_return(choices)


## Вызывается до reset(), пока можно сравнить состояние до и после смерти.
func card_changes() -> String:
	var parts: Array[String] = []
	if Growth.stage_index() != _stage:
		parts.append("Стадия — " + str(Growth.stage()["label"]))
	for scar: Dictionary in Growth.scar_list():
		if not _scars.has(str(scar["id"])):
			parts.append("Шрам — " + str(scar["name"]))
	return "  ·  ".join(parts)
