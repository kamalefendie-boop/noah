extends "res://scenes/levels/paint_probe/plaza.gd"
## Общий просмотр слоёв на карте лагеря без записи в игровое сохранение.

func _camp_view() -> Vector3:
	return Ground.VIEW


func _start() -> void:
	super()
	floor_view.inspect_at(floor_view.focus, 11.0)


func _ink() -> void:
	var overlay: ShaderMaterial = NoahLocator.make_overlay()
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		figure_parts.append(part)
		if part.material_overlay == null:
			part.material_overlay = overlay
	var model: Node3D = actor.get_node_or_null("Model")
	if model != null and preload("res://intaglio/style.gd").hero(model):
		preload("res://field/wear.gd").dress(model, "noah", 0)
		preload("res://mezzotint/proof.gd").enable(model, "noah", $Sun)
