extends GutTest
## Наполнение арки игры (#325): на поступки Ноя встревают те, кто подходит. Содержание не пересказывать.
## Система встревания — test_responses_special на заглушках; здесь — что реплики есть и собрались.

const ACTS: Array[String] = ["theft", "assault", "cruel", "threat", "idle", "caught", "closeness", "deed"]


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func test_every_act_has_a_bystander_line() -> void:
	assert_true(Responses.enabled())
	var found: Dictionary = {}
	for rule: Dictionary in Responses._rules.get("noah_acted", []):
		if str(rule.speaker) == Responses.BYSTANDER:
			found[str(rule.participants.get("act", ""))] = true
	for act: String in ACTS:
		assert_true(found.has(act), "нет встревания на «%s»" % act)


func test_specific_line_wins_over_general() -> void:
	var order: Array[String] = []
	for rule: Dictionary in Responses._rules.get("noah_acted", []):
		if str(rule.participants.get("act", "")) == "theft" and str(rule.speaker) == Responses.BYSTANDER:
			order.append(str(rule.id))
	assert_lt(order.find("by_theft_hater"), order.find("by_theft_any"), "точная реплика проверяется раньше общей")
