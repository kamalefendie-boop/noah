class_name RuleWords
extends RefCounted
## Слова языка условий и последствий, которые трогают системы мира (раздел 3 «Слои», шаг 3, #152).
## Rules разбирает строку и проверяет её по данным, а выполняет через реестр: язык не знает систем.
## Здесь — проводка: каждое слово → функция системы. Новое слово системы — сюда (или в регистрацию
## своей системы), не в rules.gd. Регистрирует World при создании (до загрузки данных и инструментов).


static func register() -> void:
	Rules.register_check("grudge", _check_grudge)
	Rules.register_check("stage", _check_stage)
	Rules.register_check("relief", _check_relief)
	Rules.register_check("hungry", _check_hungry)
	Rules.register_check("sleepy", _check_sleepy)
	Rules.register_check("exhausted", _check_exhausted)
	Rules.register_check("asleep", _check_asleep)
	Rules.register_check("wounded", _check_wounded)
	Rules.register_check("knows", _check_knows)
	Rules.register_check("trust", _check_scale)
	Rules.register_check("fear", _check_scale)
	Rules.register_check("seen", _check_seen)
	Rules.register_check("role", _check_role)
	Rules.register_check("alive", _check_alive)
	Rules.register_check("unrest", _check_unrest)
	Rules.register_check("plan", _check_plan)
	Rules.register_check("order", _check_order)
	Rules.register_effect("role", _do_role)
	Rules.register_effect("trust", _do_scale)
	Rules.register_effect("fear", _do_scale)
	Rules.register_check("heard", _check_heard)
	Rules.register_effect("learn", _do_learn)
	Rules.register_effect("start_combat", _do_start_combat)
	Rules.register_effect("start_brawl", _do_start_brawl)
	Rules.register_effect("noise", _do_noise)
	Rules.register_effect("grudge", _do_grudge)
	Rules.register_effect("spite", _do_spite)
	Rules.register_effect("closeness", _do_closeness)
	Rules.register_effect("kill", _do_kill)
	Rules.register_effect("event", _do_event)
	Rules.register_effect("event_in", _do_event_in)
	Rules.register_effect("wound", _do_wound)
	Rules.register_effect("item_drop", _do_item_drop)
	Rules.register_effect("wake", _do_wake)
	Rules.register_effect("wine", _do_wine)
	Rules.register_effect("caught", _do_caught)
	Rules.register_effect("away", _do_away)
	Rules.register_effect("drink_from", _do_drink_from)
	Rules.register_effect("eat", _do_eat)
	Rules.register_effect("sleep", _do_sleep)
	Rules.register_effect("arc_end", _do_arc_end)
	Rules.register_effect("rumor", _do_rumor)
	Rules.register_effect("cure", _do_cure)


# --- условия ---------------------------------------------------------------

static func _check_scale(c: Dictionary) -> bool:
	return Rules.compare(Relations.value(str(c["who"]), str(c["other"]), str(c["k"])), str(c["op"]), int(c["value"]))


static func _check_role(c: Dictionary) -> bool:
	var h: String = Roles.holder(str(c["role"]))
	return h == str(c["value"]) if str(c["op"]) == "==" else h != str(c["value"])


static func _check_alive(c: Dictionary) -> bool:
	return Rules._compare(Roles.alive(), str(c["op"]), c["value"])


static func _check_plan(c: Dictionary) -> bool:
	return Designs.reached(str(c["who"]), str(c["stage"]), bool(c["exact"]))


static func _check_unrest(c: Dictionary) -> bool:
	return not FacesState.of().unrest.is_empty() if str(c["role"]) == "any" else Roles.in_unrest(str(c["role"]))


static func _check_order(c: Dictionary) -> bool:
	return Roles.order_flags().has(str(c["flag"]))


static func _do_role(e: Dictionary) -> void:
	Roles.assign(str(e["role"]), str(e["who"]))


static func _check_seen(c: Dictionary) -> bool:
	return Relations.knows(str(c["who"]), str(c["act"]))


static func _do_scale(e: Dictionary) -> void:
	Relations.shift(str(e["who"]), str(e["other"]), str(e["k"]), int(e["by"]))


static func _check_knows(c: Dictionary) -> bool:
	return Faces.level(str(c["who"]), str(c["name"])) >= Faces.SEEN


static func _check_heard(c: Dictionary) -> bool:
	return Faces.level(str(c["who"]), str(c["name"])) >= Faces.HEARD


## Яд вылечен: его яд попал, а Ной выжил (копилка «выжить», #120).
static func _do_cure(_e: Dictionary) -> void:
	if WorldState.noah_poison > 0:
		Growth.survived(WorldState.poison_by, "poison")
	WorldState.cure_poison()


static func _do_rumor(e: Dictionary) -> void:
	Faces.hear(str(e["who"]), str(e["name"]))


static func _check_grudge(c: Dictionary) -> bool:
	return Growth.has_grudge(str(c["who"]), str(c["kind"]))


