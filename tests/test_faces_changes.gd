extends GutTest
## Лица → Отклик (Г4 аудита 17.12; #247): сдвиг доверия или страха и смена носителя роли попадают
## в журнал изменений (relation_changed, role_changed); спасение считает связью только долг.


func before_each() -> void:
	TestKit.reset()


func _last(type: String) -> Dictionary:
	var entries: Array[Dictionary] = ResponsesState.of().changes
	for i: int in range(entries.size() - 1, -1, -1):
		if entries[i]["type"] == type:
			return entries[i]["participants"]
	return {}


func test_trust_shift_is_a_relation_change() -> void:
	var who: String = ArcData.npc_codes()[0]
	var before: int = Relations.value(who, "noah", "trust")
	var wc: WorldChanges = WorldChanges.new()
	Relations.shift(who, "noah", "trust", -1)
	wc.finish()
	var p: Dictionary = _last("relation_changed")
	assert_eq(p.get("who"), who)
	assert_eq(p.get("other"), "noah")
	assert_eq(p.get("relation"), "trust")
	assert_eq(p.get("dir"), "down")
	assert_eq(p.get("level"), str(clampi(before - 1, -3, 3)))


func test_no_shift_no_record() -> void:
	var n: int = ResponsesState.of().changes.size()
	var wc: WorldChanges = WorldChanges.new()
	wc.finish()
	assert_eq(ResponsesState.of().changes.size(), n)


func test_new_role_holder_is_a_role_change() -> void:
	var role: String = Roles.ids()[0]
	var was: String = Roles.holder(role)
	var other: String = ""
	for who: String in ArcData.npc_codes():
		if who != was:
			other = who
			break
	var wc: WorldChanges = WorldChanges.new()
	Roles.assign(role, other)
	wc.finish()
	var p: Dictionary = _last("role_changed")
	assert_eq(p.get("role"), role)
	assert_eq(p.get("who"), other)
	assert_eq(p.get("was"), was)


func test_holder_out_empties_the_role() -> void:
	var role: String = ""
	for r: String in Roles.ids():
		if Roles.holder(r) != "":
			role = r
			break
	assert_ne(role, "", "в заглушках у роли есть носитель")
	var holder: String = Roles.holder(role)
	var wc: WorldChanges = WorldChanges.new()
	WorldState.npcs[holder]["out"] = "dead"
	wc.finish()
	var p: Dictionary = _last("role_changed")
	assert_eq(p.get("role"), role)
	assert_eq(p.get("who"), "")
	assert_eq(p.get("was"), holder)


func test_trust_shift_is_not_a_rescue_link() -> void:
	var who: String = ArcData.npc_codes()[0]
	var wc: WorldChanges = WorldChanges.new()
	Relations.shift(who, "noah", "trust", 1)
	wc.finish()
	assert_false(Rescues.acted_on(who), "сдвиг шкалы — не связь Ноя с человеком")
