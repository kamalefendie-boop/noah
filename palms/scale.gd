extends SkeletonModifier3D
## Масштаб от неподвижного запястья до кончиков пальцев перед расчётом хвата.
static var sizes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://palms/sizes.json"))
var factor: float = 1.
var joints: Array[int] = []

static var handles: Dictionary={}
static func install(rig: Skeleton3D, key: String, share: bool=false, original: bool=false) -> bool:
	if not sizes.has(key) or rig.has_node("PalmSize"):
		return false
	var gear: Node3D = rig.get_node_or_null("Equipment")
	var change: SkeletonModifier3D = load("res://palms/scale.gd").new()
	change.name = "PalmSize"
	change.factor = sizes[key]
	for side: String in ["Right","Left"]:
		change.joints.append(rig.find_bone(side+"Hand"))
	rig.add_child(change)
	if gear == null:
		return true
	rig.move_child(change,gear.get_index())
	gear.set("palm_factor",change.factor)
	if original: return true
	for slot: String in ["main","offhand"]:
		var item: Node3D = gear.get(slot)
		if item == null:
			continue
		var kind: String = "shield" if slot=="offhand" else gear.get("weapon")
		for part: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
			var id: String=key+":"+kind+":"+str(part.mesh.get_instance_id())
			var grip_mesh: ArrayMesh=handles[id].get_ref() if share and handles.has(id) else null
			if grip_mesh==null:
				grip_mesh=handle(part.mesh,change.factor,kind)
				if share: handles[id]=weakref(grip_mesh)
			part.mesh=grip_mesh
	return true

func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	for id: int in joints:
		if id >= 0:
			sk.set_bone_pose_scale(id,sk.get_bone_pose_scale(id)*factor)

## Поперечник древка в месте хвата. Лезвие, плоскость щита и длина оружия сохранены.
static func handle(src: ArrayMesh, size: float, kind: String) -> ArrayMesh:
	var result: ArrayMesh = ArrayMesh.new()
	for i: int in src.get_surface_count():
		var attrs: Array = src.surface_get_arrays(i)
		var points: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
		for j: int in points.size():
			var p: Vector3 = points[j]
			var weight: float = 0.
			match kind:
				"heavy_axe": weight = 1.-smoothstep(.14,.39,p.y)
				"spear": weight = 1.-smoothstep(.7,.98,p.y)
				"sword","thrower","shield","war_pick":
					weight = (1.-smoothstep(.052,.10,absf(p.y)))*(1.-smoothstep(.021,.035,Vector2(p.x,p.z).length()))
			var k: float = 1.+(size-1.)*weight
			points[j] = Vector3(p.x*k,p.y,p.z*k)
		attrs[Mesh.ARRAY_VERTEX] = points
		result.add_surface_from_arrays(src.surface_get_primitive_type(i),attrs,[],{},src.surface_get_format(i))
		result.surface_set_material(i,src.surface_get_material(i))
		result.surface_set_name(i,src.surface_get_name(i))
	return result
