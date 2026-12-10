extends GutTest
## Тест 18 (раздел 16, «Вторая половина арки платит»; ревью наград R7): после последней точки
## возврата есть хотя бы один источник облегчения и хотя бы две причины смерти с картами, которых
## раньше не встретить. Проверка наполнения — пока данные серой арки не устоялись, провал «ждёт»
## (TestKit.fill_check, ревью избыточности B11).
##
## Как считается по данным:
## - облегчение после последней точки — важный факт с источником не раньше неё; событие-спасение
##   (rescue) не раньше неё или реактивное (без времени); действие с близостью или пакостью;
## - «смерть, которой раньше не встретить» — причина, которую дают только события не раньше последней
##   точки (die:причина), и ни бой, ни люди лагеря; «с картами» — у какого-то навыка она в offered_on.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func _last_point_step() -> int:
	var pts: Array[Dictionary] = ArcData.return_points()
	return int(pts[pts.size() - 1]["step"]) if not pts.is_empty() else 0


func _event_step(e: Dictionary) -> int:
	return Clock.try_parse_time(str(e["at"])) if e.has("at") else -1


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


func _relief_after(last: int) -> Array[String]:
	var found: Array[String] = []
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		if not bool(fd.get("important", false)):
			continue
		for src: Variant in fd.get("sources", []):
			if Clock.try_parse_time(str((src as Dictionary).get("at", ""))) >= last:
				found.append("факт " + str(fd["id"]))
				break
	for e: Variant in ArcData.events():
		var ed: Dictionary = e
		if bool(ed.get("rescue", false)) and (_event_step(ed) < 0 or _event_step(ed) >= last):
			found.append("спасение " + str(ed["id"]))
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
				var cause: String = x.trim_prefix("die:")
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
	var with_cards: Dictionary = {}
	for s: Variant in ArcData.skills().values():
		for o: Variant in (s as Dictionary).get("offered_on", []):
			with_cards[str(o).trim_prefix("death:")] = true
	var out: Array[String] = []
	for cause: Variant in late:
		if not early.has(cause) and with_cards.has(cause):
			out.append(str(cause))
	return out


func test_18_second_half_of_the_arc_pays() -> void:
	var last: int = _last_point_step()
	var problems: Array[String] = []
	if _relief_after(last).is_empty():
		problems.append("после последней точки возврата нет ни одного источника облегчения")
	var late: Array[String] = _late_deaths_with_cards(last)
	if late.size() < 2:
		problems.append("после последней точки возврата причин смерти с картами, которых раньше не встретить: %d из 2 (%s)" % [
				late.size(), ", ".join(late)])
	TestKit.fill_check(self, problems, "тест 18: вторая половина арки платит")
