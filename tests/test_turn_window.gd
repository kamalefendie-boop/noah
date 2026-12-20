extends GutTest
## Полоса очереди в бою: окно на 5 портретов, стрелки, портрет Ноя с «через N» (#143).

const TurnPortraits = preload("res://scenes/turn_portraits.gd")
const FIGHT: String = "test_turn_window"

var strip: TurnPortraits


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	WorldState.noah_wounds = 0
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	var units: Array = []
	for k: int in range(1, 8):
		units.append({"id": "g%d" % k, "name": "g%d" % k, "kind": "goblin", "cell": [9 + k, 22], "dir": 4,
				"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1})
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "enemy",
			"units": units, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	strip = TurnPortraits.new()
	add_child_autofree(strip)


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _queue(queue: Array, qi: int) -> void:
	WorldState.combat["queue"] = queue
	WorldState.combat["qi"] = qi
	strip.refresh(Combat.queue_view())


func test_window_of_five_with_noah_aside() -> void:
	_queue(["g1", "g2", "g3", "g4", "g5", "g6", Combat.NOAH, "g7"], 0)
	var before: String = WorldState.fingerprint()
	strip.scroll(1)
	strip.scroll(-1)
	assert_eq(strip.shown(), TurnPortraits.WINDOW)
	assert_eq(strip.first_shown(), 0)
	assert_true(strip._left.visible and strip._left.disabled, "левее начала листать некуда")
	assert_false(strip._right.disabled)
	assert_eq(strip.slot(0).frame.border_width_top, 2)
	assert_eq(strip.slot(1).frame.border_width_top, 1)
	assert_eq(strip.noah_badge(), "через 6")
	assert_eq(WorldState.fingerprint(), before, "полоса — только показ")


func test_arrows_scroll_within_round_and_reset_on_next_turn() -> void:
	_queue(["g1", "g2", "g3", "g4", "g5", "g6", Combat.NOAH, "g7"], 0)
	strip.scroll(1)
	assert_eq(strip.first_shown(), 1)
	strip.scroll(10)
	assert_eq(strip.first_shown(), 3, "дальше конца круга не листаем")
	assert_true(strip._right.disabled)
	assert_false(strip.noah_row().visible, "Ной в окне — отдельного портрета нет")
	_queue(["g1", "g2", "g3", "g4", "g5", "g6", Combat.NOAH, "g7"], 1)
	assert_eq(strip.first_shown(), 1, "новый ход — окно от того, кто ходит")
	assert_eq(strip.noah_badge(), "через 5")


func test_noah_already_acted_shows_next_round() -> void:
	_queue([Combat.NOAH, "g1", "g2", "g3", "g4", "g5", "g6", "g7"], 6)
	assert_eq(strip.first_shown(), 3, "в конце круга окно сдвигается, чтобы было 5")
	assert_eq(strip.shown(), TurnPortraits.WINDOW)
	assert_eq(strip.noah_badge(), "след. круг")


func test_few_fighters_no_arrows() -> void:
	_queue(["g1", Combat.NOAH, "g2"], 0)
	assert_eq(strip.shown(), 3)
	assert_false(strip._left.visible)
	assert_false(strip._right.visible)
	assert_false(strip.noah_row().visible)
