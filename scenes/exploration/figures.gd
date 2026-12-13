extends WorldView
## Выбор в экранных координатах по отрисованным капсулам, включая промежуточное положение при ходьбе.

var pointed_id: String = ""
var blocked: bool = false


func figure(id: String) -> MeshInstance3D:
	var p: Dictionary = _people.get(id, _units.get(id, {}))
	return p.get("body")


func pick(camera: Camera3D, screen: Vector2) -> String:
	var best: float = INF
	var who: String = ""
	for group: Dictionary in [_people, _units]:
		for id: String in group:
			var body: MeshInstance3D = group[id]["body"]
			if not body.is_visible_in_tree():
				continue
			var cap: CapsuleMesh = body.mesh as CapsuleMesh
			var center: Vector3 = body.global_position
			var axis: Vector3 = body.global_basis.y * (cap.height * 0.5 - cap.radius)
			var a: Vector2 = camera.unproject_position(center - axis)
			var b: Vector2 = camera.unproject_position(center + axis)
			var r: float = camera.unproject_position(center + camera.global_basis.x * cap.radius).distance_to(camera.unproject_position(center))
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(screen, a, b)
			if nearest.distance_to(screen) > r + 2:
				continue
			var depth: float = (camera.global_position - center).dot(camera.global_basis.z)
			if depth < best:
				who = id
				best = depth
	return who


func _body_under_cursor() -> MeshInstance3D:
	if blocked or get_viewport().gui_get_hovered_control() != null:
		pointed_id = ""
		return null
	pointed_id = pick(get_viewport().get_camera_3d(), get_viewport().get_mouse_position())
	if pointed_id != "":
		return figure(pointed_id)
	var other: MeshInstance3D = super()
	return other if _object_bodies.values().has(other) else null


func _update_people() -> void:
	# Alt относится только к подсветке. Клетка под головой может принадлежать соседу.
	var all: bool = inspect_all
	var cell: Vector2i = hover_cell
	inspect_all = false
	hover_cell = Vector2i(-1, -1)
	super()
	inspect_all = all
	hover_cell = cell
	if not Hud.debug and _people.has(pointed_id):
		var label: Label3D = _people[pointed_id]["label"]
		label.text = label.text.trim_suffix("\nщелчок — поговорить")
		_style_intent(_people[pointed_id]["intent"], pointed_id, true)
	_unit_labels()


func _update_units() -> void:
	super()
	_unit_labels()


func _unit_labels() -> void:
	var combat: Dictionary = WorldState.combat if not WorldState.combat.is_empty() else WorldState.quiet_combat
	var units: Dictionary = combat.get("units", {})
	for id: String in _units:
		if not units.has(id):
			continue
		var u: Dictionary = units[id]
		var hovered: bool = id == pointed_id and not blocked and (_units[id]["node"] as Node3D).visible
		var label: Label3D = _units[id]["label"]
		var text: String = ""
		if hovered or Hud.debug:
			text = "%s · раны %d/%d" % [u["name"], int(u["wounds"]), int(u["wounds_max"])]
			var tier: String = Combat.tier_word(id)
			if tier != "":
				text += "\n" + tier
		elif int(u["wounds"]) > 0:
			text = "%d/%d" % [int(u["wounds"]), int(u["wounds_max"])]
		label.text = text
		_style_intent(_units[id]["intent"], id, hovered)
