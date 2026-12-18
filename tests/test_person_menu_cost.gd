extends GutTest
## Меню человека: имя в шапке, мысль Ноя о цене, знак зацепки (ревью UX 17.12, N2/N14; #220).

const Menu = preload("res://scenes/exploration/person_menu.gd")


func before_each() -> void:
	TestKit.reset()


func test_title_names_the_person() -> void:
	assert_true(Menu.title_for("shchuka").contains(ArcData.npc_name("shchuka")))
	assert_true(Menu.title_for("g_unknown").contains("Д Е Й С Т В И Я"), "безымянный — прежняя шапка")


func test_cost_thought_is_on_the_entry() -> void:
	Head.stress = 3
	var entry: Dictionary = Menu.decorate({"id": "sit_with_shchuka", "label": "Посидеть"}, [] as Array[Dictionary])
	assert_ne(str(entry["thought"]), "", "близость — мысль о том, что даст")
	assert_eq(str(entry["thought"]), Actions.thought("sit_with_shchuka"))
	var plain: Dictionary = Menu.decorate({"id": "b:follow:shchuka", "label": "Следить"}, [] as Array[Dictionary])
	assert_eq(str(plain["thought"]), "")


func test_lead_mark_like_the_bar() -> void:
	var with_lead: String = ""
	for id: Variant in Actions.actions:
		if str((Actions.actions[id] as Dictionary).get("lead", "")) != "":
			with_lead = str(id)
			break
	if with_lead == "":
		pass_test("в заглушках нет действия с зацепкой")
		return
	var lead: Dictionary = {"id": str(Actions.actions[with_lead]["lead"])}
	var entry: Dictionary = Menu.decorate({"id": with_lead, "label": "X"}, [lead] as Array[Dictionary])
	assert_true(str(entry["label"]).begins_with(Hud.LEAD_MARK + " "))
	var none: Dictionary = Menu.decorate({"id": with_lead, "label": "X"}, [] as Array[Dictionary])
	assert_eq(str(none["label"]), "X")
