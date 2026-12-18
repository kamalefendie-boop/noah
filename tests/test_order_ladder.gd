extends GutTest
## Наказания (#280, решение автора 17.12, 2А): лесенка у каждого — основа, флаги порядка главного
## сдвигают ступень (roles.json → order.ladder).


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _boss(character: Dictionary) -> void:
	var ov: Dictionary = ArcData.load_json("npcs.json")
	ov[Roles.base_holder("command")]["character"] = character
	ArcData.overlay["npcs.json"] = ov


func test_drinking_boss_has_no_shift() -> void:
	_boss({"drinks": {}})
	assert_eq(Roles.ladder_shift(), 0, "пьющий главный ступень не сдвигает")
	assert_eq(Catches.ladder_step(1, false), 1)


func test_shifts_add_up() -> void:
	_boss({"punishes": {}, "hits_weak": {}})
	var ladder: Dictionary = (ArcData.roles_data()["order"] as Dictionary)["ladder"]
	var want: int = int(ladder["strict"]) + int(ladder["beatings"])
	assert_eq(Roles.ladder_shift(), want, "строгий и бьющий — сдвиги складываются")
	assert_eq(Catches.ladder_step(1, false), 1 + want, "с первой поимки ступень выше")


func test_unrest_has_no_shift_and_grave_always_flogs() -> void:
	_boss({"punishes": {}})
	WorldState.npcs[Roles.base_holder("command")]["out"] = "dead"
	Roles.on_minute(WorldState.step)
	assert_eq(Roles.ladder_shift(), 0, "смута — порядка нет, ступень по поимкам")
	assert_gt(Catches.ladder_step(1, true), 100, "яд или письмо — порка всегда")


func test_negative_shift_never_goes_below_first_step() -> void:
	var roles: Dictionary = ArcData.load_json("res://data/roles.json")
	roles["order"]["ladder"] = {"strict": -3}
	ArcData.overlay["res://data/roles.json"] = roles
	_boss({"punishes": {}})
	assert_eq(Catches.ladder_step(1, false), 1)
	assert_eq(Catches.ladder_step(5, false), 2)


func test_unknown_flag_in_ladder_is_a_data_error() -> void:
	var roles: Dictionary = ArcData.load_json("res://data/roles.json")
	roles["order"]["ladder"] = {"nothing": 1, "strict": 0}
	ArcData.overlay["res://data/roles.json"] = roles
	var errors: Array[String] = []
	Roles.load_arc(errors)
	assert_eq(errors.size(), 2)
