extends RefCounted
## Сохраняем фигуру и привязки к костям при переходе из боя в мир.
## При загрузке воспроизводим только конечную позу.
const Aftermath = preload("res://wash/aftermath.gd")
var entries: Array[Dictionary] = []


func sync(view: WorldView) -> void:
	var common: int = 0
	while common < mini(entries.size(), FallenState.of().bodies.size()) and is_same(entries[common].record, FallenState.of().bodies[common]):
		common += 1
	while entries.size() > common:
		var old: Dictionary = entries.pop_back()
		if is_instance_valid(old.get("debris")):
			old.debris.hide()
			old.debris.queue_free()
		if old.record.npc == "":
			view._pickable.erase(old.body)
			old.node.hide()
			old.node.queue_free()
		elif is_instance_valid(old.node):
			old.node.remove_meta("fallen")
	for i: int in range(common, FallenState.of().bodies.size()):
		var record: Dictionary = FallenState.of().bodies[i]
		var data: Dictionary
		if record.npc != "" and view._people.has(record.npc):
			data = view._people[record.npc].duplicate()
			if data.figure != null:
				var dir: Vector2i = WorldState.DIRS[record.dir]
				data.node.rotation.y = atan2(float(dir.x), float(dir.y))
				data.figure.freeze_fall(record)
		else:
			data = _freeze(view, record)
		data.record = record
		data.node.set_meta("fallen", true)
		if InkFx.can_show() and view.wash != null:
			# Лагерь добавляет очаги после первого refresh родительской сцены.
			if view.is_node_ready():
				_scatter(view,data)
			else:
				view.ready.connect(_scatter.bind(view,data),CONNECT_ONE_SHOT)
		entries.append(data)
	update_visibility()


func _scatter(view: WorldView, data: Dictionary) -> void:
	if not is_instance_valid(data.node) or data.node.is_queued_for_deletion():
		return
	var record: Dictionary = data.record
	if Senses.floor_at(Vector2i(record.x,record.y)) == "water":
		return
	var camp := view.wash.camp
	var site := Aftermath.site(data.node.global_position,camp.get("objects")) if camp != null else ""
	# Один комплект утвари на очаг, даже если рядом пали несколько человек.
	if site != "" and entries.any(func(entry: Dictionary) -> bool: return entry.get("site","") == site):
		site = ""
	data.site = site
	var debris := Aftermath.new()
	var resting: Vector3 = data.body.global_position-data.node.global_position
	debris.place(data.node,record,camp.get("objects")[site] if site != "" else null,resting)
	data.debris = debris


func _freeze(view: WorldView, record: Dictionary) -> Dictionary:
	var data: Dictionary = view._units.get(record.uid, {})
	var cell: Vector2i = Vector2i(record.x, record.y)
	var current: Dictionary = WorldState.combat.get("units", {}).get(record.uid, {})
	if not data.is_empty() and (current.is_empty() or current.out == "dead"):
		view._units.erase(record.uid)
		data.label.hide()
		data.intent.hide()
	else:
		var root: Node3D = Node3D.new()
		view.add_child(root)
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = CapsuleMesh.new()
		root.add_child(body)
		view._pickable.append(body)
		var fig: PersonFigure = PersonFigure.new()
		var key: String = PersonFigure.unit_model(record, PersonFigure.unit_definition(record.battle, record.uid))
		if fig.build_model(root, key, 0, InkFx.can_show()):
			view.dress_actor(fig, key, str(record.uid))
			body.layers = 0
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			fig = null
			body.material_override = view._mat(WorldView.COLOR_ENEMY)
		data = {"node":root, "body":body, "figure":fig}
	var node: Node3D = data.node
	node.position = WorldView.cell_center(cell)
	if record.has("subcell"):
		var grid: Dictionary = {"subdivision": record.get("subdivision", 2)}
		node.position = CombatGrid.center(CombatGrid.from_subcell(cell, int(record.subcell), grid), grid)
	var dir: Vector2i = WorldState.DIRS[record.dir]
	node.rotation.y = atan2(float(dir.x), float(dir.y))
	var fighter: PersonFigure = data.figure
	if fighter != null:
		fighter.model.rotation = Vector3.ZERO
		fighter.freeze_fall(record)
	var capsule: CapsuleMesh = data.body.mesh
	capsule.radius = 0.26
	capsule.height = 1.65
	align_body(data.body, fighter)
	return data


static func align_body(body: MeshInstance3D, fighter: PersonFigure) -> void:
	if fighter != null and fighter.fall.space.ragdoll.active and fighter.fall.space.ragdoll.align_pick(body):
		return
	if fighter != null and fighter.fall.space.compact:
		body.rotation = Vector3.ZERO
		body.position = Vector3(0, 0.41, 0) + fighter.fall.space.support_offset
		if (body.mesh as CapsuleMesh).height != 0.9:
			(body.mesh as CapsuleMesh).height = 0.9
		return
	var angle: float = fighter.fall.yaw if fighter != null else 0.0
	var forward: bool = fighter != null and fighter.fall.clip_name == PersonFigure.FallPose.FORWARD
	body.rotation = Vector3(PI / 2.0, angle, 0.0)
	var center: Vector3 = Vector3(-0.2, 0.20, 0.49) if forward else Vector3(0, 0.20, -0.75)
	body.position = center.rotated(Vector3.UP, angle)


func update_visibility() -> void:
	for data: Dictionary in entries:
		var b: Dictionary = data.record
		if b.npc == "":
			if data.figure != null and WorldState.combat.is_empty():
				data.figure.show_gear(false)
			data.node.visible = Perception.noah_sees_cell(Vector2i(b.x, b.y))


func at(body: MeshInstance3D) -> int:
	if body != null:
		for i: int in entries.size():
			if entries[i].body == body:
				return i
	return -1
