extends GutTest
## Данные арки согласованы между собой (сами данные — заглушки).


func before_each() -> void:
	TestKit.reset()


func test_return_points_sorted_and_unique() -> void:
	var points: Array[Dictionary] = ArcData.return_points()
	assert_gt(points.size(), 0)
	var ids: Dictionary = {}
	for i: int in range(points.size()):
		ids[points[i]["id"]] = true
		if i > 0:
			assert_gt(int(points[i]["step"]), int(points[i - 1]["step"]), "точки строго по времени")
	assert_eq(ids.size(), points.size(), "коды точек не повторяются")


func test_snapshots_match_points() -> void:
	for p: Dictionary in ArcData.return_points():
		var snap: Dictionary = ArcData.snapshot(str(p["id"]))
		assert_false(snap.is_empty(), "есть снимок %s" % p["id"])
		assert_eq(int(snap["step"]), int(p["step"]), "время снимка %s совпадает с точкой" % p["id"])
		var noah: Array = snap["noah"]
		assert_true(World.is_walkable(Vector2i(int(noah[0]), int(noah[1]))), "Ной в %s стоит на свободной клетке" % p["id"])


func test_set_points_exist() -> void:
	var sp: Dictionary = ArcData.set_points()
	for life: Variant in sp:
		assert_between(int(life), 2, 4)
		assert_true(str(sp[life]) == ReturnRules.EARLIEST or not ArcData.point(str(sp[life])).is_empty(),
				"заданная точка %s есть" % sp[life])
	assert_gt(ArcData.n_rule(), 0)


func test_debug_death_causes_exist() -> void:
	assert_true(ArcData.has_death_cause("debug"))
	assert_true(ArcData.has_death_cause("debug_heavy"))
	assert_true(ArcData.is_heavy_death("debug_heavy"))
	assert_false(ArcData.is_heavy_death("debug"))
