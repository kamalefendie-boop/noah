extends GutTest
## Генераторы (раздел 3): мир и бой — чистые функции без очереди, голова — свой поток.
## Вмешательство Ноя в одном месте не меняет случайность в другом.


func before_each() -> void:
	TestKit.reset()


func _take(rng: RandomNumberGenerator, n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(n):
		out.append(rng.randi())
	return out


func test_head_stream_same_seed_same_sequence() -> void:
	Rng.head.seed = 42
	var h1: Array[int] = _take(Rng.head, 20)
	Rng.head.seed = 42
	assert_eq(_take(Rng.head, 20), h1)


func test_head_dump_and_load_continue_the_sequence() -> void:
	Rng.head.seed = 123
	_take(Rng.head, 5)
	var saved: Dictionary = Rng.dump(Rng.head)
	var expected: Array[int] = _take(Rng.head, 5)
	Rng.head.seed = 999
	_take(Rng.head, 3)
	Rng.load_into(Rng.head, JSON.parse_string(JSON.stringify(saved)))
	assert_eq(_take(Rng.head, 5), expected)


func test_world_number_depends_only_on_who_moment_and_purpose() -> void:
	Rng.world_seed = "101"
	var a: int = Rng.world_roll("npc:sivy", 1200, "spot", 1000)
	# Чужие броски, броски головы и боя в любом порядке ничего не сдвигают.
	for i: int in range(50):
		Rng.world_roll("npc:yon", i, "spot", 7)
		Rng.combat_roll("fp", "goblin_a", i, 3)
	_take(Rng.head, 100)
	assert_eq(Rng.world_roll("npc:sivy", 1200, "spot", 1000), a)


func test_world_seed_changes_the_world() -> void:
	var differs: int = 0
	for i: int in range(40):
		Rng.world_seed = "101"
		var a: int = Rng.world_roll("npc:sivy", i, "spot", 1000)
		Rng.world_seed = "102"
		if Rng.world_roll("npc:sivy", i, "spot", 1000) != a:
			differs += 1
	assert_gt(differs, 30, "другое зерно — другой мир")


func test_rolls_cover_the_range() -> void:
	var seen: Dictionary = {}
	for i: int in range(200):
		var r: int = Rng.world_roll("npc:%d" % i, 0, "x", 4)
		assert_true(r >= 0 and r < 4)
		seen[r] = true
	assert_eq(seen.size(), 4)
	assert_eq(Rng.world_roll("a", 0, "x", 1), 0)


func test_combat_number_is_pure() -> void:
	var a: int = Rng.combat_roll("abc", "spear", 0, 5)
	Rng.world_seed = "777"
	_take(Rng.head, 10)
	assert_eq(Rng.combat_roll("abc", "spear", 0, 5), a)
	var differs: bool = false
	for i: int in range(20):
		if Rng.combat_roll("abc%d" % i, "spear", 0, 1000) != Rng.combat_roll("abc", "spear", 0, 1000):
			differs = true
	assert_true(differs, "другое положение боя — другой выбор")


func test_world_seed_lives_in_the_world_snapshot() -> void:
	Rng.world_seed = "555"
	var snap: Dictionary = WorldState.snapshot()
	Rng.world_seed = "1"
	WorldState.restore(JSON.parse_string(JSON.stringify(snap)))
	assert_eq(Rng.world_seed, "555")
