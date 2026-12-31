class_name GoblinLines
extends RefCounted
## Реплики в паузах показа боя. Один ответ на всю группу, без очереди старых реплик.
## Состояние только у звука. В расчёт боя и генераторы мира не вмешивается.

var _gap: float = 0.0
var _wait: float = 0.0
var _reply: String = ""
var _speaker: String = ""
var _history: Array[String] = []


func reset() -> void:
	_gap = 0.0
	cancel_reply()


func cancel_reply() -> void:
	_reply = ""
	_speaker = ""


## Слушаем слово в момент показа, в том числе отложенного. Ответ может устареть за время анимации.
func heard(who: String, word: String, config: Dictionary) -> void:
	if word == "" or who == "" or config.is_empty() or _gap > 0.0 or Sfx.hidden() or World.skipping:
		return
	var c: Dictionary = WorldState.combat
	if not c.has_all(["phase", "units", "ended", "noah"]) or not Combat.active(c, Combat.NOAH) or CombatDodge.is_asking():
		return
	var reply: String
	var speaker: String = who
	if who == Combat.NOAH:
		reply = str(config.noah.get(word, ""))
		if word.begins_with("+") and word.substr(1).is_valid_int():
			reply = "knife_lost"
		if reply == "":
			return
		speaker = ""
		var ids: Array = c.units.keys()
		ids.sort()
		for id: String in ids:
			if can_speak(id) and Combat.sees(c, id, Combat.NOAH) and _fits(c, id, reply):
				speaker = id
				break
	elif can_speak(who):
		reply = str(config.foe.get(word, ""))
	if speaker != "" and reply != "":
		_reply = reply
		_speaker = speaker
		_wait = float(config.delay)


static func can_speak(who: String) -> bool:
	var c: Dictionary = WorldState.combat
	return c.has("phase") and c.units.has(who) and c.units[who].get("kind", "") == "goblin" \
			and Combat.unit_side(c, who) != Combat.OURS and Combat.active(c, who) \
			and Combat.noah_sees(who) and Sfx.fighter_visible(who)


static func _fits(c: Dictionary, who: String, reply: String) -> bool:
	if reply == "knife_lost":
		# Вор претендовал на нож с земли, который только что забрал Ной.
		return Combat.has_trait(c, who, "thief") and _near(c, who)
	return true


static func _near(c: Dictionary, who: String) -> bool:
	return Rules.dist(Combat.pos(c, who), Combat.pos(c, Combat.NOAH)) <= CombatGrid.cells(1, c)


## Возвращает true, если обычный голос врага в этот раз следует пропустить.
func advance(delta: float, config: Dictionary) -> bool:
	_gap = maxf(0.0, _gap - delta)
	if CombatDodge.is_asking():
		_reply = ""
		return true
	if _reply == "":
		return false
	_wait -= delta
	if _wait > 0.0:
		return true
	var line: String = _reply
	_reply = ""
	if can_speak(_speaker) and _fits(WorldState.combat, _speaker, line):
		_say(_speaker, line, config)
	return true


func _say(who: String, line: String, config: Dictionary) -> bool:
	if not Sfx.goblin_voice(who, "goblin_" + line, true):
		return false
	_gap = float(config.taunt_gap if line in config.taunts else config.gap)
	_history.erase(line)
	_history.append(line)
	return true


func idle(who: String, config: Dictionary) -> bool:
	if config.is_empty() or _gap > 0.0 or not can_speak(who) or CombatDodge.is_asking():
		return false
	var choices: Array[String] = options(WorldState.combat, who)
	# Из уместных фраз выбираем ту, которая дольше всего не звучала.
	var line: String = choices[0]
	for choice: String in choices:
		if _history.find(choice) < _history.find(line):
			line = choice
	return _say(who, line, config)


static func options(c: Dictionary, who: String) -> Array[String]:
	var u: Dictionary = c.units[who]
	if Combat.down(c, who):
		return ["panic"]
	var mates: int = 0
	var opponents: int = 1  # Ной
	var behind: bool = false
	var shield: bool = false
	var flank: bool = false
	var noah: Vector2i = Combat.pos(c, Combat.NOAH)
	for id: String in c.units:
		if id == who or not Combat.active(c, id) or not Sfx.fighter_visible(id) \
				or not Combat.noah_sees(id) or not Combat.sees(c, who, id):
			continue
		if Combat.unit_side(c, who) != Combat.unit_side(c, id):
			opponents += 1
			var def: Dictionary = PersonFigure.unit_definition(str(c.id), id)
			if PersonFigure.unit_model(c.units[id], def) == "knight":
				shield = true
		elif can_speak(id) and not Combat.down(c, id):
			mates += 1
			var at: Vector2i = Combat.pos(c, id)
			if Combat.side_of(at, Combat.unit_dir(c, id), noah) == "back":
				behind = true
			if Combat.side_of(noah, WorldState.noah_dir, at) != "front":
				flank = true
	if u.plan.get("way", "") == "flee":
		if opponents > mates + 1:
			return ["outnumbered", "flee"]
		return ["flee"]
	if not Combat.sees(c, who, Combat.NOAH):
		var search: Array[String] = ["hide", "stink", "quiet", "scent"]
		if mates > 0:
			search.append("hush")
		return search
	var lines: Array[String] = []
	if mates > 0:
		if behind:
			lines.append("behind")
		if shield:
			lines.append("shield")
		if flank:
			lines.append("flank")
		if int(WorldState.items.get("knives", 0)) > 0:
			lines.append("blade")
		lines.append_array(["here", "rush", "swarm", "all_in"])
		if _near(c, who):
			lines.append("ankles")
	lines.append_array(["meat", "mine", "next", "shake", "boots"])
	if _near(c, who):
		lines.append("caught")
	return lines
