extends GutTest
## Начальный бой пролога серой арки (#107; решение автора 17.12: три гоблина против трёх наёмников, бой
## показывает основные механики). Содержание арки в сообщениях не пересказывается: проверяются только
## строки, которые пишет сам бой.

const FIGHT_START: String = "d1 06:03"

var _log: Array[String] = []


func before_each() -> void:
	TestKit.reset(12345, true)
	_log.clear()


func after_each() -> void:
	TestKit.reset()


## Бой с новой игры: в первый ход Ной делает first, дальше только кончает ход.
## Возвращает число ходов Ноя.
func _fight(first: Array[String]) -> int:
	LoopManager.new_game(12345)
	Combat.combat_log.connect(_on_log)
	var guard: int = 0
	while not Combat.is_active() and guard < 8 * 60:
		World.step()
		guard += 1
	assert_true(Combat.is_active(), "бой начался в %s" % FIGHT_START)
	var turns: int = 0
	var last: int = -1
	guard = 0
	while Combat.is_active() and Head.life == 1 and guard < 20000:
		if Combat.is_noah_turn() and int(WorldState.combat.get("turn", 0)) != last:
			last = int(WorldState.combat.get("turn", 0))
			turns += 1
			for cmd: String in (first if turns == 1 else [] as Array[String]):
				World.submit(cmd)
			if turns > 1:
				World.submit("cend")
		elif Combat.is_noah_turn():
			World.submit("cend")
		World.step()
		guard += 1
	Combat.combat_log.disconnect(_on_log)
	return turns


func _on_log(text: String) -> void:
	_log.append(text)


func _seen(part: String) -> bool:
	for line: String in _log:
		if line.contains(part):
			return true
	return false


func test_fight_teaches_the_basics() -> void:
	var turns: int = _fight(["cface:6", "cthrow:pg_archer,body,hit"] as Array[String])
	assert_eq(Head.life, 1, "Ной жив")
	assert_false(Combat.is_active(), "бой кончился")
	assert_true(WorldState.flags.has("pro_won"), "бой выигран")
	assert_between(turns, 2, 4, "бой на 2–4 хода Ноя")
	assert_true(_seen("ранит Ноя"), "дальний бой: Ноя ранят издали")
	assert_true(_seen("встречает ударом зоны"), "ближний бой: удар зоны тяжёлого оружия")
	assert_true(_seen("броня держит"), "удар в лоб по броне не проходит")
	assert_true(_seen("прикрывает Ноя"), "смертельный удар по Ною перехватывает свой")
	var cd: Dictionary = ArcData.load_json("combats/prologue_edge.json")
	var enemies: int = 0
	var ours: int = (cd.get("ours", cd.get("camp", [])) as Array).size()
	for u: Variant in cd["units"]:
		if str((u as Dictionary).get("side", "enemy")) == "enemy":
			enemies += 1
		else:
			ours += 1
	assert_eq(enemies, 3, "три гоблина")
	assert_eq(ours, 3, "три наёмника на стороне Ноя")


## Ной ничего не делает — страж не даёт ему умереть.
func test_passive_noah_survives_the_fight() -> void:
	_fight([] as Array[String])
	assert_eq(Head.life, 1, "Ной жив")
	assert_false(Combat.is_active())
