@tool
extends RefCounted

# Контроль импортированной сетки. Нумерация вершин нужна весам ткани, UV — туши.
static func body(root:Node) -> MeshInstance3D:
	var selected:MeshInstance3D
	for child:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if child.skin==null or child.mesh==null:continue
		if selected!=null:return null
		selected=child
	return selected

static func fingerprint(part:MeshInstance3D) -> Dictionary:
	if not part or not part.mesh is ArrayMesh or part.mesh.get_blend_shape_count()!=0:return {}
	var rig:=part.get_node_or_null(part.skeleton) as Skeleton3D
	if not rig or rig.name!=&"GeneralSkeleton" or rig.find_bone(&"Head")<0:return {}
	var names:Array=[]
	for i:int in rig.get_bone_count():
		names.append([String(rig.get_bone_name(i)),rig.get_bone_parent(i),rig.get_bone_rest(i)])
	for i:int in part.skin.get_bind_count():
		names.append([String(part.skin.get_bind_name(i)),part.skin.get_bind_pose(i)])
	var uv:=HashingContext.new()
	var shape:=HashingContext.new()
	uv.start(HashingContext.HASH_SHA256)
	shape.start(HashingContext.HASH_SHA256)
	var layout:Array=[]
	for i:int in part.mesh.get_surface_count():
		var a:=part.mesh.surface_get_arrays(i)
		var mat:=part.mesh.surface_get_material(i) as BaseMaterial3D
		if not mat or (i<2 and not mat.albedo_texture):return {}
		layout.append([a[0].size(),part.mesh.surface_get_array_index_len(i),part.mesh.surface_get_primitive_type(i)])
		for j:int in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			uv.update(var_to_bytes(a[j]))
		for j:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR]:
			shape.update(var_to_bytes(a[j]))
	return {"rig":str(hash(names)), "layout":str(layout), "uv_skin":uv.finish().hex_encode(), "shape":shape.finish().hex_encode()}

static func conflict(current:Dictionary, expected:Dictionary)->String:
	if current.is_empty() or expected.is_empty():return "model"
	for field:String in ["rig","layout","uv_skin"]:
		if current.get(field)!=expected.get(field):return field
	return ""
