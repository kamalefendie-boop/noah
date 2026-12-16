extends GutTest
## Серая арка на ролях и замыслах (#193, шаг 3 #129). Содержание арки в сообщениях не пересказывается.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func test_grey_data_loads_with_roles_and_designs() -> void:
	assert_eq(World.data_errors, [] as Array[String])
	for r: String in ["command", "cook", "healer", "watch"]:
		assert_ne(Roles.base_holder(r), "", "роль %s занята" % r)


func _cond(text: String) -> bool:
	return World.check(text)


## Донос и доклад идут к носителю роли, а не к коду человека.
func test_reports_go_to_role_holders() -> void:
	assert_eq(str(ArcData.load_json("murder.json")["report_to"]), "@command")
	for who: String in ["lia", "pia"]:
		assert_eq(str(((ArcData.npcs()[who] as Dictionary)["snitch"] as Dictionary)["to"]), "@cook")
	assert_eq(Roles.holder("command"), "horst")
	assert_eq(Roles.holder("cook"), "yon")
	WorldState.npcs["horst"]["out"] = "dead"
	assert_eq(Roles.holder("command"), "", "без носителя роль пуста — смута")


## Нити именных идут по миру: ночь пира двигает пьющего, итог пишется в летопись.
func test_named_threads_move_with_the_world() -> void:
	TestKit.start_at("rp5")
	for i: int in 8 * 60 * 3:
		World.step()
		if Head.deaths.size() > 0:
			break
	assert_true(_cond("plan:sivy>=drinks"), "пьющий дошёл до стадии «пьёт»")
	assert_true(_cond("plan:agnes>=endures"))
	var res: Dictionary = Designs.results()
	for who: String in ["agnes", "laska", "shchuka", "sivy"]:
		assert_true(res.has(who), "у %s есть итог для летописи" % who)


## Опора арки: живых меньше семи — арка кончается, исход «Один».
func test_arc_ends_when_the_squad_falls_apart() -> void:
	TestKit.start_at("rp2")
	var gone: Array[String] = ["patrol_1", "patrol_2", "lia", "pia", "veronika", "matilda", "laska"]
	for who: String in gone:
		WorldState.npcs[who]["out"] = "dead"
	for i: int in 16:
		World.step()
		if WorldState.arc_outcome != "":
			break
	assert_eq(WorldState.arc_outcome, "alone")
