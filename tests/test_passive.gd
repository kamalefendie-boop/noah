extends GutTest
## Тесты 1 и 2 спецификации: пассивный прогон и канонические снимки.

const REBUILD: String = "пересобери снимки: godot_console --headless -s res://tools/rebuild_snapshots.gd"


func before_each() -> void:
	TestKit.reset()


func test_arc_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


## Тест 1. Арка без вмешательства Ноя: кризис случается, и Ной тоже погибает
## (катастрофа находит его), причём позже последней точки возврата.
func test_passive_run_ends_in_catastrophe() -> void:
	SnapshotBuilder.begin_passive()
	var points: Array[Dictionary] = ArcData.return_points()
	var last_point: int = int(points[points.size() - 1]["step"])
	SnapshotBuilder.run_passive(WorldState.step + 4 * Clock.STEPS_PER_DAY, SnapshotBuilder.passive_by_step())
	assert_eq(Head.deaths.size(), 1, "пассивный Ной погибает")
	if Head.deaths.is_empty():
		return
	var death: Dictionary = Head.deaths[0]
	assert_eq(death["cause"], "massacre")
	assert_true(ArcData.is_heavy_death("massacre"))
	assert_gt(int(death["step"]), last_point, "всё решающее — позже последней точки возврата")


## Тест 2. Пересчёт снимков точек возврата даёт те же отпечатки, что сохранены.
func test_canonical_snapshots_are_up_to_date() -> void:
	var result: Dictionary = SnapshotBuilder.build_all()
	assert_eq(result["errors"], [] as Array[String])
	var built: Dictionary = result["snapshots"]
	for p: Dictionary in ArcData.return_points():
		var id: String = str(p["id"])
		var stored: Dictionary = ArcData.snapshot(id)
		assert_true(stored.has("fingerprint"), "%s: в файле нет отпечатка — %s" % [id, REBUILD])
		assert_eq(str(built[id]["fingerprint"]), str(stored.get("fingerprint", "")), "%s устарел — %s" % [id, REBUILD])
		WorldState.restore(stored)
		assert_eq(WorldState.fingerprint(), str(stored.get("fingerprint", "")), "%s восстанавливается ровно" % id)


func test_new_game_starts_at_arc_start() -> void:
	WorldState.restore(SnapshotBuilder.start_snapshot())
	for f: String in Knowledge.passive_facts_until(WorldState.step):
		WorldState.learned.append(f)
	var start_fp: String = WorldState.fingerprint()
	WorldState.restore(ArcData.snapshot(ArcData.first_point_id()))
	assert_eq(WorldState.fingerprint(), start_fp, "старт новой игры пока = первая точка возврата")
