extends GutTest
## Выбор точки возврата: только назад; жизни 2–4 — заданные точки с заменой на раннюю;
## правило N; ближняя к смерти чаще; одинаковый выбор при одном зерне головы.

var points: Array[Dictionary] = [
	{"id": "a", "step": 100},
	{"id": "b", "step": 200},
	{"id": "c", "step": 300},
]
var set_points: Dictionary = {2: "c", 3: "b", 4: "a"}


func _rng(s: int = 1) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = s
	return r


func _choose(death_step: int, life: int, streak_point: String = "", streak_count: int = 0,
		rng: RandomNumberGenerator = null) -> String:
	return ReturnRules.choose(points, death_step, life, set_points, 3, streak_point, streak_count,
			rng if rng != null else _rng())


func test_only_backwards() -> void:
	for s: int in range(50):
		var p: String = _choose(250, 7, "", 0, _rng(s))
		assert_true(p == "a" or p == "b", "seed %d дал %s" % [s, p])


func test_death_before_first_point_returns_first() -> void:
	assert_eq(_choose(50, 9), "a")


func test_single_candidate() -> void:
	assert_eq(_choose(150, 9), "a")
	assert_eq(_choose(150, 2), "a", "заданная c позже смерти, раньше только a")


func test_set_points_for_lives_2_to_4() -> void:
	assert_eq(_choose(350, 2), "c")
	assert_eq(_choose(350, 3), "b")
	assert_eq(_choose(350, 4), "a")


func test_set_point_later_than_death_takes_nearest_earlier() -> void:
	assert_eq(_choose(250, 2), "b")


func test_set_points_stronger_than_n_rule() -> void:
	assert_eq(_choose(350, 3, "c", 5), "b")
	assert_eq(_choose(350, 2, "b", 5), "c")


func test_n_rule_from_fifth_life() -> void:
	assert_eq(_choose(350, 6, "c", 3), "b")
	assert_eq(_choose(350, 6, "b", 4), "a")


func test_n_rule_not_reached_is_random() -> void:
	var seen: Dictionary = {}
	for s: int in range(200):
		seen[_choose(350, 6, "c", 2, _rng(s))] = true
	assert_eq(seen.size(), 3, "все три точки выпадают")


func test_n_rule_at_first_point_falls_back_to_random() -> void:
	var seen: Dictionary = {}
	for s: int in range(200):
		seen[_choose(350, 6, "a", 5, _rng(s))] = true
	assert_eq(seen.size(), 3)


func test_same_seed_same_choices() -> void:
	var r1: RandomNumberGenerator = _rng(99)
	var r2: RandomNumberGenerator = _rng(99)
	for i: int in range(20):
		assert_eq(_choose(350, 8, "", 0, r1), _choose(350, 8, "", 0, r2))


func test_nearer_to_death_more_often() -> void:
	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	var r: RandomNumberGenerator = _rng(5)
	for i: int in range(3500):
		var p: String = _choose(350, 9, "", 0, r)
		counts[p] = int(counts[p]) + 1
	assert_between(int(counts["c"]), 1850, 2150, "ближняя к смерти — 4 из 7")
	assert_between(int(counts["b"]), 850, 1150, "средняя — 2 из 7")
	assert_between(int(counts["a"]), 380, 620, "дальняя — 1 из 7")


func test_nearer_one_is_equal_chances() -> void:
	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	var r: RandomNumberGenerator = _rng(5)
	for i: int in range(3000):
		var p: String = ReturnRules.choose(points, 350, 9, set_points, 3, "", 0, r, 1)
		counts[p] = int(counts[p]) + 1
	for k: String in counts:
		assert_between(int(counts[k]), 850, 1150, "точка %s" % k)
