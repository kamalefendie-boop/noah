extends RefCounted
## Отпечаток возникает один раз, в точке подтверждённого попадания.
const Burst = preload("res://impact/burst.gd")
const Shield = preload("res://impact/shield.gd")
const Flash = preload("res://quill/contact.gd")
const Notch = preload("res://strike/mark.gd")
const BLOOD := [preload("res://impact/blood0.res"), preload("res://impact/blood1.res"), preload("res://impact/blood2.res")]
const HARD := [preload("res://impact/hard0.res"), preload("res://impact/hard1.res")]

static func material_for(result: String, weapon: String) -> String:
	if result == "blunt" and weapon in ["heavy_axe", "axe", "sword", "falchion", "spear"]:
		return "blood"
	return result

static func locate(receiver: Node3D, result: String, origin: Vector3, chest: Vector3,
		edge: Array[Vector3] = [], grip: Vector3 = Vector3.ZERO) -> Dictionary:
	var dir := origin.direction_to(chest)
	var entry := chest - dir * .14
	var stroke := Vector3.ZERO
	var surface := "blood" if result in ["blood", "wound", "pin", "death"] else "steel"
	if edge.size() >= 2:
		stroke = edge[1].direction_to(edge[0])
		var nearest := Geometry3D.get_closest_point_to_segment(chest, edge[0], grip)
		var sweep := Geometry3D.get_closest_point_to_segment(chest, edge[1], edge[0])
		if sweep.distance_squared_to(chest) < nearest.distance_squared_to(chest):
			nearest = sweep
		entry += (nearest - chest).slide(dir).limit_length(.135)
	if result == "armor" and Shield.shield_of(receiver) != null:
		var hit := Shield.line(receiver, origin, entry)
		if hit.is_empty() and edge.size() >= 2:
			var plate := Shield.shield_of(receiver)
			if plate.to_local(origin).z > .16:
				hit = Shield.sweep(receiver, PackedVector3Array([edge[1], grip]), PackedVector3Array([edge[0], grip]))
		if not hit.is_empty():
			entry = hit.point
			surface = hit.surface
	var density := preload("res://watch/formation.gd").density(receiver) if is_instance_valid(receiver) else 0.
	return {"point":entry, "surface":surface, "stroke":stroke, "dir":dir, "crowd":density}

static func accent(_parent: Node3D, victim: Node3D, result: String, _at: Vector3, _dir: Vector3) -> void:
	var kind := "blood" if result in ["wound", "death"] else result
	if not InkFx.can_show() or kind not in Flash.PAINT:
		return
	if not is_instance_valid(victim) or not victim.is_visible_in_tree():
		return
	Flash.hit(victim.get_node_or_null("Model") as Node3D, kind)


static func show(parent: Node3D, hit: Dictionary, key: String, weapon: String = "knife") -> void:
	if not InkFx.can_show(): return
	var blood: bool = hit.surface == "blood"
	var wood: bool = hit.surface == "wood"
	# Прорезь и разлёт начинаются на одной поверхности. У дерева нет металлического блика.
	if not wood: Notch.play(parent,"blood" if blood else "armor",hit.point,hit.dir)
	var dark := not Clock.is_daylight(WorldState.step)
	if parent is WorldView and parent.wash != null and not parent.held:
		parent.wash.echo.impact(parent.wash,hit,weapon,key)
	var burst := Burst.new()
	burst.launch(parent,hit,weapon,key,dark)
	var fx := InkFx.new()
	fx._frames = 8
	fx._fps = (29. if Burst.profile(weapon) in ["thrust","pierce"] else 24.) if blood else (32. if wood else 40.)
	fx._mat = ShaderMaterial.new()
	fx._mat.shader = preload("res://impact/blood.gdshader") if blood else preload("res://impact/contact.gdshader")
	var texture: Texture2D = BLOOD[key.hash() % 3] if blood else HARD[int(wood)]
	fx._mat.set_shader_parameter("impression", texture)
	fx._mat.set_shader_parameter("dir_world", hit.dir if blood else -hit.dir)
	if blood:
		fx._mat.set_shader_parameter("stroke", hit.stroke)
		var row: Array = Burst.cfg.blood[Burst.profile(weapon)]
		fx._mat.set_shader_parameter("size", float(row[0]) * burst.ink_scale)
		fx._mat.set_shader_parameter("fan", float(row[1]))
	else:
		fx._mat.set_shader_parameter("kind", int(wood))
		fx._mat.set_shader_parameter("size", (1.04 if wood else .86) * burst.ink_scale)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = fx._mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 2.
	fx.add_child(quad)
	fx.set_meta("impact_surface", hit.surface)
	parent.add_child(fx)
	fx.global_position = hit.point
