class_name Foresight
extends RefCounted
## «Сейчас скажет»: после возврата Ной узнаёт реплику, которую уже слышал в прошлой жизни, за миг до того,
## как она прозвучит (#561). Дар виден сам, даже если игрок ни к кому не подошёл. Не чаще раза в REST_MINUTES.
## Только показ (мысль вида foreknown): мир и голову не меняет.

## За сколько игровых минут до реплики приходит мысль: успеть прочесть, пока не сказали.
const AHEAD_MINUTES: int = 5
## Столько игровых минут Ной потом ничего не предугадывает: чаще — уже не чудо, а шум.
const REST_MINUTES: int = 180
static var _life: int = -1
static var _last: int = 0


static func reset() -> void:
	_life = -1


## Раз в игровую минуту.
static func on_minute(s: int) -> void:
	if Head.life < 2 or (Head.total_lives == _life and s < _last + REST_MINUTES * Clock.STEPS_PER_MINUTE) \
			or RunState.building or RunState.simulating or World.silent() \
			or Replay.active or Body.asleep() or not WorldState.combat.is_empty() or Dialogues.is_open():
		return
	for at: int in range(s + 1, s + AHEAD_MINUTES * Clock.STEPS_PER_MINUTE + 1):
		for id: Variant in Timeline.by_step.get(at, []):
			var text: String = _known(Timeline.events[str(id)])
			if text != "":
				_life = Head.total_lives
				_last = s
				Head.noah_thought.emit("foreknown", text)
				return


## Слова мысли, если событие вот-вот скажет Ною слышанное; иначе пусто.
static func _known(e: Dictionary) -> String:
	var lines: Array = e["lines"]
	if lines.is_empty() or not Rules.check(e["if"]):
		return ""
	var line: Dictionary = lines[0]
	var who: String = str(line["who"])
	var parts: PackedStringArray = str(line["text"]).split("|")
	if (Head.fragments.get(str(line["id"]), []) as Array).size() < parts.size() or not _in_earshot(who):
		return ""
	return Thoughts.foreknown_text(ArcData.npc_name(who), Relations.say(parts[0]))


static func _in_earshot(who: String) -> bool:
	var hears: int = Perception.HEAR_FULL + (Perception.HEAR_BONUS_EAVESDROP if Perception.listening() else 0)
	return who != "noah" and str(WorldState.npcs[who]["out"]) == "" and WorldState.npc_state(who, "awake") != 0 \
			and Grid.metres(WorldState.person_cell(who), WorldState.noah_cell()) <= hears


## Скажут ли что-нибудь рядом с Ноем в ближайшие AHEAD_MINUTES + 2 (возврат: свои слова уже есть, #522).
static func someone_speaks_soon(s: int) -> bool:
	for at: int in range(s + 1, s + (AHEAD_MINUTES + 2) * Clock.STEPS_PER_MINUTE + 1):
		for id: Variant in Timeline.by_step.get(at, []):
			var e: Dictionary = Timeline.events[str(id)]
			if not (e["lines"] as Array).is_empty() and Rules.check(e["if"]) and _in_earshot(str(e["lines"][0]["who"])):
				return true
	return false
