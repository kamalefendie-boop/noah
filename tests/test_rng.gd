extends GutTest
## Генераторы: одно зерно — одна последовательность; поток головы не трогает мировой.


func before_each() -> void:
	TestKit.reset()


func _take(rng: RandomNumberGenerator, n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(n):
		out.append(rng.randi())
	return out


func test_same_seed_same_sequence_in_each_stream() -> void:
	Rng.world.seed = 42
	var w1: Array[int] = _take(Rng.world, 20)
	Rng.world.seed = 42
	assert_eq(_take(Rng.world, 20), w1)
	Rng.head.seed = 42
	var h1: Array[int] = _take(Rng.head, 20)
	Rng.head.seed = 42
	assert_eq(_take(Rng.head, 20), h1)


func test_head_stream_does_not_touch_world_stream() -> void:
	Rng.world.seed = 7
	Rng.head.seed = 9
	var expected: Array[int] = _take(Rng.world, 20)
	Rng.world.seed = 7
	_take(Rng.head, 100)
	assert_eq(_take(Rng.world, 20), expected)


func test_dump_and_load_continue_the_sequence() -> void:
	Rng.world.seed = 123
	_take(Rng.world, 5)
	var saved: Dictionary = Rng.dump(Rng.world)
	var expected: Array[int] = _take(Rng.world, 5)
	Rng.world.seed = 999
	_take(Rng.world, 3)
	Rng.load_into(Rng.world, JSON.parse_string(JSON.stringify(saved)))
	assert_eq(_take(Rng.world, 5), expected)


func test_seed_only_snapshot_is_reproducible() -> void:
	Rng.load_into(Rng.world, {"seed": "101"})
	var a: Array[int] = _take(Rng.world, 10)
	Rng.load_into(Rng.world, {"seed": "101"})
	assert_eq(_take(Rng.world, 10), a)
