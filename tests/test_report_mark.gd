extends GutTest
## Значок «доносит» (Г6 аудита 17.12; решение автора 17.12 — пятый значок состояния; #251): пока человек
## идёт доносить на Ноя, над ним видно «доносит»; донёс — значка нет.
const SETTINGS_PATH: String = "user://test_report_mark.json"
const HERE: Vector2i = Vector2i(22, 18)
var screen: SubViewport
var camp: Node3D
var view: WorldView


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	LoopManager.save()
	screen = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	add_child(screen)
	camp = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	screen.add_child(camp)
	Clock.running = false
	TestKit.start_at(ArcData.first_point_id())
	view = camp.get("_view")
	WorldState.path.clear()
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = 0
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	var yon: Dictionary = WorldState.npcs["yon"]
	yon["x"] = HERE.x + 1
	yon["y"] = HERE.y
	yon["out"] = ""
	yon["path"] = []
	view._update_noah()


func after_each() -> void:
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	screen.free()
	Clock.running = false
	LoopManager.booted = false
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _label() -> String:
	view._update_people()
	return (view._people["yon"]["label"] as Label3D).text


func test_going_to_report_shows_a_mark() -> void:
	assert_false(Relations.reporting("yon"))
	assert_false(_label().contains("доносит"))
	FacesState.of().reports["yon"] = "theft"
	assert_true(Relations.reporting("yon"))
	assert_string_contains(_label(), "доносит")


func test_reported_no_mark() -> void:
	FacesState.of().reports["yon"] = "done"
	assert_false(Relations.reporting("yon"), "донёс — больше не идёт")
	assert_false(_label().contains("доносит"))
