class_name Hunts
extends RefCounted
## Донос — погоня, а не приговор (решение автора 24.12.2026, #620). Донос дошёл до главного — он посылает
## за Ноем ближайшего, кто ловит по всему лагерю; некого — идёт сам. Посланный идёт туда, где Ноя сейчас
## видят (за удар и убийство — сначала туда, где это было): пока его видит хоть кто-то, кроме друзей и тех, кто его боится, его найдут. Не видит никто —
## проверяет, где Ной спит, и живёт дальше по распорядку, но приказ помнит. Увидел сам — бежит за ним
## (погоня Perception), догнал — поимка: наказывает главный, по своей лесенке, как и прежде.
## За кражу можно откупиться от посланного, а через MINUTES от неё отстают. За удар и убийство
## (murder.json → on_report) откупа нет и ищут, пока не найдут. Главный выбыл — искать некому велеть.

const WHAT: String = "order"
const THEFT: String = "theft"
const CRIME: String = "crime"

## Сколько минут ищут за кражу (data/tuning.json → hunt_minutes).
static var MINUTES: int
## Сколько минут посланный идёт к главному и слушает приказ (hunt_call_minutes): знак над ним уже есть, а
## Ноя он ещё не ловит, — время уйти, даже если тот рядом.
static var CALL_MINUTES: int
## Где Ной ложится спать: зоны действий с последствием sleep.
static var _beds: Array[String] = []


static func load_arc(_errors: Array[String]) -> void:
	_beds = []
	var ids: Array = Actions.actions.keys()
	ids.sort()
	for id: Variant in ids:
		var a: Dictionary = Actions.actions[id]
		if str(a["kind"]) != "zone" or _beds.has(str(a["target"])):
			continue
		for e: Dictionary in a["effects"]:
			if str(e["k"]) == "sleep":
				_beds.append(str(a["target"]))
				break


static func active() -> bool:
	return HuntsState.of().boss != ""


## Кто сейчас послан за Ноем (или идёт за приказом); пусто — никто.
static func hunter() -> String:
	return HuntsState.of().by


static func holds(code: String) -> bool:
	var st: HuntsState = HuntsState.of()
	return code != "" and st.by == code and st.from >= 0 and WorldState.step >= st.from


## Ищут за удар или убийство: откупа нет.
static func grave() -> bool:
	return HuntsState.of().why == CRIME


## Кто наказывает, если code поймал Ноя за what: за донос — тот, кто послал.
static func judge(code: String, what: String) -> String:
	return HuntsState.of().boss if what == WHAT and active() else code


## Чем кончится, если посланный догонит Ноя сейчас.
static func punishment() -> Array[Dictionary]:
	return Witnesses.murder_on_report if grave() else Catches.ladder_of(HuntsState.of().boss, 1)


const NOWHERE: Vector2i = Vector2i(-1, -1)


## Донос дошёл до boss: who донёс (пусто — безымянные), why — THEFT или CRIME, at — где это было (сначала
## идут туда). Уже ищут — срок заново, а за кровь ищут, пока не найдут.
static func order(boss: String, why: String, who: String, s: int, at: Vector2i = NOWHERE) -> void:
	var st: HuntsState = HuntsState.of()
	st.boss = boss
	st.why = CRIME if st.why == CRIME else why
	st.until = _deadline(st, s)
	st.bed = false
	if at != NOWHERE:
		st.at = [at.x, at.y]
	if who != "" and not st.told.has(who):
		st.told.append(who)
	Trace.write("search", [boss, "hunt_" + st.why])
	_send(st)


## Раз в игровую минуту: приказ ещё в силе, есть кому идти и куда. Часы погони идут отсюда: пока её не
## зовут (пролог, Systems), приказ ждёт.
static func on_minute(s: int) -> void:
	var st: HuntsState = HuntsState.of()
	if st.boss == "":
		return
	if st.from < 0:
		st.from = s + CALL_MINUTES * Clock.STEPS_PER_MINUTE
		st.until = _deadline(st, s)
	if not _stands(st):
		drop()
		return
	if not WorldState.combat.is_empty() or WorldState.noah_frozen():
		return
	if st.until >= 0 and s >= st.until:
		_give_up(st)
		return
	if st.by == "" or not _fit(st, st.by):
		_send(st)
	if st.by == "":
		return
	_noticed(st)
	if s < st.from:
		if st.by != st.boss:
			_go(st.by, WorldState.person_cell(st.boss), s)
		return
	var n: Dictionary = WorldState.npcs[st.by]
	if s == st.from:
		n["goto"] = []  # выслушал приказ
	if int(n["chase"]) > 0 or int(n["notice"]) > 0:
		return  # уже видит Ноя сам
	if _pointed(st):
		st.bed = false
		st.at = []
		_go(st.by, WorldState.noah_cell(), s)
	elif not st.at.is_empty():
		_go(st.by, Vector2i(int(st.at[0]), int(st.at[1])), s)
		st.at = []
	elif (n["goto"] as Array).is_empty() and not st.bed:
		st.bed = true
		var spot: Vector2i = _bed_spot(st.by)
		if spot != NOWHERE:
			_go(st.by, spot, s)


