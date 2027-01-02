extends RefCounted
## Тело tools/newcomer.gd — загружается, когда автозагрузки уже есть.

const SAVE: String = "user://newcomer_save.json"
const GIFT: String = "user://newcomer_gift.json"
const KINDS: Array[String] = ["слушается", "у подстилки", "бродит", "любопытный"]
const SEEDS: Array[int] = [1, 2, 3]
const DAYS: float = 2.5
const DAY_SECONDS: float = 18.0 * 60.0
## Не чаще раза в столько минут решает, куда идти.
const THINK: int = 5
## Сколько минут стоит рядом с человеком и сколько потом к нему не возвращается.
const STAY: int = 25
const AGAIN: int = 120

static var _heard: Array[int] = []
static var _fired: Dictionary = {}
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
static var _seen: Dictionary = {}
static var _target: String = ""
static var _until: int = 0


static func run(text: bool, only: String) -> bool:
	if ArcData.dir() == str(ArcData.TEST_ARC["dir"]) or only != "" and ArcData.arc_id() != only:
		return true  # заглушки тестов — не игра
	print("Арка %s" % ArcData.dir())
	Perception.overheard.connect(_on_heard)
	Head.noah_thought.connect(_on_thought)
	Timeline.fired.connect(_on_fired)
	for kind: String in KINDS:
		for player_seed: int in SEEDS:
			_play(kind, player_seed, text)
	Perception.overheard.disconnect(_on_heard)
	Head.noah_thought.disconnect(_on_thought)
	Timeline.fired.disconnect(_on_fired)
	return true


static func _on_heard(_who: String, _text: String) -> void:
	_heard.append(WorldState.step)


static func _on_thought(kind: String, _text: String) -> void:
	if kind == "event" or kind == "met_dead":
		_heard.append(WorldState.step)


static func _on_fired(id: String, _label: String) -> void:
	_fired[id] = WorldState.step


static func _play(kind: String, player_seed: int, text: bool) -> void:
	LoopManager.reset(SAVE)
	Outcomes.reset(GIFT)
	LoopManager.new_game(player_seed, true)
	_heard = []
	_fired = {}
	_seen = {}
	_target = ""
	_until = 0
	_rng.seed = player_seed
	var from: int = WorldState.step
	var last: int = from
	var told: Array[String] = []
	var said: Dictionary = {}
	while WorldState.arc_outcome == "" and WorldState.step < from + int(DAYS * Clock.STEPS_PER_DAY) \
			and Head.deaths.is_empty() and WorldState.combat.is_empty():
		last = WorldState.step
		for words: String in Orders.open_texts():
			if not told.has(words):
				told.append(words)
		if Dialogues.is_open():
			_answer(said)
		elif Catches.offer_open():
			var bribes: Array[Dictionary] = Catches.options()
			if not bribes.is_empty():
				World.submit("bribe:" + str(bribes[-1]["id"]))
		elif last % (THINK * Clock.STEPS_PER_MINUTE) == 0 and not Body.asleep() and WorldState.busy_action == "":
			_choose(kind, last / Clock.STEPS_PER_MINUTE, player_seed)
		World.step()
	_report("%s %d" % [kind, player_seed], from, last, told.size(), text)


static func _answer(said: Dictionary) -> void:
	var says: Array[Dictionary] = Dialogues.options()
	for o: Dictionary in says:
		if not said.has(str(o["id"])) and not bool(o.get("risky", false)):
			said[str(o["id"])] = true
			World.submit("say:" + str(o["id"]))
			return
	if not says.is_empty():
		World.submit("say:" + str(says[-1]["id"]))


