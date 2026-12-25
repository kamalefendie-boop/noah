extends RefCounted
## Два близких соседа усиливают кант и укорачивают след. Скрытых бойцов не считаем.
const KEY := &"watch_density"
var wait := 0.
var last: Array[Node3D] = []


static func density(actor: Node3D) -> float:
	var model := actor.get_node_or_null("Model")
	return float(model.get_meta(KEY, 0.)) if model != null else 0.


func update(view: WorldView, delta: float) -> void:
	wait -= delta
	if wait > 0.: return
	wait = .085
	var visible: Array[Node3D] = []
	if Combat.is_active():
		for uid: String in [Combat.NOAH] + WorldState.combat.units.keys():
			var actor: Node3D = WorldView.Motion.entry(view, uid).get("node")
			if not is_instance_valid(actor) or actor.has_meta("fallen"): continue
			var model := actor.get_node_or_null("Model") as Node3D
			if model != null and model.is_visible_in_tree() and model not in visible:
				visible.append(model)
	sync(visible)


func sync(visible: Array[Node3D]) -> void:
	for model: Node3D in last:
		if is_instance_valid(model) and model not in visible:
			_apply(model, 0.)
	last = visible
	var count := PackedFloat32Array()
	count.resize(visible.size())
	for i: int in visible.size():
		var pos := visible[i].global_position
		for k: int in i:
			var distance := pos.distance_squared_to(visible[k].global_position)
			if distance >= 4.: continue
			var weight := 1. - smoothstep(2.56, 4., distance)
			count[i] += weight
			count[k] += weight
	for i: int in visible.size():
		var desired := clampf(count[i] - 1., 0., 1.)
		var current: float = visible[i].get_meta(KEY, desired)
		_apply(visible[i], move_toward(current, desired, .32))


static func _apply(model: Node3D, amount: float) -> void:
	if model.has_meta(KEY) and is_equal_approx(model.get_meta(KEY), amount): return
	model.set_meta(KEY, amount)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.has_meta(&"etched") or part.has_meta(&"costume"):
			part.set_instance_shader_parameter(&"crowd", amount)
