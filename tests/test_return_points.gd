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
	# Множитель 0,7 (ревью наград R4): веса 490 : 700 : 1000 — около 22 / 32 / 46 %.
	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	var r: RandomNumberGenerator = _rng(5)
	for i: int in range(3500):
		var p: String = _choose(350, 9, "", 0, r)
		counts[p] = int(counts[p]) + 1
	assert_between(int(counts["c"]), 1450, 1750, "ближняя к смерти — около 46 %")
	assert_between(int(counts["b"]), 980, 1260, "средняя — около 32 %")
	assert_between(int(counts["a"]), 660, 910, "дальняя — около 22 %")


func test_weights_for_five_points() -> void:
	assert_eq(ReturnRules.weights(5, 0.7), [240, 343, 490, 700, 1000] as Array[int],
			"пять кандидатов — около 9 / 12 / 18 / 25 / 36 %")
	assert_eq(ReturnRules.weights(3, 1.0), [1000, 1000, 1000] as Array[int])


func test_second_life_goes_to_the_earliest_point() -> void:
	var sp: Dictionary = {2: ReturnRules.EARLIEST}
	for s: int in range(20):
		assert_eq(ReturnRules.choose(points, 350, 2, sp, 3, "", 0, _rng(s)), "a")
	assert_eq(ReturnRules.choose(points, 250, 2, sp, 3, "", 0, _rng()), "a", "самая ранняя из тех, что раньше смерти")


## Цель подгонки (решение автора, аудит 11.12, Т1): за 15 смертей каждая точка хотя бы раз у трёх
## игроков из четырёх. Тысяча зёрен головы, точки и правила — из данных арки, смерть — после последней точки.
func test_every_point_once_in_fifteen_deaths_for_three_of_four() -> void:
	TestKit.reset(12345, true)
	var pts: Array[Dictionary] = ArcData.return_points()
	var last: int = int(pts[pts.size() - 1]["step"])
	var good: int = 0
	for seed_i: int in range(1000):
		var r: RandomNumberGenerator = _rng(seed_i)
		var counts: Dictionary = {str(pts[0]["id"]): 1}
		var cur: String = str(pts[0]["id"])
		var streak_point: String = ""
		var streak: int = 0
		for life: int in range(2, 17):
			if streak_point == cur:
				streak += 1
			else:
				streak_point = cur
				streak = 1
			cur = ReturnRules.choose(pts, last + 1, life, ArcData.set_points(), ArcData.n_rule(),
					streak_point, streak, r, ArcData.farther_odds())
			counts[cur] = int(counts.get(cur, 0)) + 1
		var all_seen: bool = true
		for p: Dictionary in pts:
			all_seen = all_seen and int(counts.get(str(p["id"]), 0)) >= 1
		if all_seen:
			good += 1
	var problems: Array[String] = []
	if good < 750:
		problems.append("каждая точка хотя бы раз только у %d из 1000 (цель — 750)" % good)
	TestKit.fill_check(self, problems, "тест 11: тысяча зёрен (серая арка)")
	TestKit.reset()


func test_nearer_one_is_equal_chances() -> void:
	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	var r: RandomNumberGenerator = _rng(5)
	for i: int in range(3000):
		var p: String = ReturnRules.choose(points, 350, 9, set_points, 3, "", 0, r, 1.0)
		counts[p] = int(counts[p]) + 1
	for k: String in counts:
		assert_between(int(counts[k]), 850, 1150, "точка %s" % k)
