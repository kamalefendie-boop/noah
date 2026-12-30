extends RefCounted

static var tones: Dictionary = {}

static func apply(fig: PersonFigure, key: String, _painted: bool=false) -> int:
	if tones.is_empty():
		tones = JSON.parse_string(FileAccess.get_file_as_string("res://ensemble/tones.json"))
	var tone: Array = tones.get(key,tones["default"])
	var sk: Skeleton3D = fig.skeleton
	var head: int = sk.find_bone(&"Head")
	if head < 0:
		return 0
	var mats: Array[ShaderMaterial] = []
	for part: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
		if part.mesh == null or part.skin == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var base: BaseMaterial3D = part.get_active_material(i) as BaseMaterial3D
			if base == null or base.albedo_texture == null:
				continue
			var texture:=preload("res://pace/render.gd").diffuse(base.albedo_texture)
			var ink: ShaderMaterial = ShaderMaterial.new()
			ink.shader = preload("res://ensemble/cast.gdshader")
			ink.set_shader_parameter("pigment",texture)
			ink.set_shader_parameter("gain",tone[0])
			var blend: bool = key in preload("res://wrists/fit.gd").BLEND and i<2 and part.has_meta(&"wrist_fit")
			ink.set_shader_parameter("wrist_band",blend)
			ink.set_shader_parameter("head_gain",tone[1])
			ink.set_shader_parameter("radius",clampf(sk.get_bone_global_rest(head).origin.y*.105,.135,.21))
			var line: ShaderMaterial = ShaderMaterial.new()
			line.shader = preload("res://engraving/line.gdshader")
			line.set_shader_parameter("width_px",.93)
			line.set_shader_parameter("wrist_band",blend)
			line.next_pass = base.next_pass
			ink.next_pass = line
			part.set_surface_override_material(i,ink)
			mats.append(ink)
	var update: Callable = func() -> void:
		if not is_instance_valid(sk) or not sk.is_inside_tree():
			return
		var at: Vector3 = sk.to_global(sk.get_bone_global_pose(head).origin)
		for mat: ShaderMaterial in mats:
			mat.set_shader_parameter("head",at)
	update.call()
	sk.skeleton_updated.connect(update)
	return mats.size()