## Привёл или наказали на месте: Ной отвечает за всё, что знали доносчики.
static func settle(code: String) -> void:
	var st: HuntsState = HuntsState.of()
	var boss: String = st.boss
	var told: Array[String] = st.told.duplicate()
	var crime: bool = grave()
	drop()
	Trace.write("search", [code, "hunt_caught"])
	for who: String in told:
		DeathChain.note("reported", who)  # строка-цепочка смерти (#121): только показ
	if crime:
		DeathChain.note("caught", code)
		Rules.apply(Witnesses.murder_on_report)
	else:
		Catches.punish(boss, false, WHAT, code)
	for who: String in told:
		Thefts.punished_by_word_of(who)


## Ной откупился от посланного: тот скажет, что не нашёл.
static func bought(code: String) -> void:
	Trace.write("search", [code, "hunt_paid"])
	drop()


## Больше не ищут: посланный возвращается к распорядку.
static func drop() -> void:
	var st: HuntsState = HuntsState.of()
	_release(st.by)
	st.clear()


# --- внутреннее ----------------------------------------------------------------

static func _deadline(st: HuntsState, s: int) -> int:
	return -1 if st.why == CRIME else s + MINUTES * Clock.STEPS_PER_MINUTE


## Приказ в силе: главный на месте, а за эту кражу Ноя ещё не наказали.
static func _stands(st: HuntsState) -> bool:
	if str(WorldState.npcs[st.boss]["out"]) != "":
		return false
	if st.why == CRIME:
		return true
	for who: String in st.told:
		if Thefts.knows(who):
			return true
	return false


static func _give_up(st: HuntsState) -> void:
	Trace.write("search", [st.boss, "hunt_gave_up"])
	if st.seen:
		_think("hunt_lost_thought")
	drop()


static func _send(st: HuntsState) -> void:
	var best: String = ""
	var near: int = 0
	var from: Vector2i = WorldState.person_cell(st.boss)
	for code: String in ArcData.npc_codes():
		if code == st.boss or not Catches.catches_everywhere(code) or not _fit(st, code):
			continue
		var d: int = Grid.metres(from, WorldState.person_cell(code))
		if best == "" or d < near:
			best = code
			near = d
	if best == "" and _fit(st, st.boss):
		best = st.boss
	if best == st.by:
		return
	_release(st.by)
	st.by = best
	st.bed = false


## Может идти за Ноем: на ногах, не в бою, не взыскивает долг и не друг ему. За вором не пойдёт тот, кто
## его боится; за убийцей приказ сильнее страха.
static func _fit(st: HuntsState, code: String) -> bool:
	return Perception.present(code) and not Perception._in_fight(code) \
			and str(WorldState.npcs[code]["activity"]) != "sleep" and not Catches.collecting(code) \
			and (st.why == CRIME or not Relations.avoids(code)) and (code == st.boss or not Relations.friend(code))


## Кто-нибудь видит Ноя и не станет его покрывать.
static func _pointed(st: HuntsState) -> bool:
	for code: String in ArcData.npc_codes():
		if Perception.present(code) and not Relations.avoids(code) and (code == st.boss or not Relations.friend(code)) \
				and Perception.can_see(code, "noah"):
			return true
	return false


## Дойти до клетки и поискать там. Уже идёт туда — пусть идёт.
static func _go(code: String, cell: Vector2i, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var g: Array = n["goto"]
	if g.size() == 3 and int(g[0]) == cell.x and int(g[1]) == cell.y:
		return
	n["goto"] = []
	n["gait"] = "walk"
	Perception.investigate(code, cell, s, WHAT)


## Ближайшая к нему точка места, где Ной спит; NOWHERE — нет такого.
static func _bed_spot(code: String) -> Vector2i:
	var best: Vector2i = NOWHERE
	var here: Vector2i = WorldState.person_cell(code)
	for zone: String in _beds:
		for c: Vector2i in Schedules.spots.get(zone, []):
			if best == NOWHERE or Grid.metres(here, c) < Grid.metres(here, best):
				best = c
	return best


static func _release(code: String) -> void:
	if code == "":
		return
	var n: Dictionary = WorldState.npcs[code]
	if str(n["chase_what"]) == WHAT:
		n["chase"] = 0
		n["chase_what"] = ""
		n["gait"] = "walk"
	if not (n["goto"] as Array).is_empty():
		n["goto"] = []
		n["entry"] = -3


## Ной впервые увидел того, кто за ним идёт.
static func _noticed(st: HuntsState) -> void:
	if st.seen or Body.asleep() or not Perception.can_see("noah", st.by):
		return
	st.seen = true
	_think("hunt_thought")


## Слова — relations.json → influence.
static func _think(key: String) -> void:
	var text: String = str(Relations.influence().get(key, ""))
	if text != "" and not RunState.building and not RunState.simulating:
		Head.noah_thought.emit("warned", text)


## Что говорит посланный, догнав Ноя.
static func line() -> String:
	return str(Relations.influence().get("hunt_line", ""))