## Что делает сейчас. Бродяга занят собой, но на зов идёт: окликнули — подойти проще, чем сбежать.
static func _choose(kind: String, minute: int, player_seed: int) -> void:
	var e: Dictionary = Errands.current()
	if Orders.caller() != "":
		_go(WorldState.person_cell(Orders.caller()))
	elif Orders.place_zone() != "":
		if not _work_at(Orders.place_zone()):
			_go(Schedules.spots[Orders.place_zone()][0])
	elif kind != "бродит" and not e.is_empty() and str(WorldState.errand.get("status", "")) == "active":
		if not Rules.in_zone(WorldState.noah_cell(), str(e["target"])):
			_go(Schedules.spots[str(e["target"])][0])
	elif kind == "слушается" or kind == "у подстилки":
		_wait_or_sleep(kind)
	elif kind == "бродит":
		if minute % 15 == 0:
			_go(WorldState.noah_cell() + Vector2i(_rng.randi_range(-12, 12), _rng.randi_range(-12, 12)))
	else:
		_visit(minute, player_seed)


## Стоит где стоял; кто держится кухни — к ночи ложится.
static func _wait_or_sleep(kind: String) -> void:
	if kind == "слушается":
		return
	var bed: Vector2i = Hunts._bed_spot("yon")
	if Grid.metres(WorldState.noah_cell(), bed) > 3:
		_go(bed)
	elif not Clock.is_daylight(WorldState.step) and int(Clock.step_to_time(WorldState.step)["hour"]) >= 21:
		Body.lie_down()


## Дело приказа на месте: первая кнопка, которой раньше не было.
static func _work_at(zone: String) -> bool:
	if not Rules.in_zone(WorldState.noah_cell(), zone):
		return false
	for a: Dictionary in Actions.available():
		if not str(a["id"]).begins_with("b:"):
			World.submit("action:" + str(a["id"]))
			return true
	return true


static func _visit(minute: int, player_seed: int) -> void:
	if _target == "" or minute >= _until:
		var best: int = 1 << 30
		_target = ""
		for code: String in ArcData.npc_codes():
			var n: Dictionary = WorldState.npcs[code]
			if str(n["out"]) != "" or str(n["activity"]) == "sleep" or minute - int(_seen.get(code, -AGAIN)) < AGAIN \
					or Perception.access_at(WorldState.person_cell(code)) != "allowed":
				continue
			var d: int = Grid.metres(WorldState.person_cell(code), WorldState.noah_cell()) + (code.hash() + player_seed * 7) % 9
			if d < best:
				best = d
				_target = code
		_until = minute + STAY
		if _target != "":
			_seen[_target] = minute
	if _target != "" and Grid.metres(WorldState.person_cell(_target), WorldState.noah_cell()) > 3:
		_go(WorldState.person_cell(_target))


static func _go(cell: Vector2i) -> void:
	World.submit("move:%d,%d" % [cell.x, cell.y])


static func _report(who: String, from: int, last: int, told: int, text: bool) -> void:
	var got: int = 0
	var missed: Array[String] = []
	for id: String in _fired:
		var lines: Array = (Timeline.events.get(id, {}) as Dictionary).get("lines", [])
		if lines.is_empty() or int(_fired[id]) < from:
			continue
		var heard: bool = false
		for l: Dictionary in lines:
			heard = heard or Head.fragments.has(str(l["id"]))
		if heard:
			got += 1
		else:
			missed.append("%s %s" % [Clock.format_step(_fired[id]), id])
	var quiet: int = 0
	var at: int = from
	var prev: int = from
	for s: int in _heard + ([last] as Array[int]):
		if s - prev > quiet:
			quiet = s - prev
			at = prev
		prev = s
	var end: String = "не умер"
	if not Head.deaths.is_empty():
		end = "умер"
	elif not WorldState.combat.is_empty():
		end = "бой"
	print("  %s: %s на %.1f мин (%s), приказов %d, услышал %d, пропустил %d, тишина до %.0f с (с %s)" % [who, end,
			float(last - from) / Clock.STEPS_PER_DAY * 18.0, Clock.format_step(last), told, got, missed.size(),
			float(quiet) / Clock.STEPS_PER_DAY * DAY_SECONDS, Clock.format_step(at)])
	if text:
		print("      пропустил: ", ", ".join(missed))
