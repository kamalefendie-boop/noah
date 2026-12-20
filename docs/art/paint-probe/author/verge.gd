extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const Sivy = preload("res://scenes/levels/paint_probe/sivy.gd")
const Shell = preload("res://scenes/levels/tent/shell.gd")
const Prop = preload("res://scenes/levels/camp/prop.gd")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	load("res://tests/kit.gd").reset()
	var camp: Node3D = _setup()
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	cam.position = Vector3(84.95,0,113.95)+cam.basis.z*55.
	camp.get_node("Floor/Water").hide()
	await _shot("verge")
	quit()
