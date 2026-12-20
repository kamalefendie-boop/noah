extends RefCounted

static var hand_tints: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ensemble/hand_tints.json"))
static var textures: Dictionary = {}
static var tones: Dictionary = {}

static func apply(fig: PersonFigure, key: String, painted: bool=false) -> int:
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
			var id: int = base.albedo_texture.get_instance_id()
			var texture: Texture2D = textures[id].get_ref() if textures.has(id) else null
			if painted and i==0:
				texture=load("res://intaglio/"+key+".res")
			if texture==null and base.albedo_texture.has_mipmaps(): texture=base.albedo_texture
			if texture == null:
				var img: Image = base.albedo_texture.get_image()
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				texture = ImageTexture.create_from_image(img)
				textures[id] = weakref(texture)
			var ink: ShaderMaterial = ShaderMaterial.new()
			ink.shader = preload("res://ensemble/cast.gdshader")
			ink.set_shader_parameter("pigment",texture)
			ink.set_shader_parameter("gain",tone[0])
			if base.resource_name.ends_with(" Hands") and hand_tints.has(key):
				var tint: Array = hand_tints[key]
				ink.set_shader_parameter("hand_tint",Vector3(tint[0],tint[1],tint[2]))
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
		var at: Vector3 = sk.to_global(sk.get_bone_global_pose(head).origin)
		for mat: ShaderMaterial in mats:
			mat.set_shader_parameter("head",at)
	update.call()
	sk.skeleton_updated.connect(update)
	return mats.size()