static func _check_stage(c: Dictionary) -> bool:
	return Rules.compare(Growth.stage_index(), str(c["op"]), c["value"])


static func _check_relief(c: Dictionary) -> bool:
	var kinds: PackedStringArray = c["kinds"]
	var first: int = Growth.relief_index(kinds[0])
	if kinds.size() == 1:
		return first >= 0
	var second: int = Growth.relief_index(kinds[1])
	return first >= 0 and second > first


static func _check_hungry(_c: Dictionary) -> bool:
	return Body.hungry()


static func _check_sleepy(_c: Dictionary) -> bool:
	return Body.tiredness() >= Body.SLEEPY


static func _check_exhausted(_c: Dictionary) -> bool:
	return Body.tiredness() >= Body.COLLAPSING


static func _check_asleep(_c: Dictionary) -> bool:
	return Body.asleep()


static func _check_wounded(_c: Dictionary) -> bool:
	return Body.untreated() > 0


# --- последствия -----------------------------------------------------------

static func _do_learn(e: Dictionary) -> void:
	Knowledge.learn(str(e["name"]))


static func _do_start_combat(e: Dictionary) -> void:
	Combat.start(str(e["id"]))


static func _do_start_brawl(e: Dictionary) -> void:
	Combat.brawl(str(e["a"]), str(e["b"]))


static func _do_noise(e: Dictionary) -> void:
	Perception.make_noise(WorldState.person_cell(str(e["who"])), int(e["radius"]))


static func _do_grudge(e: Dictionary) -> void:
	Growth.add_grudge(str(e["who"]), "petty")


static func _do_spite(e: Dictionary) -> void:
	Growth.spite(str(e["who"]))


static func _do_closeness(e: Dictionary) -> void:
	Relations.act("closeness", str(e["who"]), [str(e["who"])])  # отношения (#125)
	Growth.closeness(str(e["who"]))


static func _do_kill(e: Dictionary) -> void:
	# Уже мёртвого второй раз не убить: ни жестокости, ни мести, ни преступления (аудит 11.12, О3).
	if str(WorldState.npcs[e["who"]]["out"]) == "dead":
		return
	WorldState.npcs[e["who"]]["out"] = "dead"
	Growth.on_kill(str(e["who"]))
	Perception.crime(str(e["who"]), WorldState.person_cell(str(e["who"])), true)


static func _do_event(e: Dictionary) -> void:
	Timeline.fire(str(e["id"]))


static func _do_event_in(e: Dictionary) -> void:
	Timeline.schedule(str(e["id"]), WorldState.step + int(e["minutes"]) * Clock.STEPS_PER_MINUTE)


static func _do_wound(e: Dictionary) -> void:
	WorldState.noah_wounds += int(e["n"])
	if WorldState.noah_wounds >= Combat.NOAH_WOUNDS_MAX:
		DeathMark.mark(str(e["cause"]), DeathMark.NO_CELL, str(e.get("by", "")))


static func _do_item_drop(e: Dictionary) -> void:
	Catches.confiscate(str(e["item"]), str(e["zone"]))


static func _do_wake(_e: Dictionary) -> void:
	if WorldState.noah_sleep == "bed":
		Body.wake("wake")


static func _do_wine(e: Dictionary) -> void:
	Actions.add_wine(str(e["who"]))


static func _do_caught(e: Dictionary) -> void:
	var cn: Dictionary = WorldState.npcs[e["who"]]
	if str(cn["out"]) == "" and int((cn["states"] as Dictionary)["awake"]) == 1 \
			and not DeathMark.pending():
		Perception.catch(str(e["who"]), "taste", WorldState.step)


static func _do_away(e: Dictionary) -> void:
	var an: Dictionary = WorldState.npcs[e["who"]]
	var spots: Array = Schedules.spots.get(e["zone"], [])
	# Спящего не отправляем, как и свалившегося (аудит 14.12, В7): иначе он шёл бы «во сне».
	if str(an["out"]) == "" and not spots.is_empty() and int(an["knocked_until"]) <= WorldState.step \
			and WorldState.npc_state(str(e["who"]), "awake") != 0:
		var to: Vector2i = spots[0]
		var g: Array = an["goto"]
		if g.size() < 2 or int(g[0]) != to.x or int(g[1]) != to.y:
			an["entry"] = -3  # уже шёл на шум — путь к новой цели прокладывается заново (В7)
		an["goto"] = [to.x, to.y, WorldState.step + int(e["minutes"]) * Clock.STEPS_PER_MINUTE]


static func _do_drink_from(e: Dictionary) -> void:
	Actions.drink_from(str(e["who"]), str(e["object"]))


static func _do_eat(_e: Dictionary) -> void:
	Body.eat()


static func _do_sleep(_e: Dictionary) -> void:
	Body.lie_down()


static func _do_arc_end(e: Dictionary) -> void:
	LoopManager.arc_end(str(e["outcome"]))
