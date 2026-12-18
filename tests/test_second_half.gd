extends GutTest
## Тест 18 (раздел 16, «Вторая половина арки платит»; ревью наград R7): во второй половине арки есть
## хотя бы один источник облегчения и хотя бы две причины смерти с картами, которых раньше не
## встретить. Середина арки (#137) — середина прогона мира без Ноя от точки ноль до развязки (смерть
## пассивного Ноя, конец арки или четыре дня): заранее собранных точек возврата в каркасе нет. Проверка наполнения — пока данные серой арки не устоялись, провал «ждёт»
## (TestKit.fill_check, ревью избыточности B11).
##
## Как считается по данным:
## - облегчение во второй половине — укрытие (hideout); действие с близостью или пакостью (спасение,
##   обман, страх — по миру, по данным заранее не видно; важного факта больше нет, #120);
## - «смерть, которой раньше не встретить» — причина, которую дают только события не раньше середины
##   (die:причина), и ни бой, ни люди лагеря; «с картами» — у какого-то навыка в offered_on
##   есть её способ (way:) или пережитый способ (survived:).


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	RunState.building = false
	TestKit.reset()


## Середина арки: середина прогона мира без Ноя от точки ноль до развязки.
func _half_step() -> int:
	RunState.building = true
	SnapshotBuilder.begin_passive(Variants.defaults())
	var script: Dictionary = SnapshotBuilder.passive_by_step()
	var first: int = WorldState.step
	var life: int = Head.life
	var limit: int = first + 4 * Clock.STEPS_PER_DAY
	while WorldState.step < limit and Head.life == life and WorldState.arc_outcome == "":
		for cmd: Variant in script.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()
	RunState.building = false
	return first + (WorldState.step - first) / 2


func _event_step(e: Dictionary) -> int:
	if e.has("at"):
		return Clock.try_parse_time(str(e["at"]))
	# Угроза по состоянию мира (каркас 14.12, раздел 2): появляется не раньше, чем событие
	# по часам поставит флаг из её условий.
	var at: int = -1
	for c: Variant in e.get("when", []):
		var cond: String = str(c)
		if cond.begins_with("flag:"):
			at = maxi(at, _flag_set_step(cond.trim_prefix("flag:")))
	return at


## Самый ранний шаг, когда событие по часам ставит флаг; -1 — ставится не по часам.
func _flag_set_step(flag: String) -> int:
	var best: int = -1
	for e: Variant in ArcData.events():
		var ed: Dictionary = e
		if not ed.has("at") or not _effects(ed).has("set:" + flag):
			continue
		var at: int = Clock.try_parse_time(str(ed["at"]))
		if best < 0 or at < best:
			best = at
	return best


## Все строки последствий события (then, else, ветки else_if) одним списком.
func _effects(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in ["then", "else"]:
		for x: Variant in e.get(key, []):
			out.append(str(x))
	for b: Variant in e.get("else_if", []):
		for x: Variant in (b as Dictionary).get("then", []):
			out.append(str(x))
	return out


func _relief_after(_last: int) -> Array[String]:
	var found: Array[String] = []
	# Укрытие (опора одиночки, #120): в него можно лечь в любое время.
	for z: Variant in ArcData.zones():
		if bool((ArcData.zones()[z] as Dictionary).get("hideout", false)):
			found.append("укрытие " + str(z))
	for a: Variant in ArcData.actions():
		for x: Variant in (a as Dictionary).get("effects", []):
			if str(x).begins_with("closeness:") or str(x).begins_with("spite:"):
				found.append("действие " + str((a as Dictionary)["id"]))
				break
	return found


func _late_deaths_with_cards(last: int) -> Array[String]:
	var early: Dictionary = {}
	var late: Dictionary = {}
	for e: Variant in ArcData.events():
		var ed: Dictionary = e
		var at: int = _event_step(ed)
		for x: String in _effects(ed):
			if x.begins_with("die:"):
				var cause: String = x.trim_prefix("die:").split(",")[0]  # третьим полем — исполнитель (#116)
				if at >= last:
					late[cause] = true
				else:
					early[cause] = true
	# Бой и люди лагеря случаются когда угодно: их причины раньше встретить можно.
	for c: Variant in ArcData.combats().values():
		for u: Variant in (c as Dictionary).get("units", []):
			early[str((u as Dictionary).get("cause", ""))] = true
	for n: Variant in ArcData.npcs().values():
		var nd: Dictionary = n
		early[str(nd.get("wake_kills", ""))] = true
		for key: String in ["on_catch", "on_crime", "on_broken_promise"]:
			var raw: String = JSON.stringify(nd.get(key, []))
			for piece: String in raw.split("die:"):
				if piece != raw.split("die:")[0]:
					early[piece.split("\"")[0]] = true
	# Карты — по способу смерти (way:) или пережитому (survived:), каркас 14.12 (#120).
	var offers: Dictionary = {}
	for s: Variant in ArcData.skills().values():
		for o: Variant in (s as Dictionary).get("offered_on", []):
			offers[str(o)] = true
	var causes: Dictionary = ArcData.load_json("deaths.json").get("causes", {})
	var out: Array[String] = []
	for cause: Variant in late:
		var way: String = str((causes.get(cause, {}) as Dictionary).get("way", ""))
		var cards: bool = offers.has("way:" + way) or offers.has("survived:" + way)
		if not early.has(cause) and way != "" and cards:
			out.append(str(cause))
	return out


func test_18_second_half_of_the_arc_pays() -> void:
	var half: int = _half_step()
	TestKit.reset(12345, true)
	var problems: Array[String] = []
	if _relief_after(half).is_empty():
		problems.append("во второй половине арки нет ни одного источника облегчения")
	var late: Array[String] = _late_deaths_with_cards(half)
	if late.size() < 2:
		problems.append("во второй половине арки причин смерти с картами, которых раньше не встретить: %d из 2 (%s)" % [
				late.size(), ", ".join(late)])
	TestKit.fill_check(self, problems, "тест 18: вторая половина арки платит")
