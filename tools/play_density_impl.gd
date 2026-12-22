extends RefCounted
## Тело tools/play_density.gd — загружается, когда автозагрузки уже есть.

## Минут рядом с человеком, прежде чем искать другого, и минут, пока к тому же не возвращаются.
const STAY: int = 25
const AGAIN: int = 120
const DAY_SECONDS: float = 18.0 * 60.0
const SAVE: String = "user://density_save.json"
const GIFT: String = "user://density_gift.json"
const SEEDS: Array[int] = [1, 2, 3]

static var _marks: Array[Dictionary] = []
static var _text: bool = false
static var _said: Dictionary = {}


static func run(text: bool) -> bool:
	_text = text
	if ArcData.dir() == str(ArcData.TEST_ARC["dir"]):
		return true  # заглушки тестов — не игра
	print("Арка %s" % ArcData.dir())
	Perception.overheard.connect(_on_heard)
	Head.noah_thought.connect(_on_thought)
	Knowledge.fact_learned.connect(_on_fact)
	for player_seed: int in SEEDS:
		_play(player_seed)
	Perception.overheard.disconnect(_on_heard)
	Head.noah_thought.disconnect(_on_thought)
	Knowledge.fact_learned.disconnect(_on_fact)
	return true


static func _on_heard(who: String, text: String) -> void:
	_mark("слышит", "%s: %s" % [who, text])


static func _on_thought(kind: String, text: String) -> void:
	if kind == "event" or kind == "met_dead":
		_mark("думает", text)


static func _on_fact(id: String) -> void:
	_mark("узнаёт", id)


static func _mark(kind: String, text: String) -> void:
	_marks.append({"step": WorldState.step, "kind": kind})
	if _text:
		print("    %s  %s  %s" % [Clock.format_step(WorldState.step), kind, text])


static func _play(player_seed: int) -> void:
	LoopManager.reset(SAVE)
	Outcomes.reset(GIFT)
	LoopManager.new_game(player_seed, true)
	_marks = []
	var from: int = WorldState.step
	var seen: Dictionary = {}
	var talked: Dictionary = {}
	_said = {}
	var target: String = ""
	var until: int = 0
	var last: int = from
	var shift: int = player_seed * 7
	while WorldState.arc_outcome == "" and WorldState.step < from + 3 * Clock.STEPS_PER_DAY and Head.deaths.is_empty():
		var s: int = WorldState.step
		last = s
		if not WorldState.combat.is_empty():
			print("    бой %s — дальше не играет" % Clock.format_step(s))
			break
		if Dialogues.is_open():
			_answer()
		elif Catches.offer_open():
			var bribes: Array[Dictionary] = Catches.options()
			if not bribes.is_empty():
				World.submit("bribe:" + str(bribes[bribes.size() - 1]["id"]))
		elif s % Clock.STEPS_PER_MINUTE == 0 and not Body.asleep():
			var minute: int = s / Clock.STEPS_PER_MINUTE
			var e: Dictionary = Errands.current()
			if not e.is_empty() and str(WorldState.errand.get("status", "")) != "done":
				target = ""
				var spots: Array = Schedules.spots.get(e["target"], [])
				if minute % 5 == 0 and not spots.is_empty() and not Rules.in_zone(WorldState.noah_cell(), str(e["target"])):
					_go(spots[0])
			else:
				if target == "" or minute >= until or str(WorldState.npcs[target].out) != "" \
						or Perception.access_at(WorldState.person_cell(target)) != "allowed":
					target = _pick(seen, minute, shift)
					until = minute + STAY
					if target != "":
						seen[target] = minute
				var talk: String = "talk:" + target
				if target != "" and not talked.has(target) and _can_talk(talk):
					talked[target] = true
					World.submit(talk)
				elif target != "" and minute % 5 == 0 and Grid.metres(WorldState.person_cell(target), WorldState.noah_cell()) > 3:
					_go(WorldState.person_cell(target))
		World.step()
	_report(player_seed, from, last)


static func _can_talk(id: String) -> bool:
	for t: Dictionary in Dialogues.available():
		if str(t["id"]) == id:
			return true
	return false


## Отвечает по порядку тем, чего ещё не говорил: спрашивает обо всём безобидном и уходит.
static func _answer() -> void:
	var says: Array[Dictionary] = Dialogues.options()
	for o: Dictionary in says:
		if not _said.has(str(o["id"])) and not bool(o.get("risky", false)) and not str(o["id"]).begins_with("gossip."):
			_said[str(o["id"])] = true
			_mark("говорит", str(o["id"]))
			World.submit("say:" + str(o["id"]))
			return
	if not says.is_empty():
		World.submit("say:" + str(says[says.size() - 1]["id"]))


## Ближайший человек, к которому давно не подходили (не спит, не в запретном месте, не в лесу ночью).
static func _pick(seen: Dictionary, minute: int, shift: int) -> String:
	var best: String = ""
	var best_d: int = 1 << 30
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if str(n["out"]) != "" or str(n["activity"]) == "sleep" or minute - int(seen.get(code, -AGAIN)) < AGAIN:
			continue
		var cell: Vector2i = WorldState.person_cell(code)
		if Perception.access_at(cell) != "allowed":
			continue
		var d: int = Grid.metres(cell, WorldState.noah_cell()) + (code.hash() + shift) % 9
		if d < best_d:
			best_d = d
			best = code
	return best


static func _go(cell: Vector2i) -> void:
	World.submit("move:%d,%d" % [cell.x, cell.y])


static func _report(player_seed: int, from: int, last: int) -> void:
	var by_day: Dictionary = {}
	var prev: int = from
	for m: Dictionary in _marks:
		var day: int = int(m["step"]) / Clock.STEPS_PER_DAY + 1
		if not by_day.has(day):
			by_day[day] = {"слышит": 0, "думает": 0, "узнаёт": 0, "говорит": 0, "gap": 0, "at": 0}
		by_day[day][m["kind"]] += 1
		if int(m["step"]) - prev > int(by_day[day]["gap"]):
			by_day[day]["gap"] = int(m["step"]) - prev
			by_day[day]["at"] = prev
		prev = int(m["step"])
	var played: float = float(last - from) / Clock.STEPS_PER_DAY * 18.0
	print("  игрок %d: %.0f мин игры, до %s" % [player_seed, played, Clock.format_step(last)])
	for day: Variant in by_day:
		var d: Dictionary = by_day[day]
		print("    день %d: слышит %d, думает %d, узнаёт %d, отвечает %d; пусто не дольше %.0f с (с %s)" % [day, d["слышит"], d["думает"], d["узнаёт"], d["говорит"],
				float(d["gap"]) / Clock.STEPS_PER_DAY * DAY_SECONDS, Clock.format_step(int(d["at"]))])
